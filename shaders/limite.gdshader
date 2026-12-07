// limite.gdshader — desenha a beirada de uma área (cada ponto da textura é uma
// célula) como linha tracejada, sempre com a mesma grossura na tela.
shader_type canvas_item;

uniform sampler2D t_mascara : filter_nearest;
uniform vec4 cor_linha;
uniform float linha_pixels = 2.0;
uniform float traco_pixels = 10.0;

bool dentro(ivec2 c) {
	ivec2 t = textureSize(t_mascara, 0);
	return c.x >= 0 && c.y >= 0 && c.x < t.x && c.y < t.y && texelFetch(t_mascara, c, 0).a > 0.5;
}

void fragment() {
	vec2 p = UV / TEXTURE_PIXEL_SIZE;
	ivec2 c = ivec2(p);
	float px = fwidth(p.x);                     // células por pixel de tela
	float w = max(px * linha_pixels, 0.02);
	vec2 f = fract(p);
	bool borda = false;
	if (dentro(c)) {
		int alcance = min(int(ceil(w)), 8);
		for (int k = 1; k <= alcance && !borda; k++) {
			float lim = w - float(k - 1);
			borda = (f.x < lim && !dentro(c - ivec2(k, 0))) || (1.0 - f.x < lim && !dentro(c + ivec2(k, 0)))
				|| (f.y < lim && !dentro(c - ivec2(0, k))) || (1.0 - f.y < lim && !dentro(c + ivec2(0, k)));
		}
	}
	if (!borda || mod(floor((p.x + p.y) / (px * traco_pixels)), 2.0) > 0.5) {
		discard;
	}
	COLOR = vec4(cor_linha.rgb, 0.9);
}
