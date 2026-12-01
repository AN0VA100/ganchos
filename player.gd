extends CharacterBody3D

@export var gravedad : float = 16.0
@export var amortiguamiento_aire : float = 0.995
@export var friccion_suelo : float = 12.0
@export var sensibilidad_raton : float = 0.003
@export var sensibilidad_giroscopio : float = 1.0

# --- Configuración de Carrete Manual ---
@export var distancia_maxima_gancho : float = 40.0
@export var velocidad_recogida_manual : float = 12.0
@export var distancia_parada : float = 1.6
@export_range(0.0, 1.0) var factor_arrastre_bloque : float = 1.0

var enganchado_izq : bool = false
var collider_izq : Node3D = null
var ancla_local_izq : Vector3 = Vector3.ZERO
var punto_ancla_izq : Vector3 = Vector3.ZERO
var longitud_cuerda_izq : float = 0.0

var enganchado_der : bool = false
var collider_der : Node3D = null
var ancla_local_der : Vector3 = Vector3.ZERO
var punto_ancla_der : Vector3 = Vector3.ZERO
var longitud_cuerda_der : float = 0.0

var _gatillo_previo_izq : bool = false
var _gatillo_previo_der : bool = false
var _mouse_delta_acumulado : Vector2 = Vector2.ZERO
var _desplazamiento_ancla : Vector3 = Vector3.ZERO

@onready var head : Node3D = $Head
@onready var ray_izq : RayCast3D = $Head/RayCastLeft
@onready var ray_der : RayCast3D = $Head/RayCastRight
@onready var muzzle_izq : Marker3D = $Head/ArmLeft/MuzzleLeft
@onready var muzzle_der : Marker3D = $Head/ArmRight/MuzzleRight
@onready var rope_renderer : MeshInstance3D = $RopeRenderer

var _rope_mesh : ImmediateMesh
var _mat_cuerda_izq : StandardMaterial3D
var _mat_cuerda_der : StandardMaterial3D
var _reticula : MeshInstance3D
var _mat_reticula : StandardMaterial3D

func _ready() -> void:
	add_to_group("player")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	ray_izq.target_position = Vector3(0, 0, -distancia_maxima_gancho)
	ray_der.target_position = Vector3(0, 0, -distancia_maxima_gancho)

	_crear_reticula_visual()

	_rope_mesh = rope_renderer.mesh as ImmediateMesh
	if _rope_mesh == null:
		_rope_mesh = ImmediateMesh.new()
		rope_renderer.mesh = _rope_mesh

	_mat_cuerda_izq = StandardMaterial3D.new()
	_mat_cuerda_izq.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_cuerda_izq.albedo_color = Color(0.1, 0.9, 1.0)

	_mat_cuerda_der = StandardMaterial3D.new()
	_mat_cuerda_der.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_cuerda_der.albedo_color = Color(0.2, 1.0, 0.7)

func _crear_reticula_visual() -> void:
	_reticula = MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.03
	mesh.height = 0.06
	_reticula.mesh = mesh
	_reticula.position = Vector3(0, 0, -4.0)

	_mat_reticula = StandardMaterial3D.new()
	_mat_reticula.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_reticula.material_override = _mat_reticula
	head.add_child(_reticula)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_mouse_delta_acumulado += event.relative

	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _process(delta: float) -> void:
	if _mouse_delta_acumulado != Vector2.ZERO and head != null:
		head.rotation.y -= _mouse_delta_acumulado.x * sensibilidad_raton
		head.rotation.x -= _mouse_delta_acumulado.y * sensibilidad_raton
		head.rotation.x = clamp(head.rotation.x, -PI * 0.48, PI * 0.48)
		_mouse_delta_acumulado = Vector2.ZERO

	var gyro : Vector3 = Input.get_gyroscope()
	if gyro.length() > 0.1 and head != null:
		head.rotation.y += gyro.y * sensibilidad_giroscopio * delta
		head.rotation.x += gyro.x * sensibilidad_giroscopio * delta
		head.rotation.x = clamp(head.rotation.x, -PI * 0.48, PI * 0.48)

	_actualizar_reticula_visual()
	_procesar_entradas_ganchos()
	_dibujar_cuerdas()

func _actualizar_reticula_visual() -> void:
	if ray_izq.is_colliding() or ray_der.is_colliding():
		_mat_reticula.albedo_color = Color(0.0, 1.0, 1.0, 0.8)
	else:
		_mat_reticula.albedo_color = Color(1.0, 0.2, 0.2, 0.3)

func _physics_process(delta: float) -> void:
	# 1. Si caes por debajo de la base inicial hacia el vacío, vuelves a tu último Checkpoint
	if global_position.y < -5.0:
		enganchado_izq = false
		enganchado_der = false
		collider_izq = null
		collider_der = null
		velocity = Vector3.ZERO
		
		var gm := get_node_or_null("/root/GameManager")
		if gm != null:
			global_position = gm.checkpoint_activo
		else:
			global_position = Vector3(0.0, 1.0, 0.0)
		return

	_actualizar_anclas_moviles(delta)

	var enganchado : bool = enganchado_izq or enganchado_der
	var en_suelo : bool = is_on_floor()

	if enganchado:
		velocity = _desplazamiento_ancla
		if enganchado_izq: _aplicar_fisica_carrete(true)
		if enganchado_der: _aplicar_fisica_carrete(false)
	else:
		if not en_suelo:
			velocity.y -= gravedad * delta
			velocity *= pow(amortiguamiento_aire, delta * 60.0)
		else:
			velocity.x = move_toward(velocity.x, 0.0, friccion_suelo * delta)
			velocity.z = move_toward(velocity.z, 0.0, friccion_suelo * delta)

	move_and_slide()

func _aplicar_fisica_carrete(es_izquierdo: bool) -> void:
	var ancla : Vector3 = punto_ancla_izq if es_izquierdo else punto_ancla_der
	var hacia_ancla : Vector3 = ancla - global_position
	var distancia : float = hacia_ancla.length()

	if distancia <= distancia_parada:
		return

	var dir : Vector3 = hacia_ancla / max(distancia, 0.0001)
	var acc_recoger := "recoger_izq" if es_izquierdo else "recoger_der"
	var acc_soltar := "soltar_izq" if es_izquierdo else "soltar_der"

	if Input.is_action_pressed(acc_recoger):
		velocity += dir * velocidad_recogida_manual
	elif Input.is_action_pressed(acc_soltar):
		velocity -= dir * velocidad_recogida_manual

	if es_izquierdo:
		longitud_cuerda_izq = distancia
	else:
		longitud_cuerda_der = distancia

func _actualizar_anclas_moviles(delta: float) -> void:
	_desplazamiento_ancla = Vector3.ZERO
	var dt : float = max(delta, 0.0001)
	var ganchos_activos : int = 0

	if enganchado_izq:
		if collider_izq != null and is_instance_valid(collider_izq):
			var nueva_pos := collider_izq.to_global(ancla_local_izq)
			if factor_arrastre_bloque > 0.0:
				_desplazamiento_ancla += ((nueva_pos - punto_ancla_izq) / dt) * factor_arrastre_bloque
				ganchos_activos += 1
			punto_ancla_izq = nueva_pos
		else:
			enganchado_izq = false
			collider_izq = null

	if enganchado_der:
		if collider_der != null and is_instance_valid(collider_der):
			var nueva_pos := collider_der.to_global(ancla_local_der)
			if factor_arrastre_bloque > 0.0:
				_desplazamiento_ancla += ((nueva_pos - punto_ancla_der) / dt) * factor_arrastre_bloque
				ganchos_activos += 1
			punto_ancla_der = nueva_pos
		else:
			enganchado_der = false
			collider_der = null

	# Si tienes ambos ganchos clavados a la vez, promedia el arrastre para no duplicar velocidad
	if ganchos_activos > 1:
		_desplazamiento_ancla /= float(ganchos_activos)

func _procesar_entradas_ganchos() -> void:
	var actual_izq : bool = Input.is_action_pressed("gancho_izq") or Input.get_action_strength("gancho_izq") > 0.35
	var actual_der : bool = Input.is_action_pressed("gancho_der") or Input.get_action_strength("gancho_der") > 0.35

	var presiona_izq : bool = actual_izq and not _gatillo_previo_izq
	var presiona_der : bool = actual_der and not _gatillo_previo_der

	_gatillo_previo_izq = actual_izq
	_gatillo_previo_der = actual_der

	if presiona_izq:
		if enganchado_izq:
			enganchado_izq = false
			collider_izq = null
		elif ray_izq.is_colliding():
			var collider := ray_izq.get_collider() as Node3D
			if collider != null and collider.has_method("disparar_caida"):
				collider.disparar_caida()
				return
			if collider != null:
				enganchado_izq = true
				collider_izq = collider
				punto_ancla_izq = ray_izq.get_collision_point()
				ancla_local_izq = collider.to_local(punto_ancla_izq)
				longitud_cuerda_izq = global_position.distance_to(punto_ancla_izq)

	if presiona_der:
		if enganchado_der:
			enganchado_der = false
			collider_der = null
		elif ray_der.is_colliding():
			var collider := ray_der.get_collider() as Node3D
			if collider != null and collider.has_method("disparar_caida"):
				collider.disparar_caida()
				return
			if collider != null:
				enganchado_der = true
				collider_der = collider
				punto_ancla_der = ray_der.get_collision_point()
				ancla_local_der = collider.to_local(punto_ancla_der)
				longitud_cuerda_der = global_position.distance_to(punto_ancla_der)

func _dibujar_cuerdas() -> void:
	_rope_mesh.clear_surfaces()
	if enganchado_izq:
		_rope_mesh.surface_begin(Mesh.PRIMITIVE_LINES, _mat_cuerda_izq)
		_rope_mesh.surface_add_vertex(muzzle_izq.global_position)
		_rope_mesh.surface_add_vertex(punto_ancla_izq)
		_rope_mesh.surface_end()
	if enganchado_der:
		_rope_mesh.surface_begin(Mesh.PRIMITIVE_LINES, _mat_cuerda_der)
		_rope_mesh.surface_add_vertex(muzzle_der.global_position)
		_rope_mesh.surface_add_vertex(punto_ancla_der)
		_rope_mesh.surface_end()

func recargar_cuerda(_cantidad: float) -> void:
	pass
