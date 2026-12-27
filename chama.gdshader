shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;
// Chama ou nuvem de pé, virada para a câmera. INSTANCE_CUSTOM: semente, 1 = nuvem, quanto resta.
varying flat vec3 dado;

float h2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float ruido(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	dado = INSTANCE_CUSTOM.xyz;
	vec3 lado = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	vec3 pe = MODEL_MATRIX[3].xyz;
	pe.x += dado.y * sin(TIME * 0.5 + dado.x * 40.0) * 0.25;
	vec3 mundo = pe + lado * VERTEX.x * length(MODEL_MATRIX[0].xyz) + vec3(0.0, VERTEX.y * length(MODEL_MATRIX[1].xyz), 0.0);
	mundo.x += (1.0 - dado.y) * VERTEX.y * VERTEX.y * 0.12; // o vento deita a ponta
	MODELVIEW_MATRIX = VIEW_MATRIX;
	VERTEX = mundo;
}

void fragment() {
	vec2 p = vec2(UV.x - 0.5, 1.0 - UV.y);
	float t = TIME + dado.x * 30.0;
	if (dado.y > 0.5) {
		float n = ruido(vec2(p.x * 3.0 + t * 0.25, p.y * 2.5 - t * 0.12)) * 0.6 + ruido(vec2(p.x * 7.0 - t * 0.2, p.y * 6.0)) * 0.4;
		float redondo = smoothstep(0.5, 0.05, length(vec2(p.x, (p.y - 0.42) * 0.9)));
		ALBEDO = COLOR.rgb * (0.75 + 0.3 * n);
		ALPHA = redondo * smoothstep(0.15, 0.75, n) * 0.5 * dado.z;
	} else {
		float n = ruido(vec2(p.x * 5.0, p.y * 3.0 - t * 3.2)) * 0.65 + ruido(vec2(p.x * 11.0, p.y * 7.0 - t * 5.0)) * 0.35;
		float forma = 1.0 - abs(p.x) * 2.0 / max(0.95 - p.y * 0.8, 0.05) - p.y * 0.55 + (n - 0.5) * 1.1;
		float quente = clamp(forma, 0.0, 1.0);
		ALBEDO = mix(COLOR.rgb * vec3(0.9, 0.45, 0.3), mix(COLOR.rgb, vec3(1.0, 0.92, 0.6), smoothstep(0.35, 0.8, quente)), smoothstep(0.05, 0.4, quente)) * 1.3;
		ALPHA = smoothstep(0.02, 0.25, forma) * smoothstep(1.0, 0.75, p.y) * smoothstep(0.0, 0.16, p.y + (n - 0.5) * 0.1) * dado.z; // o pé se desfaz: sem corte reto no chão
	}
}
