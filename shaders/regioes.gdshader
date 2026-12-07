// regioes.gdshader — divisas das regiões (grossas) e dos estados (finas),
// só no Debug. A textura tem um texel por ponto do nível 4: estado+1 no
// vermelho e verde, região+1 no azul (0 = mar). Cada pixel olha os 8
// vizinhos do seu texel: se um é de outro estado ou região, mede a distância
// (em pixels de tela) até ele e pinta a linha. Cada região ganha um leve fundo.
shader_type canvas_item;

uniform sampler2D pontos : filter_nearest;   // a mesma textura do Sprite2D
uniform vec4 cor_regiao : source_color;
uniform vec4 cor_estado : source_color;
uniform float linha_regiao;   // pixels de tela
uniform float linha_estado;
uniform float fundo;          // opacidade do fundo de cada região

vec3 ler(ivec2 t, ivec2 tamanho) {
	return round(texelFetch(pontos, clamp(t, ivec2(0), tamanho - 1), 0).rgb * 255.0);
}

vec3 cor_da_regiao(float r) {
	vec3 k = fract(vec3(1.0, 0.667, 0.333) + fract(r * 0.618034));
	return clamp(abs(k * 6.0 - 3.0) - 1.0, 0.0, 1.0) * 0.6 + 0.2;
}

void fragment() {
	ivec2 tamanho = textureSize(pontos, 0);
	vec2 p = UV * vec2(tamanho);
	vec2 px = max(fwidth(p), vec2(1e-6));   // texels por pixel de tela
	ivec2 t = ivec2(floor(p));
	vec2 f = fract(p);
	vec3 eu = ler(t, tamanho);
	if (eu.b == 0.0) {
		discard;
	}
	float d_regiao = 1e9;
	float d_estado = 1e9;
	for (int dy = -1; dy <= 1; dy++) {
		for (int dx = -1; dx <= 1; dx++) {
			if (dx == 0 && dy == 0) continue;
			vec3 v = ler(t + ivec2(dx, dy), tamanho);
			if (v.b == 0.0) continue;
			vec2 lado = vec2(dx > 0 ? 1.0 - f.x : (dx < 0 ? f.x : 0.0), dy > 0 ? 1.0 - f.y : (dy < 0 ? f.y : 0.0));
			float d = length(lado / px);
			if (v.b != eu.b) d_regiao = min(d_regiao, d);
			else if (v.r != eu.r || v.g != eu.g) d_estado = min(d_estado, d);
		}
	}
	vec4 cor = vec4(cor_da_regiao(eu.b), fundo);
	float a_estado = 1.0 - smoothstep(linha_estado * 0.5 - 0.5, linha_estado * 0.5 + 0.5, d_estado);
	float a_regiao = 1.0 - smoothstep(linha_regiao * 0.5 - 0.5, linha_regiao * 0.5 + 0.5, d_regiao);
	cor = mix(cor, cor_estado, a_estado * cor_estado.a);
	cor = mix(cor, cor_regiao, a_regiao * cor_regiao.a);
	COLOR = cor;
}
