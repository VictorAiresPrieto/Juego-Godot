extends CharacterBody2D

# --- Giro ---
@export var roll_speed := 5.0            # radianes por segundo
# Dirección hacia donde está el jugador (POV), en el plano del triángulo
@export var pov := Vector2.RIGHT

const STEP := deg_to_rad(120.0)
const ANCHO := 70.0                      # ancho del rectángulo
const ALTO_BASE := 173.2                 # alto original del sprite del rectángulo
const ALTO_MIN := 1.0                    # evita un rectángulo de altura 0

@onready var sprite_tri: Sprite2D = $Triangle
@onready var col_tri: CollisionPolygon2D = $HitboxTriangle
@onready var col_rect: CollisionShape2D = $HitboxTriangle90
@onready var grosor: Sprite2D = $Triangle90
@onready var arista: Line2D = $Arista

var pivot := Vector2.ZERO
var start := Transform2D()
var angle := 0.0
var rolling := false
var dir := 0
var modo_rect := false

# Triángulo virtual (solo se usa en modo rectángulo)
var vt := Transform2D()
var vt_start := Transform2D()
var start_pos := Vector2.ZERO
var lado := 200.0


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	col_rect.shape = RectangleShape2D.new()
	var pts := _local_pts()
	lado = pts[0].distance_to(pts[1])
	_set_modo(false)


func _physics_process(delta: float) -> void:
	var h := int(Input.is_action_pressed("ui_right")) \
		- int(Input.is_action_pressed("ui_left"))
	var v := int(Input.is_action_pressed("ui_down")) \
		- int(Input.is_action_pressed("ui_up"))

	if not rolling:
		if modo_rect:
			# Izquierda/derecha: volver al triángulo
			if h != 0:
				_salir_rect()
				return
			if v == 0:
				return
			_start_roll_v(v)
		else:
			# Arriba/abajo: pasar al rectángulo
			if v != 0:
				_entrar_rect()
				return
			if h == 0:
				return
			_start_roll(h)

	var input := v if modo_rect else h

	# Con input en la dirección del giro (o sin input) completa el paso.
	# Con input contrario, deshace el giro volviendo a 0.
	var target: float
	if input == 0 or input == dir:
		target = dir * STEP
	else:
		target = 0.0

	angle = move_toward(angle, target, roll_speed * delta)

	if modo_rect:
		_apply_v()
	else:
		_apply()

	if is_equal_approx(angle, target):
		if modo_rect:
			var avance := 0.0
			if target != 0.0:
				avance = dir * lado
			global_position = start_pos + Vector2(0, avance)
			if target != 0.0:
				vt = Transform2D(snappedf(vt.get_rotation(), STEP), vt.origin)
			_update_rect()
		elif target != 0.0:
			global_rotation = snappedf(global_rotation, STEP)
		rolling = false


func _process(_delta: float) -> void:
	if modo_rect:
		_update_rect()


# ---------------- Giro horizontal (triángulo) ----------------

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


# ---------------- Giro vertical (rectángulo) ----------------

func _start_roll_v(d: int) -> void:
	dir = d                      # +1 = abajo, -1 = arriba
	angle = 0.0
	vt_start = vt
	start_pos = global_position

	var g: Array[Vector2] = []
	for p in _local_pts():
		g.append(vt * p)
	g.sort_custom(func(a, b): return a.y > b.y)
	pivot = g[0] if (g[0].x - g[1].x) * dir > 0 else g[1]
	rolling = true


func _apply_v() -> void:
	# Gira el triángulo virtual y avanza el cuerpo en vertical según el progreso
	vt = Transform2D(angle, pivot) * Transform2D(0.0, -pivot) * vt_start
	global_position = start_pos + Vector2(0, lado * angle / STEP)
	_update_rect()


# ---------------- Utilidades ----------------

func _global_poly() -> Array[Vector2]:
	var g: Array[Vector2] = []
	for v in col_tri.polygon:
		g.append(col_tri.global_transform * v)
	return g


func _local_pts() -> Array[Vector2]:
	var l: Array[Vector2] = []
	for v in col_tri.polygon:
		l.append(col_tri.transform * v)
	return l


# ---------------- Cambio de forma ----------------

func _entrar_rect() -> void:
	# Enderezar el cuerpo manteniendo el centro de la base en el mismo sitio
	var g := _global_poly()
	var cx := 0.0
	var bottom := -INF
	for p in g:
		cx += p.x
		bottom = maxf(bottom, p.y)
	cx /= 3.0

	global_rotation = 0.0
	var g2 := _global_poly()
	var cx2 := 0.0
	var bottom2 := -INF
	for p in g2:
		cx2 += p.x
		bottom2 = maxf(bottom2, p.y)
	cx2 /= 3.0
	global_position += Vector2(cx - cx2, bottom - bottom2)

	vt = Transform2D()
	_set_modo(true)
	_update_rect()


func _salir_rect() -> void:
	vt = Transform2D()
	_set_modo(false)


func _set_modo(activo: bool) -> void:
	modo_rect = activo
	sprite_tri.visible = not activo
	grosor.visible = activo
	arista.visible = activo
	# Solo una colisión activa a la vez
	col_tri.set_deferred("disabled", activo)
	col_rect.set_deferred("disabled", not activo)


func _update_rect() -> void:
	# Posiciones de los 3 vértices del triángulo virtual (coordenadas locales)
	var pts := _local_pts()
	var cxl := 0.0
	var pos: Array[Vector2] = []
	for p in pts:
		pos.append(vt * p)
		cxl += p.x
	cxl /= 3.0

	# Vértice más cercano al jugador: el que más avanza hacia el POV
	var cercano := 0
	var mejor := -INF
	for i in pos.size():
		var d := pos[i].dot(pov.normalized())
		if d > mejor:
			mejor = d
			cercano = i

	# Los otros dos vértices delimitan el rectángulo
	var top := INF
	var bottom := -INF
	for i in pos.size():
		if i == cercano:
			continue
		top = minf(top, pos[i].y)
		bottom = maxf(bottom, pos[i].y)
	if bottom - top < ALTO_MIN:
		bottom = top + ALTO_MIN

	var y_linea := pos[cercano].y

	# Hitbox del rectángulo
	(col_rect.shape as RectangleShape2D).size = Vector2(ANCHO, bottom - top)
	col_rect.position = Vector2(cxl, (top + bottom) / 2.0)

	# Sprite del rectángulo y línea blanca (el cuerpo no rota en este modo)
	var izq := global_position + Vector2(cxl - ANCHO / 2.0, 0)
	grosor.global_position = izq + Vector2(0, top)
	grosor.scale = Vector2(1.0, (bottom - top) / ALTO_BASE)
	arista.global_position = izq + Vector2(0, y_linea)
