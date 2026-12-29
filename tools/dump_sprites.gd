extends SceneTree
## 把程序化像素精灵导出成一张对照图，方便肉眼检查美术是否对齐。
## 运行：godot --headless --path . -s res://tools/dump_sprites.gd

const CELL := 34
const SCALE := 4


func _initialize() -> void:
	var art = load("res://scripts/pixel_art.gd")

	var p_frames := [["idle", 0], ["idle", 1], ["run", 0], ["run", 2], ["jump", 0], ["dash", 0], ["guard", 0], ["atk", 0], ["atk", 1], ["atk", 2], ["hurt", 0]]
	var e_frames := [["idle", 0], ["idle", 1], ["walk", 0], ["walk", 1], ["wind", 0], ["atk", 0], ["hurt", 0]]

	var cols: int = maxi(p_frames.size(), e_frames.size())
	var rows := 3
	var img := Image.create_empty(CELL * cols, CELL * rows, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.09, 0.10, 0.15, 1.0))

	for i in p_frames.size():
		var tex: ImageTexture = art.player(String(p_frames[i][0]), int(p_frames[i][1]))
		_blit(img, tex.get_image(), i, 0)
	for i in e_frames.size():
		var tex_g: ImageTexture = art.enemy(String(e_frames[i][0]), int(e_frames[i][1]), "grunt")
		_blit(img, tex_g.get_image(), i, 1)
	for i in e_frames.size():
		var tex_b: ImageTexture = art.enemy(String(e_frames[i][0]), int(e_frames[i][1]), "brute")
		_blit(img, tex_b.get_image(), i, 2)

	img.resize(img.get_width() * SCALE, img.get_height() * SCALE, Image.INTERPOLATE_NEAREST)
	var err := img.save_png("res://preview_sprites.png")
	print("dump_sprites: err=%d size=%dx%d" % [err, img.get_width(), img.get_height()])

	# 武器对照图：同一个 idle 姿态下持五种武器（顺序：剑 / 双匕 / 长枪 / 战斧 / 战锤）
	var weapons := ["ready", "dagger", "spear", "axe", "hammer"]
	var w_img := Image.create_empty(CELL * weapons.size(), CELL, false, Image.FORMAT_RGBA8)
	w_img.fill(Color(0.09, 0.10, 0.15, 1.0))
	for i in weapons.size():
		var wtex: ImageTexture = art.player("idle", 0, String(weapons[i]))
		_blit(w_img, wtex.get_image(), i, 0)
	w_img.resize(w_img.get_width() * SCALE, w_img.get_height() * SCALE, Image.INTERPOLATE_NEAREST)
	var werr := w_img.save_png("res://preview_weapons.png")
	print("dump_weapons: err=%d size=%dx%d" % [werr, w_img.get_width(), w_img.get_height()])
	quit()


func _blit(dst: Image, src: Image, col: int, row: int) -> void:
	var ox := col * CELL + (CELL - src.get_width()) / 2
	var oy := row * CELL + (CELL - src.get_height()) / 2
	dst.blend_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), Vector2i(ox, oy))
