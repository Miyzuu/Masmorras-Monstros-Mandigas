shader_type spatial;
render_mode unshaded, blend_add, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
// Luz volumétrica: poeira no ar acesa pelo sol ou pela lua. Cada ponto da tela anda até o astro; o que tapa o céu no caminho faz a sombra do raio.
uniform sampler2D fundo : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec2 astro; // lugar dele na tela, de 0 a 1; pode ficar fora
uniform vec3 cor : source_color;
uniform float forca = 0.0;
const int PASSOS = 24;
const float CEU = 199.0; // m: a câmera alcança 200; só o que passa disso é céu aberto

void vertex() {
	POSITION = vec4(VERTEX.xy, 0.5, 1.0);
}

vec3 lugar(vec2 uv, mat4 volta) {
	vec4 p = volta * vec4(vec3(uv, textureLod(fundo, uv, 0.0).r) * 2.0 - 1.0, 1.0);
	return p.xyz / p.w;
}

void fragment() {
	vec2 falta = astro - SCREEN_UV;
	float longe = length(falta * vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0));
	vec2 passo = falta * min(1.0, 0.75 / max(longe, 0.001)) / float(PASSOS);
	// começo de cada pixel deslocado: troca as faixas por um grão fino
	vec2 uv = SCREEN_UV + passo * fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	float luz = 0.0, soma = 0.0, peso = 1.0;
	for (int i = 0; i < PASSOS; i++) {
		if (uv.x >= 0.0 && uv.x <= 1.0 && uv.y >= 0.0 && uv.y <= 1.0) luz += peso * step(CEU, -lugar(uv, INV_PROJECTION_MATRIX).z);
		else luz += peso * 0.6; // fora da tela não se sabe o que há: meia luz
		soma += peso;
		peso *= 0.95;
		uv += passo;
	}
	// quanto mais ar até a superfície, mais poeira acesa
	float ar = 1.0 - exp(-length(lugar(SCREEN_UV, INV_PROJECTION_MATRIX)) * 0.045);
	float halo = 0.75 * exp(-longe * 3.5) + 0.3 * exp(-longe * 1.2);
	ALBEDO = cor * forca * halo * ar * pow(luz / soma, 1.5);
}
