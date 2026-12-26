shader_type spatial;
render_mode cull_disabled;
// Cor por vértice; balanço cresce com a altura, vento em +X.
uniform float balanco = 0.0;
varying vec3 local;

float h3(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}
float ruido(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 a = vec4(h3(i), h3(i + vec3(1, 0, 0)), h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)));
	vec4 b = vec4(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)));
	vec4 c = mix(a, b, f.z);
	return mix(mix(c.x, c.y, f.x), mix(c.z, c.w, f.x), f.y);
}

void vertex() {
	local = VERTEX;
	vec3 base = MODEL_MATRIX[3].xyz;
	float t = TIME * 1.7 + base.x * 0.7 + base.z * 0.4;
	float rajada = 0.6 + 0.4 * sin(t) + 0.25 * sin(t * 2.7 + VERTEX.y * 4.0);
	VERTEX += inverse(mat3(MODEL_MATRIX)) * vec3(balanco * rajada * VERTEX.y * VERTEX.y, 0.0, 0.0);
}

void fragment() {
	// casca: manchas, pele e riscos verticais; o fino some de longe para não cintilar
	float longe = clamp(1.0 - length(fwidth(local)) * 18.0, 0.0, 1.0);
	float mancha = ruido(local * 6.0) - 0.5;
	float pele = (ruido(local * vec3(28.0, 11.0, 28.0)) - 0.5) * longe;
	float seco = smoothstep(0.62, 0.8, ruido(local * vec3(11.0, 5.0, 11.0) + 9.0));
	vec3 cor = COLOR.rgb * (1.0 + mancha * 0.7 + pele * 0.7);
	cor = mix(cor, vec3(dot(cor, vec3(0.4))) * vec3(1.35, 1.1, 0.7), seco * 0.4);
	ALBEDO = cor * 0.85 * COLOR.a; // alfa do vértice = oclusão // a cor do vértice já chega linear no compatibility
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
}
