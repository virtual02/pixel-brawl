extends Control
## HUD：装甲格 + 护盾格、波次、分数、连击、横幅、暂停与结算叠层。
## 全部画在 320x180 的逻辑分辨率里，随视口一起整数放大。
## 文案统一用英文：Godot 默认字体不含中文，硬写中文会变成方块。
## 若要中文 HUD，把 font 换成 12px 像素中文字体（如 Zpix / 缝合像素字体）再改文案。

var hp := 5
var max_hp := 5
var guard := 3
var max_guard := 3
var wave := 1
var score := 0
var combo := 0
var paused := false
var over := false

var banner_text := ""
var banner_t := 0.0
var hint_t := 9.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func banner(text: String) -> void:
	banner_text = text
	banner_t = 1.2


func _process(delta: float) -> void:
	if banner_t > 0.0:
		banner_t = maxf(0.0, banner_t - delta)
	if hint_t > 0.0:
		hint_t = maxf(0.0, hint_t - delta)
	queue_redraw()


func _draw() -> void:
	var f := ThemeDB.fallback_font

	# 装甲（红）
	for i in max_hp:
		var col := Color(0.95, 0.28, 0.36) if i < hp else Color(0.26, 0.14, 0.20)
		draw_rect(Rect2(6.0 + float(i) * 8.0, 6.0, 6.0, 5.0), col)
		draw_rect(Rect2(8.0 + float(i) * 8.0, 4.0, 2.0, 2.0), col)

	# 护盾格（青）：格挡会消耗，弹反不消耗
	for i in max_guard:
		var gcol := Color(0.45, 0.88, 1.0) if i < guard else Color(0.14, 0.20, 0.26)
		draw_rect(Rect2(6.0 + float(i) * 8.0, 15.0, 6.0, 3.0), gcol)

	draw_string(f, Vector2(6, 30), "WAVE %d" % wave, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.62, 0.80, 0.94))
	draw_string(f, Vector2(238, 14), "%d" % score, HORIZONTAL_ALIGNMENT_RIGHT, 76, 8, Color(1.0, 0.86, 0.45))
	if combo > 1:
		draw_string(f, Vector2(238, 26), "COMBO x%d" % combo, HORIZONTAL_ALIGNMENT_RIGHT, 76, 8, Color(1.0, 0.58, 0.36))

	if banner_t > 0.0:
		var a := minf(1.0, banner_t * 1.6)
		draw_string(f, Vector2(0, 96), banner_text, HORIZONTAL_ALIGNMENT_CENTER, 320, 16, Color(1, 1, 1, a))

	if hint_t > 0.0 and not over:
		var ha := minf(1.0, hint_t)
		draw_string(
			f, Vector2(0, 172), "J ATTACK   H GUARD   SHIFT DASH   SPACE JUMP",
			HORIZONTAL_ALIGNMENT_CENTER, 320, 8, Color(0.70, 0.78, 0.90, ha * 0.9)
		)

	if paused and not over:
		draw_rect(Rect2(0, 0, 320, 180), Color(0, 0, 0, 0.55))
		draw_string(f, Vector2(0, 86), "PAUSED", HORIZONTAL_ALIGNMENT_CENTER, 320, 16, Color.WHITE)
		draw_string(f, Vector2(0, 106), "ESC RESUME", HORIZONTAL_ALIGNMENT_CENTER, 320, 8, Color(0.75, 0.82, 0.92))

	if over:
		draw_rect(Rect2(0, 0, 320, 180), Color(0.05, 0.02, 0.05, 0.62))
		draw_string(f, Vector2(0, 78), "YOU DIED", HORIZONTAL_ALIGNMENT_CENTER, 320, 16, Color(1.0, 0.45, 0.45))
		draw_string(f, Vector2(0, 98), "SCORE %d   WAVE %d" % [score, wave], HORIZONTAL_ALIGNMENT_CENTER, 320, 8, Color(0.9, 0.92, 0.96))
		draw_string(f, Vector2(0, 114), "R RETRY", HORIZONTAL_ALIGNMENT_CENTER, 320, 8, Color(0.7, 0.9, 1.0))
