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
var mode := 0

func _physics_process(delta: float) -> void:
	#If move_right is True -> int(True) == 1 else == 0, 
	#if move_left is True -> - int(True) == -1 else == 0.
	#So if both True or False input == 0, else == 1 or -1
	var input := Vector2i(int(Input.is_action_pressed("move_right")) \
		- int(Input.is_action_pressed("move_left")),
		int(Input.is_action_pressed("move_up")) \
		- int(Input.is_action_pressed("move_down")))

	#Allows to finish a step if started and not pressing any key
	if not rolling:
		if input.x != 0 and input.y == 0:
			mode = 1
			_start_roll_sideways(input.x)
		elif input.x == 0 and input.y != 0:
			_start_roll_up_down(input.y)
			mode = 2
		else:
			mode = 0
			return
			
	if mode == 1:
		side_ways(input.x, delta)
	elif mode == 2:
		up_down(input.y, delta)

func up_down(y, delta) -> void:
	_start_roll_up_down(y)

func side_ways(x, delta) -> void:
	var target := _get_target(x)
	angle = move_toward(angle, target, roll_speed * delta)
	_apply()
	if is_equal_approx(angle, target):
		if target != 0.0:
			global_rotation = snappedf(global_rotation, STEP)
		rolling = false

func _get_target(input: int) -> float:
	
	if (input != 0 and input == dir) or (input == 0 and absf(angle) > TIPPING_ANGLE):
		return dir * STEP
	else:
		return 0.0 

func _start_roll_sideways(d: int) -> void:
	
	dir = d
	angle = 0.0
	start = global_transform

	# transforms local pos to global pos
	var g := _global_poly()
	
	#self explanatory
	g.sort_custom(sort_descending)
	#alt:
#	g.sort_custom(func(a, b): return a.y > b.y)
	
	#choses which of the lowest points will be the pivot
	if (g[0].x - g[1].x) * dir > 0:
		pivot = g[0]
	else:
		pivot = g[1]
	#alt:
#	pivot = g[0] if (g[0].x - g[1].x) * dir > 0 else g[1]

	#starts rolling
	rolling = true

func _start_roll_up_down(d: int) -> void:
	
	dir = d
	var g := _global_poly()
	
	rolling = true

func sort_descending(a, b):
	if a[1] > b[1]:		
		return true	
	return false

func _apply() -> void:
	#takes a coord and applies a rotation
	global_transform = Transform2D(angle, pivot) \
		* Transform2D(0.0, -pivot) * start

#A list with the three coord of the polygon is obtained
func _global_poly() -> Array[Vector2]:
	var g: Array[Vector2] = []
	for v in col_tri.polygon:
		g.append(col_tri.global_transform * v)
	return g
