extends CharacterBody2D

# --- Giro ---
@export var roll_speed := 5.0                 # radianes por segundo
# --- Rectángulo (vista de frente) ---
@export var offset_rect := Vector2(150, 0)    # dónde se ve respecto al triángulo

const STEP := deg_to_rad(120.0)
const ALTO_BASE := 173.2                      # alto original del sprite del rectángulo

@onready var col: CollisionPolygon2D = $CollisionPolygon2D
@onready var grosor: Sprite2D = $Grosor
@onready var arista: Line2D = $Arista

var pivot := Vector2.ZERO
var start := Transform2D()
var angle := 0.0
var rolling := false
var dir := 0


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING


func _physics_process(delta: float) -> void:
	var input := int(Input.is_action_pressed("ui_right")) \
		- int(Input.is_action_pressed("ui_left"))

	if not rolling:
		if input == 0:
			return
		_start_roll(input)

	# Con input en la dirección del giro (o sin input) avanza hasta completar el paso.
	# Con input contrario, deshace el giro volviendo a 0.
	var target: float
	if input == 0 or input == dir:
		target = dir * STEP
	else:
		target = 0.0

	angle = move_toward(angle, target, roll_speed * delta)
	_apply()

	if is_equal_approx(angle, target):
		if target != 0.0:
			global_rotation = snappedf(global_rotation, STEP)
		rolling = false


func _start_roll(d: int) -> void:
	dir = d
	angle = 0.0
	start = global_transform

	# Los dos vértices más bajos forman el lado que toca el suelo
	var g: Array[Vector2] = []
	for v in col.polygon:
		g.append(col.global_transform * v)
	g.sort_custom(func(a, b): return a.y > b.y)
	pivot = g[0] if (g[0].x - g[1].x) * dir > 0 else g[1]
	rolling = true


func _apply() -> void:
	global_transform = Transform2D(angle, pivot) \
		* Transform2D(0.0, -pivot) * start


func _process(_delta: float) -> void:
	_update_rect()


func _update_rect() -> void:
	# Alturas globales de los 3 vértices del triángulo
	var ys: Array[float] = []
	var cx := 0.0
	for v in col.polygon:
		var p := col.global_transform * v
		ys.append(p.y)
		cx += p.x
	ys.sort()
	cx /= 3.0

	var top := ys[0]
	var bottom := ys[2]
	var medio := ys[1]
	var x := cx + offset_rect.x

	grosor.global_position = Vector2(x, top + offset_rect.y)
	grosor.scale = Vector2(1.0, (bottom - top) / ALTO_BASE)

	arista.global_position = Vector2(x, medio + offset_rect.y)
