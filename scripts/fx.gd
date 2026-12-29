extends Node
## 全局手感工具：命中停顿（hitstop）与屏幕震动强度。

var shake_amount := 0.0


func shake(amount: float) -> void:
	shake_amount = maxf(shake_amount, amount)


## 命中瞬间把时间放慢一小段（2~5 帧），让打击有"顿感"。
## 用忽略 time_scale 的计时器，否则慢放状态下永远等不到结束。
func hitstop(duration: float = 0.05) -> void:
	if Engine.time_scale < 1.0:
		return
	Engine.time_scale = 0.08
	await get_tree().create_timer(duration, true, false, true).timeout
	Engine.time_scale = 1.0


## 弹反成功的奖励慢动作：短促放慢，给玩家"这一下我读对了"的反馈。
func slowmo(scale: float = 0.35, duration: float = 0.32) -> void:
	if Engine.time_scale < 1.0:
		return
	Engine.time_scale = scale
	await get_tree().create_timer(duration, true, false, true).timeout
	Engine.time_scale = 1.0
