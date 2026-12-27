extends SceneTree
## Refaz texturas/sorteio.res, a tabela do ruído do chão: o mesmo sorteio que chao.gdshader calculava por ponto.
## A conta usa seno na placa de vídeo e muda de uma placa para outra; a tabela fixa o desenho aprovado.
## Uso, com janela: Godot --path . --script texturas/sorteio.gd
const LADO := 1024
const CONTA := "shader_type canvas_item;
void fragment() {
	vec2 i = floor(FRAGCOORD.xy);
	i -= step(768.0, i) * 1024.0; // de -256 a 767: cobre toda a área andável
	float s = fract(sin(dot(i, vec2(127.1, 311.7))) * 43758.5453) * 65535.0;
	COLOR = vec4(floor(s / 256.0) / 255.0, floor(mod(s, 256.0)) / 255.0, 0.0, 1.0);
}"


func _initialize() -> void:
	var tela := SubViewport.new()
	tela.size = Vector2i(LADO, LADO)
	tela.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var quadro := ColorRect.new()
	quadro.size = tela.size
	var conta := Shader.new()
	conta.code = CONTA
	var mat := ShaderMaterial.new()
	mat.shader = conta
	quadro.material = mat
	tela.add_child(quadro)
	await process_frame
	root.add_child(tela)
	for i in 3:
		await process_frame
	var pares := tela.get_texture().get_image()
	var tabela := Image.create_empty(LADO, LADO, false, Image.FORMAT_RF)
	for y in LADO:
		for x in LADO:
			var c := pares.get_pixel(x, y)
			tabela.set_pixel(x, y, Color((c.r8 * 256.0 + c.g8) / 65535.0, 0, 0))
	tabela.convert(Image.FORMAT_RH)
	print("SORTEIO ", ResourceSaver.save(ImageTexture.create_from_image(tabela), "res://texturas/sorteio.res", ResourceSaver.FLAG_COMPRESS), " amostra ", tabela.get_pixel(5, 5).r)
	quit()
