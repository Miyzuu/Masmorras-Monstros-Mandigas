extends SceneTree
## Fontes: a do projeto carrega, todo texto do jogo tem letra nela e os algarismos têm a mesma largura.


func _initialize() -> void:
	await process_frame
	var falhas := 0
	var texto := ThemeDB.fallback_font
	if texto.resource_path != "res://fontes/texto.tres":
		falhas += 1
		print("FALHA fonte do projeto ", texto.resource_path)
	var aspas := RegEx.create_from_string("\"((?:[^\"\\\\]|\\\\.)*)\"")
	for pasta: String in ["res://scripts/", "res://scenes/", "res://"]:
		for arquivo in DirAccess.get_files_at(pasta):
			if arquivo.get_extension() not in ["gd", "tscn"] or arquivo.begins_with("teste"):
				continue
			for achado in aspas.search_all(FileAccess.get_file_as_string(pasta + arquivo)):
				for letra in achado.get_string(1):
					if letra.unicode_at(0) > 32 and not (texto.has_char(letra.unicode_at(0)) and MenuVisual.NUMERO.has_char(letra.unicode_at(0))):
						falhas += 1
						print("FALHA sem letra ", letra, " em ", arquivo)
	for letra in "AÁÂÃÀBCÇDEÉÊFGHIÍJKLMNOÓÔÕPQRSTUÚVWXYZaáâãàbcçdeéêfghiíjklmnoóôõpqrstuúvwxyz?!-3":
		if not MenuVisual.TITULO.has_char(letra.unicode_at(0)):
			falhas += 1
			print("FALHA título sem ", letra)
	for fonte: Font in [texto, MenuVisual.NUMERO]:
		if fonte.get_string_size("111", 0, -1, 40).x != fonte.get_string_size("888", 0, -1, 40).x:
			falhas += 1
			print("FALHA algarismos desiguais")
	if MenuVisual.fonte("EXPLOSÃO", true) != MenuVisual.TITULO or MenuVisual.fonte("-25", true) != MenuVisual.NUMERO or MenuVisual.fonte("3M", true) != MenuVisual.TITULO:
		falhas += 1
		print("FALHA escolha da fonte")
	print("TESTE fontes falhas=", falhas)
	quit(falhas)
