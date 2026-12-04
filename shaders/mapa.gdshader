// mapa.gdshader — pinta um pedaço do mapa na placa de vídeo, célula a célula:
// cor do bioma, sombra do relevo, mar por profundidade, rios, neve,
// cor do dono (território), fronteiras e os destaques dos modos.
// Usado tanto nos blocos detalhados quanto na visão geral reduzida.
shader_type canvas_item;

// Dados do pedaço: R = bioma, G = altitude, B = marcas, A = inclinação.
uniform sampler2D t_dados : filter_nearest;
// Dono de cada pixel (com "margem" copiada dos vizinhos).
uniform sampler2D t_dono : filter_nearest;
uniform int margem = 0;
uniform vec2 origem = vec2(0.0);  // célula do mapa onde este pedaço começa
uniform float escala = 1.0;       // quantas células do mapa cada texel representa

// Texturas dos biomas (geradas pelo Codex): uma coluna de quadrados 64x64,
// um por bioma, na ordem de Biomas.gd. Cada célula do mapa pega 1 pixel dela.
uniform sampler2D t_texturas : filter_nearest;
uniform bool usar_texturas = false;
uniform float forca_textura = 1.0;
uniform float escala_textura = 1.0;   // cada pixel da textura cobre N x N células

// Cores (vêm do balanco.cfg).
uniform vec4 cores_bioma[11];
uniform vec4 cores_reino[9];
uniform vec4 mar_fundo;
uniform vec4 mar_medio;
uniform vec4 mar_raso;
uniform vec4 espuma;
uniform vec4 cor_rio;
uniform vec4 neve;

uniform float relevo = 2.0;
uniform float ruido = 0.03;
uniform float raso_ate = 150.0;
uniform float medio_ate = 1500.0;
uniform float neve_alt = 2400.0;
uniform float territorio_opacidade = 0.3;
uniform float fronteira_opacidade = 0.9;

// Mudam com a câmera e o modo de jogo.
uniform float detalhe = 1.0;        // 0..1: menos ruído/relevo no zoom distante
uniform float borda_celulas = 0.1;  // espessura da fronteira, em células (0 a 1)
// Prévia do território ao escolher onde nascer (1 = a célula entra).
uniform sampler2D t_previa : filter_nearest;
uniform bool previa_ativa = false;
uniform vec2 previa_origem = vec2(0.0);

int dono_em(ivec2 c) {
	ivec2 t = textureSize(t_dono, 0);
	return int(texelFetch(t_dono, clamp(c + ivec2(margem), ivec2(0), t - 1), 0).r * 255.0 + 0.5);
}

// A célula entra no território que vai nascer? (máscara da prévia)
bool na_area(ivec2 cel) {
	ivec2 p = cel - ivec2(previa_origem);
	ivec2 t = textureSize(t_previa, 0);
	if (p.x < 0 || p.y < 0 || p.x >= t.x || p.y >= t.y) {
		return false;
	}
	return texelFetch(t_previa, p, 0).r > 0.5;
}

// Está na beirada de uma célula que muda de dono/área para o lado vizinho?
// f = posição dentro da célula (0 a 1); w = espessura da linha (0 a 0.5).
bool na_beira(vec2 f, float w, bool dir, bool esq, bool baixo, bool cima) {
	return (dir && f.x > 1.0 - w) || (esq && f.x < w) || (baixo && f.y > 1.0 - w) || (cima && f.y < w);
}

void fragment() {
	ivec2 tam = textureSize(t_dados, 0);
	ivec2 c = clamp(ivec2(UV * vec2(tam)), ivec2(0), tam - 1);
	vec4 d = texelFetch(t_dados, c, 0);
	int bioma = int(d.r * 255.0 + 0.5);
	float alt = d.g * 255.0;
	int marcas = int(d.b * 255.0 + 0.5);
	float inclinacao = (d.a * 255.0 - 128.0) / 127.0;
	bool terra = (marcas & 1) != 0;
	vec2 pos_mapa = origem + (vec2(c) + 0.5) * escala;  // célula do mapa inteiro
	vec2 f = fract(UV * vec2(tam));                      // onde estou dentro da célula
	float w = clamp(borda_celulas / escala, 0.0, 0.5);   // espessura das linhas
	// De longe só aparecem os rios médios e grandes (os pequenos viram pontinhos).
	bool rio = (marcas & 2) != 0 && (escala < 1.5 || ((marcas >> 4) & 3) >= 2);
	vec3 cor;

	if ((marcas & 4) != 0) {
		cor = cores_bioma[1].rgb; // lago
	} else if (!terra) {
		float prof = alt * 25.0;
		if (prof <= raso_ate) {
			cor = mar_raso.rgb;
		} else if (prof <= medio_ate) {
			cor = mix(mar_raso.rgb, mar_medio.rgb, (prof - raso_ate) / (medio_ate - raso_ate));
		} else {
			cor = mix(mar_medio.rgb, mar_fundo.rgb, clamp((prof - medio_ate) / 2500.0, 0.0, 1.0));
		}
		if ((marcas & 8) != 0) {
			cor = mix(cor, espuma.rgb, 0.4);
		}
	} else {
		cor = cores_bioma[bioma].rgb;
		if (usar_texturas) {
			vec2 pt = floor(pos_mapa / escala_textura);
			ivec2 t = ivec2(int(mod(pt.x, 64.0)), int(mod(pt.y, 64.0)) + bioma * 64);
			cor = mix(cor, texelFetch(t_texturas, t, 0).rgb, forca_textura);
		}
		float metros = alt * 20.0;
		if (bioma == 7 && metros >= neve_alt - 400.0) {
			cor = mix(cor, neve.rgb, clamp((metros - (neve_alt - 400.0)) / 600.0, 0.0, 1.0));
		}
		if (rio) {
			cor = cor_rio.rgb;
		}
		// Sombra do relevo: luz vindo do noroeste.
		cor *= clamp(1.0 + inclinacao * relevo * detalhe, 0.55, 1.45);
	}
	// Pequena variação por célula (sempre a mesma para o mesmo lugar).
	float h = fract(sin(dot(floor(pos_mapa), vec2(12.9898, 78.233))) * 43758.5453) * 2.0 - 1.0;
	cor *= 1.0 + h * ruido * detalhe;

	// Território: cor do dono por cima, borda mais forte na fronteira.
	int dono = dono_em(c);
	if (dono > 0 && terra && !rio) {  // água nunca tem dono
		vec3 cr = cores_reino[dono].rgb;
		cor = mix(cor, cr, territorio_opacidade);
		if (na_beira(f, w, dono_em(c + ivec2(1, 0)) != dono, dono_em(c - ivec2(1, 0)) != dono,
				dono_em(c + ivec2(0, 1)) != dono, dono_em(c - ivec2(0, 1)) != dono)) {
			cor = mix(cor, cr * 0.6, fronteira_opacidade);
		}
	}

	// Escolhendo onde nascer: área que vai nascer, em branco.
	if (previa_ativa) {
		int e = int(escala);
		ivec2 cel = ivec2(floor(pos_mapa));
		if (na_area(cel)) {
			cor = mix(cor, vec3(1.0), 0.3);
			if (na_beira(f, max(w, 0.12), !na_area(cel + ivec2(e, 0)), !na_area(cel - ivec2(e, 0)),
					!na_area(cel + ivec2(0, e)), !na_area(cel - ivec2(0, e)))) {
				cor = mix(cor, vec3(1.0), 0.9);
			}
		}
	}

	COLOR = vec4(cor, 1.0);
}
