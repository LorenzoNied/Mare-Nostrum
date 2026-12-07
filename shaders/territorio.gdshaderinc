// territorio.gdshaderinc — pinta o território por cima do mapa: linha forte na
// fronteira, degradê que some para dentro e a divisa entre as cidades.

// Dono de cada célula (R = reino, G = cidade), com uma margem em volta.
uniform sampler2D t_dono : filter_nearest;
uniform vec4 cores_reino[9];
uniform vec4 cor_divisa;
uniform float fronteira_opacidade;
uniform float degrade_forca;
uniform float divisa_opacidade = 1.0;

// Mudam com o zoom (medidas em células).
uniform float borda_celulas = 0.1;
uniform float divisa_celulas = 0.1;
uniform float degrade_celulas = 3.0;

const int MARGEM = 48;   // igual a Donos.MARGEM
const int AMOSTRAS = 48;
const int RIO_DENTRO = 128;   // igual a Donos.RIO_DENTRO

// R >= RIO_DENTRO = rio fino no meio do reino: conta como do reino (sem
// fronteira nas margens), mas não separa cidades.
ivec2 dono_bruto(ivec2 c) {
	ivec2 limite = textureSize(t_dono, 0) - 1;
	return ivec2(texelFetch(t_dono, min(c + MARGEM, limite), 0).rg * 255.0 + 0.5);
}

ivec2 dono_em(ivec2 c) {
	ivec2 d = dono_bruto(c);
	return ivec2(d.x % RIO_DENTRO, d.y);
}

// Há outro reino (ou ninguém) a menos de "largura" deste ponto?
// Com canal = 1, procura outra cidade do mesmo reino.
bool perto_de_outro(vec2 p, ivec2 dono, float largura, int canal) {
	ivec2 de = ivec2(floor(p - largura)), ate = ivec2(floor(p + largura));
	for (int y = de.y; y <= ate.y; y++) {
		for (int x = de.x; x <= ate.x; x++) {
			ivec2 bruto = dono_bruto(ivec2(x, y));
			ivec2 outro = ivec2(bruto.x % RIO_DENTRO, bruto.y);
			if (outro[canal] == dono[canal] || (canal == 1 && (outro.x != dono.x || bruto.x >= RIO_DENTRO))) {
				continue;
			}
			vec2 perto = clamp(p, vec2(float(x), float(y)), vec2(float(x + 1), float(y + 1)));
			if (distance(p, perto) < largura) {
				return true;
			}
		}
	}
	return false;
}

// Quanto do círculo em volta da célula é de outro dono: 0,5 na borda, 0 no
// interior. As amostras formam uma espiral que cobre o círculo por igual.
float vizinhanca_de_outros(ivec2 c, int reino, float raio) {
	float fora = 0.0;
	for (int k = 0; k < AMOSTRAS; k++) {
		float r = raio * sqrt((float(k) + 0.5) / float(AMOSTRAS));
		float a = float(k) * 2.39996;
		vec2 p = vec2(c) + 0.5 + r * vec2(cos(a), sin(a));
		fora += dono_em(ivec2(floor(p))).x != reino ? 1.0 : 0.0;
	}
	return fora / float(AMOSTRAS);
}

// p = posição no bloco, em pontos; escala = células por ponto.
vec3 pintar_territorio(vec3 cor, vec2 p, float escala) {
	ivec2 c = ivec2(floor(p));
	ivec2 dono = dono_em(c);
	if (dono.x == 0) {
		return cor;
	}
	vec3 cor_dono = cores_reino[dono.x].rgb;
	float raio = min(degrade_celulas / escala + 0.5, float(MARGEM - 1));
	float fora = vizinhanca_de_outros(c, dono.x, raio);
	cor = mix(cor, cor_dono, degrade_forca * smoothstep(0.0, 0.5, fora));
	if (divisa_opacidade > 0.0 && perto_de_outro(p, dono, divisa_celulas / escala, 1)) {
		cor = mix(cor, cor_divisa.rgb, divisa_opacidade);
	}
	if (fora > 0.0 && perto_de_outro(p, dono, borda_celulas / escala, 0)) {
		cor = mix(cor, cor_dono, fronteira_opacidade);
	}
	return cor;
}
