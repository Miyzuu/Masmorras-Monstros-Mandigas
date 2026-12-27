shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
#include "massa.gdshaderinc"
// Só a sombra da nuvem no chão: pontos vazados na proporção da opacidade, que o filtro da sombra alisa.

void fragment() {
	float frente = abs(dot(normalize(NORMAL), PROJECTION_MATRIX[3][3] == 1.0 ? vec3(0.0, 0.0, 1.0) : VIEW));
	if (h(dot(floor(FRAGCOORD.xy), vec2(1.0, 57.0))) > opaco * cobre(frente) * 0.8) discard;
	ALBEDO = vec3(0.0);
}
