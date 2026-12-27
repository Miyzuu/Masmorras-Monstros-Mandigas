shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Risco de vento: uma fita em hélice por onde a luz corre, com cabeça fina e cauda que apaga.
uniform vec3 cor : source_color;
uniform float t = 0.0; // 0 a 1
uniform float cauda = 0.55;
uniform float opaco = 0.75;
uniform vec3 clareia = vec3(1.0); // luz da hora: o vento não brilha no escuro

void fragment() {
	float cabeca = t * (1.0 + cauda);
	float ao_longo = smoothstep(cabeca - cauda, cabeca, UV.x) * smoothstep(cabeca + 0.02, cabeca - 0.03, UV.x);
	float meio = 1.0 - abs(UV.y * 2.0 - 1.0);
	float a = opaco * ao_longo * smoothstep(0.0, 0.75, meio * mix(0.6, 1.0, ao_longo));
	ALBEDO = mix(cor, vec3(1.0), smoothstep(0.55, 1.0, meio) * ao_longo * 0.6) * clareia;
	ALPHA = a;
}
