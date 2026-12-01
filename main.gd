extends Node3D

@export var plantilla_nivel : PackedScene
@export var separacion_altura : float = 10.0
@export var textura_gatito : Texture2D = preload("res://gatito.png")

@onready var player : CharacterBody3D = $Player

var _label_hud : Label3D = null
var _label_victoria : Label3D = null
var _celdas_cielo : Array[MeshInstance3D] = []

func _ready() -> void:
	_encoger_base_inicial()

	var gm := get_node_or_null("/root/GameManager")
	if gm != null:
		gm.total_niveles = 15
		gm.checkpoint_activo = Vector3(0.0, -1.0, 0.0)
		gm.pieza_gatito_obtenida.connect(_on_pieza_gatito_obtenida)
		gm.pieza_gatito_perdida.connect(_on_pieza_gatito_perdida)
		gm.nivel_actual_cambiado.connect(_on_nivel_actual_cambiado)
		gm.juego_completado.connect(_mostrar_victoria)

	if plantilla_nivel != null:
		_generar_torre()

	_crear_nivel_descanso_y_cielo_teselado()
	_crear_hud_fijo_3d()

func _encoger_base_inicial() -> void:
	var base_mesh := get_node_or_null("BaseNivel0/MeshInstance3D") as MeshInstance3D
	if base_mesh != null and base_mesh.mesh is CylinderMesh:
		var c := base_mesh.mesh as CylinderMesh
		c.top_radius = 2.2
		c.bottom_radius = 2.2

	var base_col := get_node_or_null("BaseNivel0/CollisionShape3D") as CollisionShape3D
	if base_col != null and base_col.shape is CylinderShape3D:
		(base_col.shape as CylinderShape3D).radius = 2.2

	if player != null:
		player.global_position = Vector3(0.0, -1.0, 0.0)

func _generar_torre() -> void:
	for i in range(1, 16):
		var nivel_instancia := plantilla_nivel.instantiate() as Node3D
		nivel_instancia.numero_nivel = i
		nivel_instancia.position.y = i * separacion_altura

		var sentido : int = 1 if i % 2 == 0 else -1
		var velocidad_base : float = 0.025 + (i * 0.02)
		nivel_instancia.velocidad_rotacion_y = velocidad_base * sentido
		add_child(nivel_instancia)

		var coleccionables := nivel_instancia.get_node_or_null("Coleccionables")
		if coleccionables != null:
			coleccionables.rotation.y = randf_range(0.0, TAU)

func _crear_nivel_descanso_y_cielo_teselado() -> void:
	var altura_inicio_escalera : float = 15.8 * separacion_altura # Y = 158.0 (encima del Nivel 15)
	var cantidad_peldaños : int = 16
	var paso_altura : float = 3.5
	var radio_escalera : float = 11.5

	# 1. Escalera en espiral de peldaños flotantes para subir con los ganchos
	var mat_peldano := StandardMaterial3D.new()
	mat_peldano.albedo_color = Color(0.14, 0.85, 0.95)
	mat_peldano.emission_enabled = true
	mat_peldano.emission = Color(0.10, 0.65, 0.85)
	mat_peldano.emission_energy_multiplier = 1.2

	var mesh_peldano_shared := BoxMesh.new()
	mesh_peldano_shared.size = Vector3(2.2, 0.5, 2.2)
	mesh_peldano_shared.material = mat_peldano

	var shape_peldano_shared := BoxShape3D.new()
	shape_peldano_shared.size = Vector3(2.2, 0.5, 2.2)

	var altura_actual : float = altura_inicio_escalera
	for m in range(cantidad_peldaños):
		# Gira 2 vueltas completas mientras sube
		var angulo : float = (TAU * 2.0 / float(cantidad_peldaños)) * m
		altura_actual = altura_inicio_escalera + (m * paso_altura)

		var peldano := StaticBody3D.new()
		peldano.name = "PeldanoCielo_%d" % m
		peldano.position = Vector3(cos(angulo) * radio_escalera, altura_actual, sin(angulo) * radio_escalera)
		peldano.rotation.y = -angulo
		peldano.collision_layer = 6

		var mesh_inst := MeshInstance3D.new()
		mesh_inst.mesh = mesh_peldano_shared
		peldano.add_child(mesh_inst)

		var col_inst := CollisionShape3D.new()
		col_inst.shape = shape_peldano_shared
		peldano.add_child(col_inst)

		add_child(peldano)

	# 2. Plataforma final (Checkpoint en la cima de la escalera, Y ≈ 212.5)
	var altura_cima : float = altura_actual + 2.0
	var cp_final := StaticBody3D.new()
	cp_final.name = "CheckpointFinal"
	cp_final.set_script(preload("res://bloque_checkpoint.gd"))
	cp_final.position = Vector3(0.0, altura_cima, 0.0)
	cp_final.collision_layer = 6

	var mesh_cp := MeshInstance3D.new()
	mesh_cp.name = "MeshInstance3D"
	var box_cp := BoxMesh.new()
	box_cp.size = Vector3(2.4, 0.5, 2.4)
	mesh_cp.mesh = box_cp
	cp_final.add_child(mesh_cp)

	var col_cp := CollisionShape3D.new()
	var shape_cp := BoxShape3D.new()
	shape_cp.size = Vector3(2.4, 0.5, 2.4)
	col_cp.shape = shape_cp
	cp_final.add_child(col_cp)

	var area_cp := Area3D.new()
	area_cp.name = "AreaSensora"
	area_cp.collision_mask = 1
	var col_area := CollisionShape3D.new()
	var shape_area := BoxShape3D.new()
	shape_area.size = Vector3(2.8, 2.0, 2.8)
	col_area.shape = shape_area
	area_cp.add_child(col_area)
	cp_final.add_child(area_cp)

	cp_final.set("numero_nivel", 16)
	add_child(cp_final)

	# 3. Cielo teselado alto (ajustado a la altura de los 15 niveles)
	var centro_cielo := Vector3(0.0, 185.0, 0.0)
	var radio_cielo : float = 58.0

	var reps_h : int = 6
	var reps_v : int = 3
	var total_cols : int = 6 * reps_h
	var total_filas : int = 6 * reps_v

	var herramientas : Array[SurfaceTool] = []
	for i in range(36):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		herramientas.append(st)

	var phi_horizonte : float = deg_to_rad(92.0)
	var phi_cenit : float = deg_to_rad(6.0)
	var margen_pieza : float = 0.04

	for r in range(total_filas):
		var p_fila : int = r % 6
		var t_r0 : float = (float(r) + margen_pieza) / float(total_filas)
		var t_r1 : float = (float(r + 1) - margen_pieza) / float(total_filas)
		var phi0 : float = lerpf(phi_horizonte, phi_cenit, t_r0)
		var phi1 : float = lerpf(phi_horizonte, phi_cenit, t_r1)

		var v0 : float = float(p_fila) / 6.0
		var v1 : float = float(p_fila + 1) / 6.0

		for c in range(total_cols):
			var p_col : int = c % 6
			var idx_pieza : int = p_fila * 6 + p_col
			var st : SurfaceTool = herramientas[idx_pieza]

			var t_c0 : float = (float(c) + margen_pieza) / float(total_cols)
			var t_c1 : float = (float(c + 1) - margen_pieza) / float(total_cols)
			var theta0 : float = t_c0 * TAU
			var theta1 : float = t_c1 * TAU

			var u0 : float = float(p_col) / 6.0
			var u1 : float = float(p_col + 1) / 6.0

			var tl := _punto_esfera(radio_cielo, theta1, phi1)
			var tr := _punto_esfera(radio_cielo, theta0, phi1)
			var br := _punto_esfera(radio_cielo, theta0, phi0)
			var bl := _punto_esfera(radio_cielo, theta1, phi0)

			# Triángulo 1 (sentido horario visto desde el interior)
			st.set_uv(Vector2(u0, v0))
			st.add_vertex(tl)
			st.set_uv(Vector2(u1, v0))
			st.add_vertex(tr)
			st.set_uv(Vector2(u1, v1))
			st.add_vertex(br)

			# Triángulo 2
			st.set_uv(Vector2(u0, v0))
			st.add_vertex(tl)
			st.set_uv(Vector2(u1, v1))
			st.add_vertex(br)
			st.set_uv(Vector2(u0, v1))
			st.add_vertex(bl)

	_celdas_cielo.clear()
	for idx in range(36):
		var mesh_inst := MeshInstance3D.new()
		mesh_inst.name = "CieloPieza_%d" % idx
		mesh_inst.position = centro_cielo
		mesh_inst.mesh = herramientas[idx].commit()

		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		if textura_gatito != null:
			mat.albedo_texture = textura_gatito
		mat.albedo_color = Color(0.10, 0.13, 0.19, 1.0)
		mesh_inst.material_override = mat

		add_child(mesh_inst)
		_celdas_cielo.append(mesh_inst)

func _punto_esfera(radio: float, theta: float, phi: float) -> Vector3:
	return Vector3(
		radio * sin(phi) * sin(theta),
		radio * cos(phi),
		radio * sin(phi) * cos(theta)
	)

func _crear_hud_fijo_3d() -> void:
	var head := player.get_node_or_null("Head")
	if head == null:
		return

	_label_hud = Label3D.new()
	_label_hud.name = "LabelHUD"
	_label_hud.position = Vector3(0.0, 0.72, -3.0)
	_label_hud.font_size = 28
	_label_hud.pixel_size = 0.0045
	_label_hud.modulate = Color(0.14, 1.0, 0.98)
	_label_hud.text = "Piezas Gatito: 0 / 30  |  Nivel: 0 / 15"
	head.add_child(_label_hud)

	_label_victoria = Label3D.new()
	_label_victoria.name = "LabelVictoria"
	_label_victoria.position = Vector3(0.0, 0.25, -3.2)
	_label_victoria.font_size = 34
	_label_victoria.pixel_size = 0.0055
	_label_victoria.modulate = Color(1.0, 0.9, 0.2)
	_label_victoria.visible = false
	head.add_child(_label_victoria)

func _actualizar_textos_progreso(total_actual: int) -> void:
	var gm := get_node_or_null("/root/GameManager")
	var nivel : int = gm.nivel_actual if gm != null else 0
	if _label_hud != null:
		_label_hud.text = "Piezas Gatito: %d / 30  |  Nivel: %d / 15" % [total_actual, mini(nivel, 15)]

func _on_pieza_gatito_obtenida(indice_pieza: int, total_actual: int) -> void:
	if indice_pieza >= 0 and indice_pieza < _celdas_cielo.size():
		var mat := _celdas_cielo[indice_pieza].material_override as StandardMaterial3D
		if mat != null:
			mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	_actualizar_textos_progreso(total_actual)

func _on_pieza_gatito_perdida(indice_pieza: int, total_actual: int) -> void:
	if indice_pieza >= 0 and indice_pieza < _celdas_cielo.size():
		var mat := _celdas_cielo[indice_pieza].material_override as StandardMaterial3D
		if mat != null:
			mat.albedo_color = Color(0.10, 0.13, 0.19, 1.0)
	_actualizar_textos_progreso(total_actual)

func _on_nivel_actual_cambiado(_nuevo_nivel: int) -> void:
	var gm := get_node_or_null("/root/GameManager")
	var total : int = gm.piezas_desbloqueadas.size() if gm != null else 0
	_actualizar_textos_progreso(total)

func _mostrar_victoria() -> void:
	for idx_final in range(30, 36):
		if idx_final < _celdas_cielo.size():
			var mat := _celdas_cielo[idx_final].material_override as StandardMaterial3D
			if mat != null:
				mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)

	if _label_victoria != null:
		var gm := get_node_or_null("/root/GameManager")
		var recolectadas : int = gm.piezas_desbloqueadas.size() if gm != null else 0
		_label_victoria.visible = true
		if recolectadas >= 30:
			_label_victoria.text = "¡CÚPULA COMPLETADA!\n30 / 30 piezas del gatito"
		else:
			_label_victoria.text = "¡CIMA ALCANZADA! (%d / 30 piezas)\nPuedes bajar a buscar las piezas faltantes" % recolectadas
