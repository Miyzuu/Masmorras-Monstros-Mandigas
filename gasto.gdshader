shader_type spatial;
render_mode cull_disabled;
// Armas e couro: cor, relevo e brilho por textura, no tamanho real, sem emenda (três planos).
// Vértice: R = quina gasta, G = canto livre de sujeira. O comprimento da peça é o Z.
uniform sampler2D cor_t : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_t : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D uso_t : repeat_enable, filter_linear_mipmap_anisotropic; // R oclusão, G brilho
uniform float escala = 4.0;
uniform vec3 tinta = vec3(1.0);
uniform vec3 gasto = vec3(0.5);
uniform float gasto_brilho = 0.3;
uniform float relevo = 1.0;
uniform float reflexo = 0.0;
uniform vec3 ceu_alto = vec3(0.3, 0.5, 0.7);
uniform vec3 ceu_baixo = vec3(0.8, 0.7, 0.6);
varying vec3 lugar;
varying vec3 face;
varying mat3 gira;

void vertex() {
	lugar = VERTEX * escala;
	face = NORMAL;
	gira = MODEL_NORMAL_MATRIX;
}

void fragment() {
	vec3 n = normalize(face) * (FRONT_FACING ? 1.0 : -1.0);
	vec3 w = pow(abs(n), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec2 a = lugar.yz, b = lugar.xz, c = lugar.xy;
	vec3 cor = texture(cor_t, a).rgb * w.x + texture(cor_t, b).rgb * w.y + texture(cor_t, c).rgb * w.z;
	vec3 uso = texture(uso_t, a).rgb * w.x + texture(uso_t, b).rgb * w.y + texture(uso_t, c).rgb * w.z;
	vec2 ta = texture(normal_t, a).rg * 2.0 - 1.0, tb = texture(normal_t, b).rg * 2.0 - 1.0, tc = texture(normal_t, c).rg * 2.0 - 1.0;
	vec3 torto = vec3(0.0, ta.x, -ta.y) * w.x + vec3(tb.x, 0.0, -tb.y) * w.y + vec3(tc.x, -tc.y, 0.0) * w.z;
	// a quina perde o acabamento aos pedaços, onde a textura já é clara
	float quina = smoothstep(0.35, 0.8, COLOR.r + (uso.g - 0.5) * -0.6);
	cor = mix(cor * tinta, gasto, quina * 0.85);
	float sujo = (1.0 - COLOR.g) * 0.9;
	cor = mix(cor, vec3(0.20, 0.145, 0.095), sujo * 0.55);
	float aspero = clamp(mix(uso.g, gasto_brilho, quina) + sujo * 0.35, 0.08, 1.0);
	vec3 no_mundo = normalize(gira * normalize(n + torto * relevo));
	NORMAL = normalize((VIEW_MATRIX * vec4(no_mundo, 0.0)).xyz);
	vec3 volta = reflect((INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz, no_mundo);
	float raso = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	vec3 ceu = mix(ceu_baixo, ceu_alto, smoothstep(0.0, 0.7, volta.y)) * mix(0.35, 1.0, smoothstep(-0.35 - aspero * 0.4, 0.1 + aspero * 0.4, volta.y));
	ALBEDO = cor * mix(1.0, uso.r, 0.6);
	ROUGHNESS = aspero;
	SPECULAR = 0.5 + reflexo * 0.5;
	EMISSION = ceu * mix(cor, vec3(1.0), 0.25) * (reflexo + raso * 0.25) * (1.0 - aspero) * COLOR.g;
}
