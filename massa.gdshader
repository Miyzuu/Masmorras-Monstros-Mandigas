shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
#include "massa.gdshaderinc"
// A luz é a do mapa: sol ou lua, ambiente e, por baixo, o clarão da própria magia.
uniform float aceso = 0.0; // 1 brilha sozinho e alimenta o bloom, 0 depende da luz
uniform vec3 luz = vec3(0.4, 0.8, 0.4);
uniform vec3 cor_luz = vec3(0.7);
uniform vec3 cor_ambiente = vec3(0.3);
uniform vec3 clarao = vec3(0.0); // luz do fogo ou do raio na fumaça
uniform float fundura = 1.6; // m de matéria que a luz atravessa: o pé e o miolo escurecem
uniform sampler2D cena : hint_depth_texture, filter_nearest, repeat_disable;

void fragment() {
	vec3 olhar = PROJECTION_MATRIX[3][3] == 1.0 ? vec3(0.0, 0.0, 1.0) : VIEW; // isométrica: o olhar é um só
	vec3 olho = normalize((INV_VIEW_MATRIX * vec4(olhar, 0.0)).xyz), n = normalize(cara);
	float grao = ruido(dentro * 2.6 + vec3(0.0, -idade * 3.0, 0.0));
	float frente = max(dot(n, olho), 0.0) - (grao - 0.35) * 0.55 * mole;
	float a = opaco * cobre(frente);
	if (a < 0.004) discard;
	// encosta macio no que está atrás, sem corte reto
	vec4 atras = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, textureLod(cena, SCREEN_UV, 0.0).r) * 2.0 - 1.0, 1.0);
	a *= mix(1.0, smoothstep(0.0, 0.22, VERTEX.z - atras.z / atras.w), mole);
	float passo = clamp(idade * 1.05 + (0.5 - frente) * 0.22 + (grao - 0.5) * 0.25 + (sorteio - 0.5) * 0.15, 0.0, 0.999) * 4.0;
	vec3 c = mix(cores[int(passo)], cores[min(int(passo) + 1, 4)], smoothstep(0.0, 1.0, fract(passo)));
	float sol = smoothstep(-0.55, 0.95, dot(n, normalize(luz)) + (grao - 0.5) * 0.5);
	float funda = mix(0.4, 1.0, smoothstep(0.0, fundura, no_alto)); // sombra da nuvem nela mesma
	vec3 recebe = cor_luz * sol * funda + cor_ambiente * mix(0.55, 1.0, n.y * 0.5 + 0.5) * mix(0.6, 1.0, funda);
	recebe += clarao * (0.35 + 0.65 * max(-n.y, 0.0)) * exp(-no_alto * 0.9);
	vec3 fogo = c * (0.95 + 0.4 * (1.0 - idade) * max(frente, 0.0));
	ALBEDO = mix(c * recebe, fogo, aceso);
	ALPHA = a;
}
