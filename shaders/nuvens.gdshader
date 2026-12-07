// nuvens.gdshader — pinta as nuvens de fora do mapa: a cor das nuvens com a
// transparência da máscara (vermelho da textura: 1 = nuvem cheia). No mapa
// antigo de longe (cartolina = 1), o fora do mapa vira papel em branco com a
// borda queimada.
shader_type canvas_item;

uniform vec4 cor_nuvem : source_color;
uniform float cartolina = 0.0;
uniform vec4 cor_papel_fora : source_color;
uniform vec4 cor_queimado : source_color;

// Faixas da máscara: onde começa a queimar, onde o queimado é mais escuro e
// onde já é papel limpo.
const float QUEIMA_COMECA = 0.12;
const float QUEIMA_ESCURA = 0.4;
const float PAPEL_LIMPO = 0.85;

void fragment() {
	float m = texture(TEXTURE, UV).r;
	vec4 nuvem = vec4(cor_nuvem.rgb, m);
	float a = smoothstep(QUEIMA_COMECA, QUEIMA_ESCURA, m);
	vec3 cor = mix(cor_queimado.rgb, cor_papel_fora.rgb, smoothstep(QUEIMA_ESCURA, PAPEL_LIMPO, m));
	COLOR = mix(nuvem, vec4(cor, a), cartolina);
}
