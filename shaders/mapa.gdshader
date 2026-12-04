// mapa.gdshader — pinta um bloco do mapa na placa de vídeo, célula a célula:
// bioma, relevo, mar, rios, neve, território e fronteiras.
shader_type canvas_item;

// Dados do bloco: R = bioma, G = altitude, B = marcas, A = inclinação.
uniform sampler2D t_dados : filter_nearest;
// Dono de cada célula, com 1 célula de margem em volta.
uniform sampler2D t_dono : filter_nearest;
uniform vec2 origem = vec2(0.0);  // célula do mapa onde este bloco começa
uniform float escala = 1.0;       // quantas células cada ponto representa

// Folha de texturas: uma coluna de quadrados 64x64, um por bioma.
uniform sampler2D t_texturas : filter_nearest;
uniform float forca_textura;

// Cores e ajustes (vêm do balanco.cfg).
uniform vec4 cores_bioma[11];
uniform vec4 cores_reino[9];
uniform vec4 cor_mar_fundo;
uniform vec4 cor_mar_medio;
uniform vec4 cor_mar_raso;
uniform vec4 cor_costa_espuma;
uniform vec4 cor_rio;
uniform vec4 cor_neve;
uniform float relevo_intensidade;
uniform float ruido_cor;
uniform float mar_raso_ate;
uniform float mar_medio_ate;
uniform float neve_altitude;
uniform float territorio_opacidade;
uniform float fronteira_opacidade;

// Mudam com o zoom.
uniform float detalhe = 1.0;                // 0..1: menos ruído e relevo de longe
uniform float borda_celulas = 0.1;          // espessura da fronteira, em células
uniform vec3 rio_visivel = vec3(1.0);       // 0..1 para rio pequeno, médio e grande

int dono_em(ivec2 c) {
	ivec2 limite = textureSize(t_dono, 0) - 1;
	return int(texelFetch(t_dono, min(c + 1, limite), 0).r * 255.0 + 0.5);
}

vec3 cor_do_mar(float profundidade) {
	if (profundidade <= mar_raso_ate) {
		return cor_mar_raso.rgb;
	}
	if (profundidade <= mar_medio_ate) {
		return mix(cor_mar_raso.rgb, cor_mar_medio.rgb, (profundidade - mar_raso_ate) / (mar_medio_ate - mar_raso_ate));
	}
	return mix(cor_mar_medio.rgb, cor_mar_fundo.rgb, clamp((profundidade - mar_medio_ate) / 2500.0, 0.0, 1.0));
}

// Está na beirada do ponto, do lado em que o dono muda?
bool na_fronteira(ivec2 c, vec2 dentro, int dono) {
	float w = clamp(borda_celulas / escala, 0.0, 0.5);
	return (dentro.x > 1.0 - w && dono_em(c + ivec2(1, 0)) != dono) || (dentro.x < w && dono_em(c - ivec2(1, 0)) != dono)
		|| (dentro.y > 1.0 - w && dono_em(c + ivec2(0, 1)) != dono) || (dentro.y < w && dono_em(c - ivec2(0, 1)) != dono);
}

void fragment() {
	vec2 tam = vec2(textureSize(t_dados, 0));
	ivec2 c = clamp(ivec2(UV * tam), ivec2(0), ivec2(tam) - 1);
	vec4 d = texelFetch(t_dados, c, 0);
	int bioma = int(d.r * 255.0 + 0.5);
	float altura = d.g * 255.0;
	int marcas = int(d.b * 255.0 + 0.5);
	bool terra = (marcas & 1) != 0;
	float rio = (marcas & 2) != 0 ? rio_visivel[max((marcas >> 4) & 3, 1) - 1] : 0.0;
	vec2 celula = floor(origem + (vec2(c) + 0.5) * escala);
	vec3 cor;

	if ((marcas & 4) != 0) {
		cor = cores_bioma[1].rgb;  // lago
	} else if (!terra) {
		cor = mix(cor_do_mar(altura * 25.0), cor_costa_espuma.rgb, (marcas & 8) != 0 ? 0.4 : 0.0);
	} else {
		ivec2 t = ivec2(mod(celula, 64.0)) + ivec2(0, bioma * 64);
		cor = mix(cores_bioma[bioma].rgb, texelFetch(t_texturas, t, 0).rgb, forca_textura * detalhe);
		if (bioma == 7) {
			cor = mix(cor, cor_neve.rgb, clamp((altura * 20.0 - neve_altitude + 400.0) / 600.0, 0.0, 1.0));
		}
		// Sombra do relevo: luz vindo do noroeste.
		float inclinacao = (d.a * 255.0 - 128.0) / 127.0;
		cor *= clamp(1.0 + inclinacao * relevo_intensidade, 0.55, 1.45);
		cor = mix(cor, cor_rio.rgb, rio);
	}
	// Pequena variação por célula (sempre a mesma para o mesmo lugar).
	float h = fract(sin(dot(mod(celula, 1021.0), vec2(12.9898, 78.233))) * 43758.5453) * 2.0 - 1.0;
	cor *= 1.0 + h * ruido_cor * detalhe;

	// Território: cor do dono por cima, linha mais forte na fronteira.
	int dono = dono_em(c);
	if (dono > 0 && terra && rio < 0.5) {  // água nunca tem dono
		vec3 cor_dono = cores_reino[dono].rgb;
		cor = mix(cor, cor_dono, territorio_opacidade);
		if (na_fronteira(c, fract(UV * tam), dono)) {
			cor = mix(cor, cor_dono * 0.6, fronteira_opacidade);
		}
	}
	COLOR = vec4(cor, 1.0);
}
