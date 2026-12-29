extends CharacterBody2D
## 敌人：两种（grunt 快而脆 / brute 慢而硬）。
## 行为是"逼近 -> 抬手预警 -> 挥击判定 -> 冷却"的四拍循环，抬手阶段有变色提示，方便玩家读招。

const Art := preload("res://scripts/pixel_art.gd")

const GRAVITY := 780.0
const MAX_FALL := 500.0

var world
var kind := "grunt"
var hp := 3
var max_hp := 3
var speed := 38.0
var dmg := 1
var dead := false
var facing := -1
var state := "walk"
var st := 0.0
var cd := 0.0
var anim := 0.0
var frame := 0
var hurt := 0.0
var flash := 0.0
var atk_hit := false
var spr: Sprite2D


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1

	if kind == "brute":
		hp = 7
		max_hp = 7
		speed = 26.0
		dmg = 2
	else:
		hp = 3
		max_hp = 3
		speed = 38.0
		dmg = 1

	var rect := RectangleShape2D.new()
	rect.size = Vector2(12, 20)
	var cs := CollisionShape2D.new()
	cs.shape = rect
	cs.position = Vector2(0, -10)
	add_child(cs)

	spr = Sprite2D.new()
	spr.centered = true
	spr.position = Vector2(0, -13)
	spr.texture = Art.enemy("idle", 0, kind)
	add_child(spr)

	# 出场闪白
	modulate = Color(2.0, 2.0, 2.0, 0.25)
	create_tween().tween_property(self, "modulate", Color(1, 1, 1, 1), 0.22)


func _physics_process(delta: float) -> void:
	if dead:
		return

	velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL)
	flash = maxf(0.0, flash - delta)

	if hurt > 0.0:
		hurt -= delta
		velocity.x = move_toward(velocity.x, 0.0, 700.0 * delta)
		move_and_slide()
		_animate(delta)
		return

	if cd > 0.0:
		cd -= delta

	if world == null or not is_instance_valid(world.player) or world.over:
		velocity.x = move_toward(velocity.x, 0.0, 600.0 * delta)
		move_and_slide()
		_animate(delta)
		return

	var px: float = world.player.position.x
	var dx := px - position.x
	facing = 1 if dx > 0.0 else -1

	match state:
		"wind":
			st -= delta
			velocity.x = 0.0
			if st <= 0.0:
				state = "atk"
				st = 0.16
				atk_hit = false
		"atk":
			st -= delta
			velocity.x = 0.0
			if not atk_hit:
				var ar := attack_rect()
				if ar.intersects(world.player.hit_rect()) and not world.player.dead:
					atk_hit = true
					var res: int = world.player.take_hit(dmg, facing, self)
					if res == 2:
						# 被格挡：这一下打空，自己也僵一瞬
						cd = 1.0
			if st <= 0.0:
				state = "walk"
				cd = 0.9
		_:
			if absf(dx) > 13.0:
				velocity.x = signf(dx) * speed
			else:
				velocity.x = 0.0
			if absf(dx) <= 21.0 and cd <= 0.0:
				state = "wind"
				st = 0.34

	move_and_slide()
	_animate(delta)


func attack_rect() -> Rect2:
	var reach := 18.0
	var x: float = (position.x + 2.0) if facing > 0 else (position.x - reach - 2.0)
	return Rect2(x, position.y - 20.0, reach, 18.0)


func hit_rect() -> Rect2:
	return Rect2(position.x - 6.0, position.y - 21.0, 12.0, 21.0)


func take_hit(amount: int, dir: int, kb: float) -> void:
	if dead:
		return
	hp -= amount
	hurt = 0.16
	flash = 0.12
	state = "walk"
	velocity.x = dir * kb
	velocity.y = -70.0
	Fx.shake(2.5)
	Fx.hitstop(0.045)
	if hp <= 0:
		_die()


## 被弹反后的长硬直：这段时间既不动也不出招，是玩家的输出窗口。
func stagger(duration: float, dir: int) -> void:
	if dead:
		return
	hurt = maxf(hurt, duration)
	flash = 0.3
	state = "walk"
	cd = 1.0
	atk_hit = true
	velocity.x = dir * 160.0
	velocity.y = -95.0
	Fx.shake(3.0)


func _die() -> void:
	dead = true
	velocity = Vector2.ZERO
	if world != null:
		world.burst(position + Vector2(0, -12), Color(1.0, 0.48, 0.42), 14)
		world.on_enemy_died(self)
	queue_free()


func _animate(delta: float) -> void:
	anim += delta
	match state:
		"wind":
			spr.texture = Art.enemy("wind", 0, kind)
			spr.modulate = Color(1.5, 0.75, 0.75)
		"atk":
			spr.texture = Art.enemy("atk", 0, kind)
			spr.modulate = Color(1, 1, 1)
		_:
			if anim > 0.16:
				anim = 0.0
				frame = (frame + 1) % 2
			spr.texture = Art.enemy("walk", frame, kind)
			spr.modulate = Color(1, 1, 1)
	if flash > 0.0:
		spr.modulate = Color(2.2, 2.2, 2.2)
	spr.flip_h = facing < 0
