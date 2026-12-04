// slime.gdshader — desenha a prévia do território inicial seguindo os
// quadradinhos do mapa: cor do reino por dentro e linha branca na borda.
// Cada ponto da textura é uma célula; acima de 0,5 ela está dentro.
shader_type canvas_item;

uniform sampler2D t_forma : filter_nearest;
uniform vec4 cor_reino;
uniform float linha_pixels = 2.0;

bool dentro(ivec2 c) {
	return texelFetch(t_forma, c, 0).r > 0.5;
}

void fragment() {
	vec2 p = UV / TEXTURE_PIXEL_SIZE;
	ivec2 c = ivec2(p);
	if (!dentro(c)) {
		discard;
	}
	vec2 f = fract(p);
	float w = min(fwidth(p.x) * linha_pixels, 0.5);
	bool borda = (f.x < w && !dentro(c - ivec2(1, 0))) || (f.x > 1.0 - w && !dentro(c + ivec2(1, 0)))
		|| (f.y < w && !dentro(c - ivec2(0, 1))) || (f.y > 1.0 - w && !dentro(c + ivec2(0, 1)));
	COLOR = borda ? vec4(1.0) : vec4(cor_reino.rgb, 0.4);
}
