extends Node2D
## 关卡与节奏控制：世界搭建、相机跟随、波次刷怪、命中特效、暂停与重开。

const Art := preload("res://scripts/pixel_art.gd")
const PlayerScript := preload("res://scripts/player.gd")
const EnemyScript := preload("res://scripts/enemy.gd")
const HudScript := preload("res://scripts/hud.gd")

const WORLD_W := 720.0
const FLOOR_Y := 150.0
const VIEW_W := 320.0
const VIEW_H := 180.0

var player
var cam: Camera2D
var hud
var enemies: Array = []
var sparks: Array = []
var platforms: Array = []

var wave := 0
var score := 0
var combo := 0
var comboT := 0.0
var over := false
var paused := false
var shake := 0.0

var spawn_queue: Array = []
var spawn_timer := 0.0
var wave_gap := -1.0


func _ready() -> void:
	Engine.time_scale = 1.0
	_setup_input()
	_build_world()
	_spawn_player()
	_setup_camera()
	_setup_hud()
	_start_wave()


# ---------------------------------------------------------------- 初始化

func _setup_input() -> void:
	_add_action("left", [KEY_A, KEY_LEFT])
	_add_action("right", [KEY_D, KEY_RIGHT])
	_add_action("up", [KEY_W, KEY_UP])
	_add_action("down", [KEY_S, KEY_DOWN])
	_add_action("jump", [KEY_SPACE, KEY_K])
	_add_action("dash", [KEY_SHIFT, KEY_L])
	_add_action("pause", [KEY_ESCAPE])
	_add_action("restart", [KEY_R])

	# 攻击同时支持 J 和鼠标左键（动作已在上面注册，这里只补键鼠事件）
	if not InputMap.has_action("attack"):
		_add_action("attack", [KEY_J])
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		InputMap.action_add_event("attack", mb)

	# 格挡：H 或鼠标右键
	if not InputMap.has_action("guard"):
		_add_action("guard", [KEY_H])
		var rb := InputEventMouseButton.new()
		rb.button_index = MOUSE_BUTTON_RIGHT
		InputMap.action_add_event("guard", rb)


func _add_action(action: String, keys: Array) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)


func _build_world() -> void:
	# 地面
	var floor_body := StaticBody2D.new()
	var fcs := CollisionShape2D.new()
	var frect := RectangleShape2D.new()
	frect.size = Vector2(WORLD_W + 400.0, 40.0)
	fcs.shape = frect
	fcs.position = Vector2(WORLD_W * 0.5, FLOOR_Y + 20.0)
	floor_body.add_child(fcs)
	add_child(floor_body)

	# 左右边界墙
	for i in 2:
		var wall := StaticBody2D.new()
		var wcs := CollisionShape2D.new()
		var wrect := RectangleShape2D.new()
		wrect.size = Vector2(20, 240)
		wcs.shape = wrect
		wall.add_child(wcs)
		wall.position = Vector2(-10.0, 90.0) if i == 0 else Vector2(WORLD_W + 10.0, 90.0)
		add_child(wall)

	# 单向平台
	_add_platform(210.0, 118.0, 96.0)
	_add_platform(470.0, 104.0, 84.0)


func _add_platform(x: float, y: float, w: float) -> void:
	var body := StaticBody2D.new()
	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(w, 6)
	cs.shape = rect
	cs.one_way_collision = true
	body.add_child(cs)
	body.position = Vector2(x, y)
	add_child(body)
	platforms.append(Rect2(x - w * 0.5, y - 3.0, w, 6.0))


func _spawn_player() -> void:
	player = PlayerScript.new()
	player.world = self
	player.position = Vector2(80.0, FLOOR_Y)
	add_child(player)


func _setup_camera() -> void:
	cam = Camera2D.new()
	cam.limit_left = 0
	cam.limit_right = int(WORLD_W)
	cam.limit_top = 0
	cam.limit_bottom = int(VIEW_H)
	cam.position = Vector2(VIEW_W * 0.5, VIEW_H * 0.5)
	add_child(cam)
	cam.make_current()


func _setup_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = HudScript.new()
	hud.size = Vector2(VIEW_W, VIEW_H)
	layer.add_child(hud)


# ---------------------------------------------------------------- 每帧

func _process(delta: float) -> void:
	if not paused:
		if not over:
			_update_waves(delta)
			_update_combo(delta)
		_update_sparks(delta)
		_update_camera(delta)
	_sync_hud()
	queue_redraw()


func _update_camera(delta: float) -> void:
	if cam == null or player == null:
		return
	var target_x := clampf(player.position.x, VIEW_W * 0.5, WORLD_W - VIEW_W * 0.5)
	var offset := Vector2.ZERO
	if shake > 0.0:
		offset = Vector2(randf_range(-shake, shake), randf_range(-shake, shake)).round()
		shake = maxf(0.0, shake - delta * 34.0)
	cam.position = Vector2(target_x, VIEW_H * 0.5).round() + offset


func _update_combo(delta: float) -> void:
	if comboT > 0.0:
		comboT -= delta
		if comboT <= 0.0:
			combo = 0


func _update_waves(delta: float) -> void:
	if not spawn_queue.is_empty():
		spawn_timer -= delta
		if spawn_timer <= 0.0:
			spawn_timer = 0.55
			_spawn_enemy(String(spawn_queue.pop_front()))
	elif _alive_enemies() == 0:
		if wave_gap < 0.0:
			wave_gap = 1.3
		else:
			wave_gap -= delta
			if wave_gap <= 0.0:
				wave_gap = -1.0
				_start_wave()


func _alive_enemies() -> int:
	var n := 0
	for e in enemies:
		if is_instance_valid(e) and not e.dead:
			n += 1
	return n


func _start_wave() -> void:
	wave += 1
	spawn_queue.clear()
	var count := 2 + wave
	for i in count:
		var kind := "grunt"
		if wave >= 3 and i % 3 == 2:
			kind = "brute"
		spawn_queue.append(kind)
	spawn_timer = 0.5
	if hud != null:
		hud.banner("WAVE %d" % wave)


func _spawn_enemy(kind: String) -> void:
	var e = EnemyScript.new()
	e.world = self
	e.kind = kind
	var side := 1.0 if randf() < 0.65 else -1.0
	var sx: float = player.position.x + side * (VIEW_W * 0.5 + 20.0)
	if sx < 24.0 or sx > WORLD_W - 24.0:
		sx = player.position.x - side * (VIEW_W * 0.5 + 20.0)
	e.position = Vector2(clampf(sx, 24.0, WORLD_W - 24.0), FLOOR_Y - 4.0)
	add_child(e)
	enemies.append(e)


func _update_sparks(delta: float) -> void:
	var alive: Array = []
	for s in sparks:
		var t: float = s["t"] + delta
		if t >= float(s["life"]):
			continue
		var pos: Vector2 = s["pos"] + s["vel"] * delta
		var vel: Vector2 = s["vel"] + Vector2(0, 420.0 * delta)
		s["t"] = t
		s["pos"] = pos
		s["vel"] = vel
		alive.append(s)
	sparks = alive


func _sync_hud() -> void:
	if hud == null or player == null:
		return
	hud.hp = player.hp
	hud.guard = player.guard_charges
	hud.wave = wave
	hud.score = score
	hud.combo = combo
	hud.over = over
	hud.paused = paused


# ---------------------------------------------------------------- 对外接口

func banner(text: String) -> void:
	if hud != null:
		hud.banner(text)


func burst(pos: Vector2, color: Color, n: int = 8) -> void:	for i in n:
		sparks.append({
			"pos": pos.round(),
			"vel": Vector2(randf_range(-80.0, 80.0), randf_range(-110.0, 15.0)),
			"life": randf_range(0.16, 0.38),
			"t": 0.0,
			"color": color,
		})


func add_combo() -> void:
	combo += 1
	comboT = 2.2


func on_enemy_died(e) -> void:
	enemies.erase(e)
	score += 26 if e.kind == "brute" else 12
	add_combo()
	shake = maxf(shake, 3.0)


func on_player_dead() -> void:
	over = true
	shake = 6.0
	if hud != null:
		hud.over = true


# ---------------------------------------------------------------- 输入

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and not over:
		_set_paused(not paused)
	elif event.is_action_pressed("restart") and over:
		Engine.time_scale = 1.0
		get_tree().reload_current_scene()


func _set_paused(v: bool) -> void:
	paused = v
	if player != null:
		player.set_physics_process(not v)
	for e in enemies:
		if is_instance_valid(e):
			e.set_physics_process(not v)
	if hud != null:
		hud.paused = v


# ---------------------------------------------------------------- 背景绘制

func _draw() -> void:
	# 天空分层
	for i in 4:
		var c := Color(0.06, 0.06, 0.11).lerp(Color(0.13, 0.05, 0.16), float(i) / 3.0)
		draw_rect(Rect2(0, float(i) * 38.0, WORLD_W, 38.0), c)

	# 远景楼群 + 零星窗光
	var cols := int(WORLD_W / 32.0)
	for i in cols:
		var x := float(i) * 32.0
		var hh := 26.0 + float((i * 37) % 5) * 9.0
		draw_rect(Rect2(x + 2.0, FLOOR_Y - hh, 27.0, hh), Color(0.10, 0.10, 0.17))
		for wy in range(int(hh / 11.0)):
			for wx in 3:
				if (i * 7 + wy * 3 + wx) % 4 == 0:
					draw_rect(
						Rect2(x + 6.0 + float(wx) * 8.0, FLOOR_Y - hh + 6.0 + float(wy) * 11.0, 3.0, 4.0),
						Color(1.0, 0.80, 0.42, 0.55)
					)

	# 地面
	draw_rect(Rect2(0, FLOOR_Y, WORLD_W, VIEW_H - FLOOR_Y), Color(0.12, 0.13, 0.19))
	draw_rect(Rect2(0, FLOOR_Y, WORLD_W, 2.0), Color(0.34, 0.86, 0.95))
	for i in int(WORLD_W / 16.0):
		draw_rect(Rect2(float(i) * 16.0, FLOOR_Y + 10.0, 8.0, 1.0), Color(0.18, 0.20, 0.27))

	# 单向平台
	for p in platforms:
		var r: Rect2 = p
		draw_rect(r, Color(0.17, 0.19, 0.27))
		draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 2.0), Color(0.34, 0.86, 0.95))

	# 命中火花
	for s in sparks:
		var col: Color = s["color"]
		var a: float = 1.0 - float(s["t"]) / float(s["life"])
		draw_rect(Rect2(s["pos"], Vector2(2, 2)), Color(col.r, col.g, col.b, a))
