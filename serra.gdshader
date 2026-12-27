shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;
// Serras no horizonte: já nascem dentro da névoa, então a cor vem do céu e só o lado do sol clareia.
uniform vec3 horizonte;
uniform vec3 pedra : source_color;
uniform vec3 luz = vec3(0.0, 1.0, 0.0); // para onde está o sol ou a lua
uniform float claro = 1.0;
varying vec3 face;
varying float alto;

void vertex() {
	face = NORMAL;
	alto = COLOR.r; // 0 no pé, 1 no topo mais alto
}

void fragment() {
	vec3 cor = pedra * claro * (0.45 + 0.75 * max(dot(normalize(face), luz), 0.0));
	ALBEDO = mix(horizonte, cor, 0.3 * smoothstep(0.0, 0.45, alto) * COLOR.g);
}
