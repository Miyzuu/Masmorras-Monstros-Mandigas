extends "res://bebe.gd"
## Gesto da magia: a mão esquerda se abre para a frente, por cima do clipe em curso e da arma.

const SOBE_MAO := 0.14 # s
const SEGURA := 0.3
const FIM := 0.5


func comeca_magia() -> void:
	t = 0.0
	active = true
	set_process(true)


func _process(delta: float) -> void:
	t += delta
	if t >= FIM:
		active = false
		set_process(false)


func _process_modification_with_delta(_delta: float) -> void:
	var forca := passo(0.0, SOBE_MAO) * (1.0 - passo(SEGURA, FIM))
	var peito := osso.get_bone_global_pose(osso.find_bone("peito"))
	var pulso := peito.origin + Vector3(0.1, 0.06, 0.5)
	braco("L", 1.0, pulso, mao(Vector3.RIGHT, Vector3(0, 1, 0.25), 1.0), Vector3(0.7, -1, 0), forca)
	for dedo: String in DEDOS:
		for junta: int in [1, 2, 3]:
			dobra("%s_%d_L" % [dedo, junta], Vector3.RIGHT, -8.0, forca)


func mao_no_mundo() -> Vector3:
	return osso.global_transform * osso.get_bone_global_pose(osso.find_bone("mao_L")).origin + Vector3(0, 0.05, 0)
