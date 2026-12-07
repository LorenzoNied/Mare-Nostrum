// cartolina.gdshaderinc — o mapa antigo visto de longe ("cartolina"): papel
// envelhecido na terra, mar em tinta azul desbotada, contorno da costa a
// tinta e rios finos. O mapa.gdshader mistura isto com o mapa normal conforme
// o zoom (cartolina = 0 de perto, 1 bem de longe). Precisa de t_dados.

uniform float cartolina = 0.0;
uniform vec4 cor_papel : source_color;
uniform vec4 cor_tinta : source_color;
uniform vec4 cor_mar_tinta : source_color;
uniform float cartolina_relevo;   // sombra do relevo no papel (0 = papel liso)

bool terra_firme(ivec2 c) {
	ivec2 limite = textureSize(t_dados, 0) - 1;
	int m = int(texelFetch(t_dados, clamp(c, ivec2(0), limite), 0).b * 255.0 + 0.5);
	return (m & 1) != 0 && (m & 4) == 0;
}

// Cor do papel no ponto c do bloco (d = dados do ponto, rio = 0..1 visível).
vec3 cor_cartolina(vec4 d, int bioma, int marcas, float rio, ivec2 c) {
	bool terra = (marcas & 1) != 0 && (marcas & 4) == 0;
	if (bioma == 16) {
		return cor_papel.rgb;   // fora do mapa: as nuvens viram papel em branco
	}
	bool costa = terra_firme(c + ivec2(1, 0)) != terra || terra_firme(c - ivec2(1, 0)) != terra
		|| terra_firme(c + ivec2(0, 1)) != terra || terra_firme(c - ivec2(0, 1)) != terra;
	if (!terra) {
		vec3 agua = mix(cor_papel.rgb, cor_mar_tinta.rgb, (marcas & 4) != 0 ? 0.75 : 1.0);
		return costa ? mix(agua, cor_tinta.rgb, 0.3) : agua;   // a tinta da costa escorre um pouco no mar
	}
	if (costa) {
		return cor_tinta.rgb;
	}
	float inclinacao = (d.a * 255.0 - 128.0) / 127.0;
	vec3 cor = cor_papel.rgb * clamp(1.0 + inclinacao * cartolina_relevo, 0.75, 1.15);
	return mix(cor, mix(cor_mar_tinta.rgb, cor_tinta.rgb, 0.35), rio);
}
