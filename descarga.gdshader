shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
// Raio: COLOR.a = 1 é o miolo, cheio; abaixo disso é a luz em volta, que apaga na borda do tubo.
uniform float forca = 1.0;

void fragment() {
	float frente = smoothstep(0.3, 1.0, abs(dot(NORMAL, PROJECTION_MATRIX[3][3] == 1.0 ? vec3(0.0, 0.0, 1.0) : VIEW))); // some antes da quina do tubo
	ALBEDO = COLOR.rgb * (COLOR.a > 0.99 ? 2.2 : 1.0); // o miolo passa do branco e alimenta o bloom
	ALPHA = forca * (COLOR.a > 0.99 ? 1.0 : COLOR.a * frente * frente);
}
