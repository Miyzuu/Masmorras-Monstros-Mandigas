extends Node
## Hora do mundo. Um dia inteiro dura 2,4 horas reais (1 hora do jogo = 6 minutos). Para com o jogo pausado.

const DIA := 2.4 * 3600.0 # segundos reais por dia
const INICIO := 7.0
var hora := INICIO


func _process(delta: float) -> void:
	avanca(delta * 24.0 / DIA)


func avanca(horas: float) -> void:
	hora = fposmod(hora + horas, 24.0)


func texto() -> String:
	return "%02d:%02d" % [int(hora), int(fmod(hora, 1.0) * 60.0)]
