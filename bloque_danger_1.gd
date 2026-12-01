extends StaticBody3D

@export var gravedad : float = 25.0
var cayendo : bool = false
var velocidad_caida : float = 0.0

@onready var area_sensora : Area3D = $AreaSensora

func _ready() -> void:
	if area_sensora != null:
		area_sensora.body_entered.connect(_on_body_entered)

func _process(delta: float) -> void:
	if cayendo:
		velocidad_caida += gravedad * delta
		position.y -= velocidad_caida * delta

func disparar_caida() -> void:
	if not cayendo:
		cayendo = true
		set_collision_layer_value(3, false)
		set_collision_layer_value(4, false)
		var gm := get_node_or_null("/root/GameManager")
		if gm != null and gm.has_method("perder_ultima_pieza"):
			gm.perder_ultima_pieza()

func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		disparar_caida()
