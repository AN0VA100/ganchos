extends Node3D

@export var numero_nivel : int = 1
@export var velocidad_rotacion_y : float = 0.3
@export var cantidad_bloques : int = 30
@export var radio_interno : float = 6.0
@export var radio_externo : float = 15.5
@export var tamano_bloque : Vector3 = Vector3(1.25, 0.6, 1.25)
@export var movimiento_activo : bool = true
@export var textura_gatito : Texture2D = preload("res://gatito.png")

const SCRIPT_DANGER := preload("res://bloque_danger_1.gd")

@onready var piso_giratorio : Node3D = $PisoGiratorio
@onready var carrete_1 : Area3D = get_node_or_null("Coleccionables/Carrete1")
@onready var carrete_2 : Area3D = get_node_or_null("Coleccionables/Carrete2")

var checkpoint_pos : Marker3D = null
var _carretes_recogidos : Dictionary = {}
var _piezas_por_indice : Dictionary = {}
var _nivel_completado_checkpoint : bool = false

var _mat_seguro : StandardMaterial3D
var _mat_danger : StandardMaterial3D

func _ready() -> void:
	_inicializar_materiales()
	_generar_bloques_procedurales()
	_configurar_piezas_rompecabezas()
	_crear_bloque_checkpoint() # <-- AÑADIR AQUI
	
	var gm := get_node_or_null("/root/GameManager")
	if gm != null:
		gm.pieza_gatito_perdida.connect(_on_pieza_perdida_global)

func _crear_bloque_checkpoint() -> void:
	var cp := StaticBody3D.new()
	cp.name = "CheckpointFijo"
	cp.set_script(preload("res://bloque_checkpoint.gd"))

	# Posición aleatoria dentro del anillo del piso
	var angulo_cp : float = randf_range(0.0, TAU)
	var radio_cp : float = randf_range(radio_interno * 0.85, radio_externo * 0.85)
	var altura_cp : float = randf_range(-1.0, 1.2)
	cp.position = Vector3(cos(angulo_cp) * radio_cp, altura_cp, sin(angulo_cp) * radio_cp)
	cp.rotation.y = -angulo_cp

	# Bloque compacto de 1.4 x 0.55 x 1.4 m
	var mesh_cp := MeshInstance3D.new()
	mesh_cp.name = "MeshInstance3D"
	var box_cp := BoxMesh.new()
	box_cp.size = Vector3(1.4, 0.55, 1.4)
	mesh_cp.mesh = box_cp
	cp.add_child(mesh_cp)

	var col_cp := CollisionShape3D.new()
	var shape_cp := BoxShape3D.new()
	shape_cp.size = Vector3(1.4, 0.55, 1.4)
	col_cp.shape = shape_cp
	cp.add_child(col_cp)
	cp.collision_layer = 6

	# Área sensora ligeramente más amplia para activarlo al aterrizar o rozarlo
	var area_cp := Area3D.new()
	area_cp.name = "AreaSensora"
	area_cp.collision_mask = 1
	var col_area := CollisionShape3D.new()
	var shape_area := BoxShape3D.new()
	shape_area.size = Vector3(2.0, 1.8, 2.0)
	col_area.shape = shape_area
	area_cp.add_child(col_area)
	cp.add_child(area_cp)

	cp.set("numero_nivel", numero_nivel)
	add_child(cp)

func _configurar_piezas_rompecabezas() -> void:
	var indice_base : int = (numero_nivel - 1) * 2
	var lista_piezas := [
		{"nodo": carrete_1, "indice": indice_base},
		{"nodo": carrete_2, "indice": indice_base + 1}
	]

	for item in lista_piezas:
		var nodo : Area3D = item["nodo"]
		var idx : int = item["indice"]
		if nodo != null:
			nodo.monitoring = true
			nodo.collision_mask = 1
			var col_shape := nodo.get_node_or_null("CollisionShape3D") as CollisionShape3D
			if col_shape != null and col_shape.shape is SphereShape3D:
				(col_shape.shape as SphereShape3D).radius = 1.6

			_carretes_recogidos[nodo.get_instance_id()] = false
			_piezas_por_indice[idx] = nodo
			_aplicar_recorte_gatito(nodo, idx)
			if not nodo.body_entered.is_connected(_on_pieza_body_entered):
				nodo.body_entered.connect(_on_pieza_body_entered.bind(nodo, idx))

func _on_pieza_perdida_global(indice_perdido: int, _total: int) -> void:
	if _piezas_por_indice.has(indice_perdido):
		var pieza : Area3D = _piezas_por_indice[indice_perdido]
		if pieza != null and is_instance_valid(pieza):
			_carretes_recogidos[pieza.get_instance_id()] = false
			pieza.visible = true
			pieza.set_deferred("monitoring", true)

func _aplicar_recorte_gatito(pieza: Area3D, indice: int) -> void:
	var mesh_inst := pieza.get_node_or_null("MeshInstance3D") as MeshInstance3D
	if mesh_inst == null or textura_gatito == null:
		return

	var ficha_mesh := BoxMesh.new()
	ficha_mesh.size = Vector3(1.2, 1.2, 0.15)
	mesh_inst.mesh = ficha_mesh

	var cols : int = 6
	var filas : int = 6
	var col : int = indice % cols
	var fila : int = indice / cols

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = textura_gatito
	mat.emission_enabled = true
	mat.emission_texture = textura_gatito
	mat.emission_energy_multiplier = 0.85
	mat.uv1_scale = Vector3(1.0 / cols, 1.0 / filas, 1.0)
	mat.uv1_offset = Vector3(float(col) / cols, float(fila) / filas, 0.0)
	mesh_inst.material_override = mat

func _inicializar_materiales() -> void:
	_mat_seguro = StandardMaterial3D.new()
	_mat_seguro.albedo_color = Color(0.14, 1.0, 0.98)
	_mat_seguro.emission_enabled = true
	_mat_seguro.emission = Color(0.14, 1.0, 0.98)
	_mat_seguro.emission_energy_multiplier = 1.6

	_mat_danger = StandardMaterial3D.new()
	_mat_danger.albedo_color = Color(1.0, 0.15, 0.15)
	_mat_danger.emission_enabled = true
	_mat_danger.emission = Color(1.0, 0.15, 0.15)
	_mat_danger.emission_energy_multiplier = 1.8

func _generar_bloques_procedurales() -> void:
	if piso_giratorio == null:
		return

	for hijo in piso_giratorio.get_children():
		hijo.queue_free()

	var cantidad_danger : int = clampi(5 + int(numero_nivel / 2.5), 6, 12)
	var tipos : Array[bool] = []
	for i in range(cantidad_bloques):
		tipos.append(i < cantidad_danger)
	tipos.shuffle()

	var mesh_seguro := BoxMesh.new()
	mesh_seguro.size = tamano_bloque
	mesh_seguro.material = _mat_seguro

	var mesh_danger := BoxMesh.new()
	mesh_danger.size = tamano_bloque
	mesh_danger.material = _mat_danger

	var shared_shape := BoxShape3D.new()
	shared_shape.size = tamano_bloque

	var area_shape := BoxShape3D.new()
	area_shape.size = tamano_bloque + Vector3(0.2, 0.4, 0.2)

	var anillos : int = 3
	var por_anillo : int = ceili(float(cantidad_bloques) / float(anillos))

	for i in range(cantidad_bloques):
		var es_danger : bool = tipos[i]
		var idx_anillo : int = i % anillos
		var idx_en_anillo : int = i / anillos

		var t_anillo : float = float(idx_anillo) / float(max(1, anillos - 1))
		var radio_base : float = lerpf(radio_interno, radio_externo, t_anillo)
		var radio : float = radio_base + randf_range(-0.9, 0.9)

		var desfase_angular : float = idx_anillo * 0.35
		var angulo : float = (TAU / float(por_anillo)) * idx_en_anillo + desfase_angular + randf_range(-0.12, 0.12)
		var offset_y : float = randf_range(-1.8, 2.0)

		var bloque := StaticBody3D.new()
		bloque.name = ("BloqueDanger_%d" % i) if es_danger else ("BloqueSeguro_%d" % i)
		bloque.position = Vector3(cos(angulo) * radio, offset_y, sin(angulo) * radio)
		bloque.rotation.y = -angulo

		var mesh_inst := MeshInstance3D.new()
		mesh_inst.mesh = mesh_danger if es_danger else mesh_seguro
		bloque.add_child(mesh_inst)

		var col_shape := CollisionShape3D.new()
		col_shape.shape = shared_shape
		bloque.add_child(col_shape)

		if es_danger:
			bloque.collision_layer = 12
			bloque.set_script(SCRIPT_DANGER)

			var area := Area3D.new()
			area.name = "AreaSensora"
			var area_col := CollisionShape3D.new()
			area_col.shape = area_shape
			area.add_child(area_col)
			bloque.add_child(area)
		else:
			bloque.collision_layer = 6

		piso_giratorio.add_child(bloque)

func _process(delta: float) -> void:
	# Ahora _process SOLO hace girar las plataformas y los carretes
	
	for carrete in [carrete_1, carrete_2]:
		if carrete != null and is_instance_valid(carrete) and carrete.visible:
			carrete.rotate_y(2.2 * delta)
	
	if not movimiento_activo:
		return
	
	if piso_giratorio != null:
		piso_giratorio.rotate_y(velocidad_rotacion_y * delta)
			
func _on_pieza_body_entered(body: Node3D, pieza: Area3D, indice_pieza: int) -> void:
	if not body.is_in_group("player"):
		return

	var id := pieza.get_instance_id()
	if _carretes_recogidos.get(id, false):
		return

	_carretes_recogidos[id] = true
	pieza.visible = false
	pieza.set_deferred("monitoring", false)

	var gm := get_node_or_null("/root/GameManager")
	if gm != null:
		gm.registrar_coleccionable(numero_nivel, indice_pieza)

func _buscar_jugador() -> Node3D:
	var jugadores := get_tree().get_nodes_in_group("player")
	if jugadores.size() > 0:
		return jugadores[0] as Node3D
	return null
