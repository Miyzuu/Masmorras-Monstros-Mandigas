shader_type spatial;
render_mode unshaded, blend_add, cull_front, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Luz volumétrica de uma magia: a poeira do ar em volta acesa por ela, somada ao longo do olhar até o que houver na frente.
uniform vec3 cor : source_color;
uniform float forca = 1.0;
uniform sampler2D cena : hint_depth_texture, filter_nearest, repeat_disable;
varying flat vec3 meio;
varying flat float raio;

void vertex() {
	meio = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	raio = length(MODEL_MATRIX[0].xyz);
}

void fragment() {
	vec3 rumo = -VIEW;
	vec4 p = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, textureLod(cena, SCREEN_UV, 0.0).r) * 2.0 - 1.0, 1.0);
	float ate = length(p.xyz / p.w);
	vec3 de = vec3(0.0);
	if (PROJECTION_MATRIX[3][3] == 1.0) { // isométrica: os raios são paralelos
		 rumo = vec3(0.0, 0.0, -1.0); de = vec3(VERTEX.xy, 0.0); ate = -p.z / p.w;
	}
	float b = dot(meio - de, rumo);
	float perto = length(meio - de - rumo * b); // distância da luz à linha do olhar
	float meia = sqrt(max(raio * raio - perto * perto, 0.0));
	float s0 = max(b - meia, 0.0) - b, s1 = min(b + meia, ate) - b;
	if (s1 <= s0) discard;
	// integral de 1 / (h² + s²), com um miolo para não estourar
	float hh = sqrt(perto * perto + 0.22);
	float soma = (atan(s1 / hh) - atan(s0 / hh)) / hh;
	float beira = 1.0 - perto / raio;
	ALBEDO = cor * forca * soma * beira * beira * 0.07;
}
