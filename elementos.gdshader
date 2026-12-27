shader_type spatial;
render_mode depth_draw_never, cull_disabled, shadows_disabled;
// O que os elementos deixam no chão. campo: R = estado, G = quanto resta, B = mato queimado (mandinga.gd).
uniform sampler2D campo : filter_linear, repeat_disable;
uniform vec2 celulas;
uniform vec3 cores[22] : source_color;

float h2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float ruido(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	// quase todo o plano está vazio: sai antes das contas
	vec2 vivo = texture(campo, UV).gb;
	for (int i = 0; i < 4; i++) vivo = max(vivo, texture(campo, UV + vec2(float(i & 1) * 2.0 - 1.0, float(i >> 1) * 2.0 - 1.0) * 0.75 / celulas).gb);
	if (max(vivo.x, vivo.y) < 0.01) discard;
	vec2 p = UV * celulas;
	vec2 torto = vec2(ruido(p * 1.7), ruido(p * 1.7 + 40.0)) - 0.5; // borda irregular, sem quadrados
	// o número do estado não pode ser misturado com o do vizinho: lê a célula inteira
	vec4 perto = texelFetch(campo, ivec2(clamp(p + torto * 0.9, vec2(0.0), celulas - 1.0)), 0);
	vec4 suave = texture(campo, (p + torto * 0.5) / celulas);
	int id = int(perto.r + 0.5);
	float grao = ruido(p * 9.0) * 0.6 + ruido(p * 23.0) * 0.4;
	float ha = smoothstep(0.04, 0.4, suave.g);
	vec3 cor = vec3(0.012, 0.009, 0.007); // cinza do que queimou
	float alfa = smoothstep(0.08, 0.6, suave.b) * (0.55 + 0.35 * grao);
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
	if (id > 0 && ha > 0.0) {
		vec3 c = cores[id];
		float a = 0.0;
		if (id == 2) { c = vec3(0.03, 0.022, 0.016); a = 0.5; ROUGHNESS = 0.12; SPECULAR = 0.6; } // terra molhada
		else if (id == 12) { c *= 0.75 + 0.35 * grao; a = 0.72; ROUGHNESS = 0.15; SPECULAR = 0.7; } // gelo
		else if (id == 14) { c *= 0.35 + 0.3 * grao; a = 0.85; ROUGHNESS = 0.35; SPECULAR = 0.4; } // lama
		else if (id == 8) { // lava: crosta escura com fendas acesas
			float fenda = smoothstep(0.35, 0.75, ruido(p * 3.0 + vec2(TIME * 0.12, 0.0)) * 0.6 + ruido(p * 7.0 - TIME * 0.1) * 0.5);
			EMISSION = mix(vec3(0.25, 0.02, 0.0), vec3(1.6, 0.42, 0.05), fenda) * ha;
			c = vec3(0.03, 0.01, 0.006); a = 0.95;
		} else if (id == 1 || id == 9) { // brasa debaixo da chama
			EMISSION = vec3(1.0, 0.25, 0.03) * smoothstep(0.55, 0.8, grao) * ha;
			c = vec3(0.02, 0.012, 0.008); a = 0.7;
		} else if (id == 13) { // descarga correndo na água
			float raio = smoothstep(0.06, 0.0, abs(ruido(p * 2.2 + floor(TIME * 18.0) * 7.3) - 0.5));
			EMISSION = c * raio * 2.5 * ha;
			a = 0.25 + raio * 0.6;
		} else if (id == 4 || id == 15 || id == 20) { c = mix(c, vec3(0.22, 0.17, 0.04), 0.6) * (0.3 + 0.35 * grao); a = 0.6; ROUGHNESS = 0.3; SPECULAR = 0.4; } // veneno, peçonha, praga
		else if (id == 6) { c *= 0.35 + 0.4 * grao; a = 0.7; } // terra solta
		else a = 0.12; // névoa e afins ficam no ar: chama.gdshader
		a *= ha;
		cor = mix(cor, c, a / max(a + alfa * (1.0 - a), 0.001));
		alfa = a + alfa * (1.0 - a);
	}
	ALBEDO = cor;
	ALPHA = alfa;
}
