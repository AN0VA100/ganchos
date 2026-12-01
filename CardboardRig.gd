extends Node3D

@onready var head = $Head

# Sensibilidad para pruebas con ratón en PC
var mouse_sensitivity : float = 0.003
# Sensibilidad del giroscopio del celular Android
var gyro_sensitivity : float = 1.0 

func _ready():
	# Capturar el ratón para pruebas en PC
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _input(event):
	# Control de cámara con ratón (Solo para pruebas en Editor)
	if event is InputEventMouseMotion:
		head.rotation.y -= event.relative.x * mouse_sensitivity
		head.rotation.x -= event.relative.y * mouse_sensitivity
		head.rotation.x = clamp(head.rotation.x, -PI/2, PI/2)

	# Salir del modo captura con ESC
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _process(delta):
	# Leer el giroscopio nativo de Android para Cardboard
	var gyro = Input.get_gyroscope()
	
	if gyro.length() > 0.1:
		# En orientación Landscape, mapeamos los ejes del celular al entorno 3D
		head.rotation.y -= gyro.y * gyro_sensitivity * delta
		head.rotation.x -= gyro.x * gyro_sensitivity * delta
		
		# Limitar la rotación vertical del cuello (evita que la cámara de la vuelta completa)
		head.rotation.x = clamp(head.rotation.x, -PI/2, PI/2)
