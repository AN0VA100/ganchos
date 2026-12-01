extends Node

signal nivel_actual_cambiado(nuevo_nivel: int)
signal pieza_gatito_obtenida(indice_pieza: int, total_actual: int)
signal pieza_gatito_perdida(indice_pieza: int, total_actual: int)
signal juego_completado()

var piezas_desbloqueadas : Array[int] = []
var nivel_actual : int = 0
var checkpoint_activo : Vector3 = Vector3(0, 0, 0)
var total_niveles : int = 15

func registrar_coleccionable(nivel_origen: int, indice_pieza: Variant) -> void:
	var indice := int(indice_pieza)
	if not piezas_desbloqueadas.has(indice):
		piezas_desbloqueadas.append(indice)
		pieza_gatito_obtenida.emit(indice, piezas_desbloqueadas.size())

func perder_ultima_pieza() -> void:
	if piezas_desbloqueadas.is_empty():
		return
	var indice_perdido : int = piezas_desbloqueadas.pop_back()
	pieza_gatito_perdida.emit(indice_perdido, piezas_desbloqueadas.size())

func actualizar_nivel_actual(nuevo_nivel: int, pos_checkpoint: Vector3) -> void:
	if nuevo_nivel > nivel_actual:
		nivel_actual = nuevo_nivel
		checkpoint_activo = pos_checkpoint
		nivel_actual_cambiado.emit(nivel_actual)
		
		if nivel_actual >= total_niveles:
			juego_completado.emit()
