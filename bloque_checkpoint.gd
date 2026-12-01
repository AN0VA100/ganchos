extends StaticBody3D

var activado : bool = false
var numero_nivel : int = 0
var mat_inactivo : StandardMaterial3D
var mat_activo : StandardMaterial3D

func _ready() -> void:
	mat_inactivo = StandardMaterial3D.new()
	mat_inactivo.albedo_color = Color(1.0, 0.55, 0.05)
	mat_inactivo.emission_enabled = true
	mat_inactivo.emission = Color(1.0, 0.55, 0.05)
	mat_inactivo.emission_energy_multiplier = 1.8

	mat_activo = StandardMaterial3D.new()
	mat_activo.albedo_color = Color(0.1, 1.0, 0.35)
	mat_activo.emission_enabled = true
	mat_activo.emission = Color(0.1, 1.0, 0.35)
	mat_activo.emission_energy_multiplier = 2.2

	var mesh_inst := get_node_or_null("MeshInstance3D") as MeshInstance3D
	if mesh_inst != null:
		mesh_inst.material_override = mat_inactivo

	var area := get_node_or_null("AreaSensora") as Area3D
	if area != null:
		area.monitoring = true
		area.collision_mask = 1
		area.body_entered.connect(_on_body_entered)

func activar_checkpoint() -> void:
	if not activado:
		activado = true
		var mesh_inst := get_node_or_null("MeshInstance3D") as MeshInstance3D
		if mesh_inst != null:
			mesh_inst.material_override = mat_activo

	var gm := get_node_or_null("/root/GameManager")
	if gm != null:
		gm.actualizar_nivel_actual(numero_nivel, global_position + Vector3(0.0, 1.4, 0.0))

func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		activar_checkpoint()
