extends Node
## 自动化冒烟测试：分三段循环跑「猛攻 / 举盾 / 走位」，验证攻击、格挡、弹反、受伤与波次推进。
## 运行：godot --headless --path . res://tools/autotest.tscn

var main
var t := 0.0
var guard_t := 0.0
var frames := 0
var phase := -1


func _ready() -> void:
	main = load("res://main.tscn").instantiate()
	add_child(main)
	print("AUTOTEST start")


func _physics_process(delta: float) -> void:
	frames += 1
	var p := int(frames / 240) % 3
	if p != phase:
		phase = p
		Input.action_release("attack")
		Input.action_release("guard")
		Input.action_release("right")
		Input.action_release("left")
		print("[phase %d] f=%d  %s" % [phase, frames, ["ATTACK", "GUARD", "MOVE"][phase]])

	match phase:
		0:
			# 猛攻
			t += delta
			if t >= 0.16:
				t = 0.0
				if Input.is_action_pressed("attack"):
					Input.action_release("attack")
				else:
					Input.action_press("attack")
		1:
			# 举盾：按住 0.3 秒 -> 松开 0.5 秒，模拟"点挡找弹反时机"
			guard_t -= delta
			if guard_t <= 0.0:
				if Input.is_action_pressed("guard"):
					Input.action_release("guard")
					guard_t = 0.5
				else:
					Input.action_press("guard")
					guard_t = 0.3
		_:
			# 走位
			if Input.is_action_pressed("right"):
				Input.action_release("right")
				Input.action_press("left")
			else:
				Input.action_release("left")
				Input.action_press("right")

	if frames % 60 == 0:
		print("f=%d wave=%d score=%d hp=%d guard=%d parry=%d block=%d enemies=%d" % [
			frames, main.wave, main.score, main.player.hp, main.player.guard_charges,
			main.player.parry_count, main.player.block_count, main.enemies.size()
		])

	if frames > 1440 or main.over:
		print("AUTOTEST END f=%d score=%d wave=%d hp=%d parry=%d block=%d over=%s" % [
			frames, main.score, main.wave, main.player.hp,
			main.player.parry_count, main.player.block_count, str(main.over)
		])
		Engine.time_scale = 1.0
		Input.action_release("attack")
		Input.action_release("guard")
		Input.action_release("right")
		Input.action_release("left")
		get_tree().quit()
