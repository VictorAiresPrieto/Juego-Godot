extends CharacterBody2D

@export var roll_speed := 5.0            # radianes por segundo

const STEP := deg_to_rad(120.0)
const TIPPING_ANGLE := STEP / 2.0        # 60°: el centro de masa queda sobre el pivote

@onready var shape_tri: Sprite2D = $Triangle
@onready var col_tri: CollisionPolygon2D = $HitboxTriangle

var pivot := Vector2.ZERO
var start := Transform2D()
var angle := 0.0
var rolling := false
var dir := 0


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING


func _physics_process(delta: float) -> void:
	#If move_right is True -> int(True) == 1 else == 0, 
	#if move_left is True -> - int(True) == -1 else == 0.
	#So if both True or False input == 0, else == 1 or -1
	var input := int(Input.is_action_pressed("move_right")) \
		- int(Input.is_action_pressed("move_left"))
	
	#Allows to finish a step if started and not pressing any key
	if not rolling:
		if input == 0:
			return
		_start_roll(input)

	var target := _get_target(input)
	
	angle = move_toward(angle, target, roll_speed * delta)
	_apply()

	if is_equal_approx(angle, target):
		if target != 0.0:
			global_rotation = snappedf(global_rotation, STEP)
		rolling = false


#Decide hacia donde cae el triangulo
func _get_target(input: int) -> float:
	
	if (input != 0 and input == dir) or (input == 0 and absf(angle) > TIPPING_ANGLE):
		return dir * STEP
	else:
		return 0.0 

func _start_roll(d: int) -> void:
	
	dir = d
	angle = 0.0
	start = global_transform

	# Los dos vértices más bajos forman el lado que toca el suelo
	var g := _global_poly()
	g.sort_custom(func(a, b): return a.y > b.y)
	pivot = g[0] if (g[0].x - g[1].x) * dir > 0 else g[1]
	rolling = true

func _apply() -> void:
	
	global_transform = Transform2D(angle, pivot) \
		* Transform2D(0.0, -pivot) * start

func _global_poly() -> Array[Vector2]:
	var g: Array[Vector2] = []
	for v in col_tri.polygon:
		g.append(col_tri.global_transform * v)
	return g
