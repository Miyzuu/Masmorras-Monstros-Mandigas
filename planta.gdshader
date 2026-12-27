shader_type spatial;
render_mode cull_disabled;
// Cor por vértice, vento em +X. Capim deita e se afasta de quem passa; galho seco só treme na ponta; cacto é rígido (balanco 0).
uniform float balanco = 0.0;
global uniform sampler2D queimado : hint_default_black, repeat_disable, filter_linear; // B: quanto o mato queimou (mandinga.gd)
global uniform vec4 queimado_area; // x0, z0, largura e fundo em metros; largura 0 = sem campo
global uniform mat4 corpos; // uma coluna por corpo: x, raio, z; vegetacao.gd atualiza a cada quadro
varying vec3 local;
varying flat float cinza;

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
	cinza = 0.0;
	if (balanco > 0.0 && queimado_area.z > 0.0) { // cacto é cheio de água: não queima
		vec2 onde = (base.xz - queimado_area.xy) / queimado_area.zw;
		if (onde == clamp(onde, 0.0, 1.0)) cinza = textureLod(queimado, onde, 0.0).b;
	}
	vec3 desvio = vec3(0.0);
	float lufada = smoothstep(0.2, 1.0, sin(TIME * 0.45 - base.x * 0.16 + base.z * 0.05)); // atravessa o mapa a uns 2,8 m/s
	if (balanco > 0.1) { // capim
		VERTEX.y *= 1.0 - 0.75 * cinza;
		float t = TIME * 1.7 - base.x * 0.7 + base.z * 0.4;
		float rajada = 0.6 + 0.4 * sin(t) + 0.25 * sin(t * 2.7 + VERTEX.y * 4.0);
		desvio.x = balanco * rajada * VERTEX.y * VERTEX.y * (1.0 + lufada);
		vec3 lugar = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		for (int i = 0; i < 4; i++) {
			vec2 d = lugar.xz - corpos[i].xz;
			float longe = length(d);
			float f = smoothstep(0.0, 0.7, 1.0 - longe / max(corpos[i].y, 0.001)) * 0.975 * max(lugar.y, 0.0);
			desvio += vec3(d.x / max(longe, 0.01) * 0.65, -0.6, d.y / max(longe, 0.01) * 0.65) * f; // deita sem esticar
		}
	} else if (balanco > 0.0) { // galho seco: madeira dura e sem folha. O pé fica parado e a ponta fina vibra a uns 2 Hz
		float ponta = dot(VERTEX, VERTEX);
		float t = TIME * 13.0 + dot(VERTEX, vec3(4.0, 3.0, 5.0)) + base.x * 2.0;
		desvio = vec3(0.4 + sin(t), 0.25 * sin(t * 1.37 + 1.0), 0.5 * sin(t * 0.83 + 2.0)) * balanco * 0.06 * ponta * ponta * (0.3 + 0.7 * lufada);
	}
	// inversa de giro com escala, sem a conta cheia de inverse()
	vec3 ex = MODEL_MATRIX[0].xyz, ey = MODEL_MATRIX[1].xyz, ez = MODEL_MATRIX[2].xyz;
	VERTEX += vec3(dot(ex, desvio) / dot(ex, ex), dot(ey, desvio) / dot(ey, ey), dot(ez, desvio) / dot(ez, ez));
}

void fragment() {
	if (balanco > 0.1 && !FRONT_FACING) NORMAL = -NORMAL; // a lâmina de capim recebe a mesma luz dos dois lados
	vec3 lisa = NORMAL;
	// casca: manchas, pele e riscos verticais; o fino some de longe para não cintilar
	float longe = clamp(1.0 - length(fwidth(local)) * 18.0, 0.0, 1.0);
	vec3 cor = COLOR.rgb;
	if (balanco < 0.1) { // na lâmina de capim o desenho da casca nem se vê
		float mancha = ruido(local * 6.0) - 0.5;
		float pele = (ruido(local * vec3(28.0, 11.0, 28.0)) - 0.5) * longe;
		float seco = smoothstep(0.62, 0.8, ruido(local * vec3(11.0, 5.0, 11.0) + 9.0));
		cor = COLOR.rgb * (1.0 + mancha * 0.7 + pele * 0.7);
		cor = mix(cor, vec3(dot(cor, vec3(0.4))) * vec3(1.35, 1.1, 0.7), seco * 0.4);
	}
	cor = mix(cor, vec3(0.018, 0.014, 0.012), cinza * 0.9);
	ALBEDO = cor * 0.85 * COLOR.a; // alfa do vértice = oclusão // a cor do vértice já chega linear no compatibility
#ifdef ULTRA
	// pele com poros e estrias em relevo, não só em cor
	vec3 fino = local * vec3(70.0, 24.0, 70.0);
	float alto = (ruido(fino) + ruido(fino * 2.3 + 5.0) * 0.5) * 0.007 * longe + ruido(local * vec3(28.0, 11.0, 28.0)) * 0.010;
	vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, NORMAL), r2 = cross(NORMAL, dx);
	float det = dot(dx, r1);
	NORMAL = normalize(abs(det) * NORMAL - sign(det) * (dFdx(alto) * r1 + dFdy(alto) * r2));
#endif
	if (balanco > 0.1) NORMAL = lisa; // o relevo da casca viraria listras na lâmina fina
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
}
