extends CharacterBody2D
## 玩家：走位 / 跳跃 / 三段连击 / 冲刺闪避。
## 节点原点在脚底，精灵向上生长。

const Art := preload("res://scripts/pixel_art.gd")

const SPEED := 84.0
const ACCEL := 900.0
const FRICTION := 1300.0
const GRAVITY := 780.0
const MAX_FALL := 420.0
const JUMP_V := -238.0
const DASH_SPEED := 300.0
const DASH_TIME := 0.12
const DASH_CD := 0.55
const MAX_HP := 5

# 格挡 / 弹反
const GUARD_SLOW := 0.35      # 举盾时的移动速度倍率
const PARRY_WINDOW := 0.18    # 按下格挡后的弹反判定窗口
const GUARD_MAX := 3          # 护盾格数：格挡会消耗，弹反不消耗
const GUARD_REFILL := 1.1     # 不格挡时每格恢复用时
const GUARD_BREAK := 0.5      # 护盾耗尽后的破防硬直

# 三段连击：时长、判定窗口（相对起手时间）、攻击距离、伤害、击退
const ATK := [
	{"dur": 0.26, "from": 0.07, "to": 0.15, "reach": 17.0, "dmg": 1, "kb": 85.0},
	{"dur": 0.26, "from": 0.07, "to": 0.15, "reach": 19.0, "dmg": 1, "kb": 95.0},
	{"dur": 0.40, "from": 0.12, "to": 0.22, "reach": 24.0, "dmg": 2, "kb": 190.0},
]

var world
var hp := MAX_HP
var dead := false
var facing := 1
var spr: Sprite2D

var anim := 0.0
var frame := 0
var atk_stage := 0
var atk_t := 0.0
var hit_ids := {}
var buffered := false
var dash_t := 0.0
var dash_cd_t := 0.0
var invuln := 0.0
var hurt_t := 0.0

var guard_held := false
var guard_charges := GUARD_MAX
var guard_charging := 0.0   # > 0 表示还处在弹反窗口内
var guard_stun := 0.0       # 破防硬直剩余时间
var guard_refill_t := 0.0

# 统计（给自动化测试与后续结算界面用）
var parry_count := 0
var block_count := 0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1

	var rect := RectangleShape2D.new()
	rect.size = Vector2(10, 20)
	var cs := CollisionShape2D.new()
	cs.shape = rect
	cs.position = Vector2(0, -10)
	add_child(cs)

	spr = Sprite2D.new()
	spr.centered = true
	spr.position = Vector2(0, -13)
	spr.texture = Art.player("idle", 0)
	add_child(spr)


func _physics_process(delta: float) -> void:
	if dead:
		velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL)
		move_and_slide()
		return

	invuln = maxf(0.0, invuln - delta)
	dash_cd_t = maxf(0.0, dash_cd_t - delta)
	hurt_t = maxf(0.0, hurt_t - delta)
	guard_charging = maxf(0.0, guard_charging - delta)
	guard_stun = maxf(0.0, guard_stun - delta)
	velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL)

	# 格挡：按住生效；破防、受击、冲刺、出剑中都不生效
	var want_guard: bool = Input.is_action_pressed("guard") \
		and guard_stun <= 0.0 and guard_charges > 0 and hurt_t <= 0.0 \
		and dash_t <= 0.0 and atk_stage == 0
	if Input.is_action_just_pressed("guard") and guard_stun <= 0.0 and guard_charges > 0 and hurt_t <= 0.0 and atk_stage == 0:
		guard_charging = PARRY_WINDOW
	guard_held = want_guard

	# 护盾格恢复
	if guard_held or guard_stun > 0.0:
		guard_refill_t = 0.0
	elif guard_charges < GUARD_MAX:
		guard_refill_t += delta
		if guard_refill_t >= GUARD_REFILL:
			guard_refill_t = 0.0
			guard_charges += 1

	if dash_t > 0.0:
		dash_t -= delta
		guard_held = false
		velocity.x = facing * DASH_SPEED
		invuln = maxf(invuln, 0.05)
	else:
		var dir := 0.0
		if Input.is_action_pressed("right"):
			dir += 1.0
		if Input.is_action_pressed("left"):
			dir -= 1.0
		if hurt_t > 0.0 or guard_stun > 0.0:
			dir = 0.0
		elif atk_stage > 0:
			dir *= 0.22
		elif dir != 0.0:
			facing = int(signf(dir))
		else:
			# 站定不出手时自动面向最近的敌人：格挡/弹反要对着来击方向才有效，
			# 没有这条，玩家站着不动就永远挡不到背后来的一击。
			var target = _nearest_enemy()
			if target != null:
				facing = 1 if target.position.x > position.x else -1

		var spd := SPEED * (GUARD_SLOW if guard_held else 1.0)
		if dir != 0.0:
			velocity.x = move_toward(velocity.x, dir * spd, ACCEL * delta)
		else:
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)

		if Input.is_action_just_pressed("jump") and is_on_floor() and hurt_t <= 0.0 and not guard_held:
			velocity.y = JUMP_V

		if Input.is_action_just_pressed("dash") and dash_cd_t <= 0.0 and hurt_t <= 0.0:
			dash_t = DASH_TIME
			dash_cd_t = DASH_CD
			guard_held = false

	# 连击输入（攻击中按下的攻击会缓存；举盾时不能出剑）
	if Input.is_action_just_pressed("attack") and hurt_t <= 0.0 and not guard_held:
		if atk_stage == 0:
			_start_attack(1)
		else:
			buffered = true

	if atk_stage > 0:
		atk_t += delta
		var cfg: Dictionary = ATK[atk_stage - 1]
		if atk_t >= float(cfg["from"]) and atk_t <= float(cfg["to"]):
			_resolve_hit(cfg)
		if atk_t >= float(cfg["dur"]):
			var next_stage := atk_stage + 1
			atk_stage = 0
			if buffered and next_stage <= 3:
				_start_attack(next_stage)
			buffered = false

	move_and_slide()
	_animate(delta)


func _start_attack(stage: int) -> void:
	atk_stage = stage
	atk_t = 0.0
	hit_ids.clear()


func _resolve_hit(cfg: Dictionary) -> void:
	if world == null:
		return
	var reach: float = cfg["reach"]
	var x: float = (position.x + 2.0) if facing > 0 else (position.x - reach - 2.0)
	var r := Rect2(x, position.y - 21.0, reach, 20.0)
	for e in world.enemies:
		if not is_instance_valid(e) or e.dead:
			continue
		var id: int = e.get_instance_id()
		if hit_ids.has(id):
			continue
		if r.intersects(e.hit_rect()):
			hit_ids[id] = true
			e.take_hit(int(cfg["dmg"]), facing, float(cfg["kb"]))
			world.burst(e.position + Vector2(0, -14), Color(1.0, 0.86, 0.48), 8)


func hit_rect() -> Rect2:
	return Rect2(position.x - 5.0, position.y - 21.0, 10.0, 21.0)


## 最近的活着的敌人（72 px 内），用于站定时的自动朝向。
func _nearest_enemy():
	if world == null:
		return null
	var best = null
	var best_d := 72.0
	for e in world.enemies:
		if not is_instance_valid(e) or e.dead:
			continue
		var d: float = absf(e.position.x - position.x)
		if d < best_d:
			best_d = d
			best = e
	return best


## 返回结算结果：0=没打中 1=受伤 2=被格挡 3=被弹反
func take_hit(dmg: int, dir: int, attacker = null) -> int:
	if dead or invuln > 0.0 or dash_t > 0.0:
		return 0

	# 只有面朝来击方向才挡得住：dir 是这一击的飞行方向，玩家要 facing == -dir
	if guard_held and facing == -dir:
		if guard_charging > 0.0:
			# 弹反：抵消伤害、不消耗护盾格、把敌人打进硬直，并给一小段慢动作奖励
			guard_charging = 0.0
			invuln = 0.4
			parry_count += 1
			Fx.shake(4.0)
			Fx.hitstop(0.1)
			Fx.slowmo(0.35, 0.32)
			if world != null:
				world.burst(position + Vector2(0, -15), Color(0.55, 0.95, 1.0), 18)
				world.banner("PARRY!")
				world.score += 8
				world.add_combo()
			if attacker != null and is_instance_valid(attacker) and attacker.has_method("stagger"):
				attacker.stagger(0.85, facing)
			return 3

		# 普通格挡：不掉血，扣一格护盾；护盾见底则破防
		guard_charges -= 1
		block_count += 1
		invuln = 0.22
		velocity.x = dir * 95.0
		Fx.shake(2.0)
		Fx.hitstop(0.05)
		if world != null:
			world.burst(position + Vector2(0, -15), Color(0.55, 0.85, 1.0), 9)
			if guard_charges <= 0:
				guard_stun = GUARD_BREAK
				guard_held = false
				world.burst(position + Vector2(0, -13), Color(1.0, 0.7, 0.4), 10)
				world.banner("GUARD BREAK")
		return 2

	hp -= dmg
	invuln = 0.75
	hurt_t = 0.2
	atk_stage = 0
	buffered = false
	velocity.x = dir * 130.0
	velocity.y = -110.0
	Fx.shake(3.0)
	Fx.hitstop(0.07)
	if world != null:
		world.burst(position + Vector2(0, -14), Color(1.0, 0.42, 0.42), 10)
	if hp <= 0:
		hp = 0
		dead = true
		velocity.x = 0.0
		if world != null:
			world.burst(position + Vector2(0, -14), Color(1.0, 0.5, 0.5), 20)
			world.on_player_dead()
	return 1


func _animate(delta: float) -> void:
	anim += delta
	if atk_stage > 0:
		spr.texture = Art.player("atk", atk_stage - 1)
	elif hurt_t > 0.0:
		spr.texture = Art.player("hurt", 0)
	elif guard_stun > 0.0:
		spr.texture = Art.player("hurt", 0)
	elif guard_held:
		spr.texture = Art.player("guard", 0)
	elif dash_t > 0.0:
		spr.texture = Art.player("dash", 0)
	elif not is_on_floor():
		spr.texture = Art.player("jump", 0)
	elif absf(velocity.x) > 6.0:
		if anim > 0.09:
			anim = 0.0
			frame = (frame + 1) % 4
		spr.texture = Art.player("run", frame)
	else:
		if anim > 0.35:
			anim = 0.0
			frame = (frame + 1) % 2
		spr.texture = Art.player("idle", frame)

	spr.flip_h = facing < 0
	if invuln > 0.0 and int(invuln * 22.0) % 2 == 0:
		spr.modulate = Color(1, 1, 1, 0.35)
	else:
		spr.modulate = Color(1, 1, 1, 1)
