shader_type spatial;
render_mode depth_draw_never;
// Barreiro: poça rasa e barrenta com reflexo plano (câmera espelhada de agua.gd), marola do vento e anéis em volta de quem pisa.
global uniform mat4 corpos; // o mesmo do capim: x, raio, z
uniform sampler2D espelho : filter_linear, repeat_disable;
uniform float tem_espelho = 0.0; // sem ele, reflete só a cor do céu
uniform vec3 ceu : source_color;
uniform vec4 forma; // centro x, z e os dois raios, em metros
varying vec2 mundo;

float h2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float ruido(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y);
}
float marola(vec2 p) {
	float a = ruido(p * 5.0 - vec2(TIME * 1.1, 0.0)) * 0.6 + ruido(p * 11.0 - vec2(TIME * 1.6, TIME * 0.3)) * 0.3;
	for (int i = 0; i < 4; i++) {
		float d = length(p - corpos[i].xz);
		if (corpos[i].y > 0.0) a += sin(d * 26.0 - TIME * 9.0) * 0.9 * exp(-d * 2.6);
	}
	return a;
}

void vertex() {
	mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 p = (mundo - forma.xy) / forma.zw;
	float borda = length(p) + (ruido(mundo * 1.4) - 0.5) * 0.45 + (ruido(mundo * 5.0) - 0.5) * 0.1; // 1 na margem
	float agua = smoothstep(0.86, 0.8, borda);
	float lama = smoothstep(1.2, 0.84, borda);
	if (lama <= 0.0) discard;
	float e = 0.03;
	float a = marola(mundo);
	vec2 n = vec2(a - marola(mundo + vec2(e, 0.0)), a - marola(mundo + vec2(0.0, e))) / e * 0.012 * agua;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(n.x, 1.0, n.y)), 0.0)).xyz);
	float raso = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float volta = mix(0.12, 0.9, pow(raso, 1.6)) * agua;
	vec2 uv = vec2(1.0 - SCREEN_UV.x, SCREEN_UV.y) + vec2(-n.x, n.y) * 0.35;
	vec3 reflexo = mix(ceu, textureLod(espelho, clamp(uv, vec2(0.002), vec2(0.998)), 0.0).rgb, tem_espelho);
	vec3 barrenta = mix(vec3(0.31, 0.195, 0.108), vec3(0.215, 0.135, 0.076), smoothstep(0.8, 0.2, borda));
	ALBEDO = mix(vec3(0.135, 0.085, 0.05), barrenta, agua) * (1.0 - volta);
	EMISSION = reflexo * volta;
	ROUGHNESS = mix(0.7, 0.06, agua);
	SPECULAR = mix(0.2, 0.5, agua);
	ALPHA = mix(0.7 * lama, mix(0.8, 0.97, smoothstep(0.84, 0.5, borda)), agua);
}
