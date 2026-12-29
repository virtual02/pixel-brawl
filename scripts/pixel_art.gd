extends RefCounted
## 程序化像素美术：所有精灵都在代码里逐像素画出来，项目零外部图片素材。
## 画法：先用纯色矩形拼出人形剪影 -> 自动描 1px 深色外轮廓 -> 转 ImageTexture。
## 每个精灵画布 32x26，角色身体以画布中线（x=16）为中心，脚底在 y=25。

const OUTLINE := Color(0.07, 0.06, 0.10, 1.0)
const W := 32
const H := 26

static var _cache: Dictionary = {}

# ---------------------------------------------------------------- 基础绘制

static func _new_image() -> Image:
	var img := Image.create_empty(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	return img


static func _rect(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	for i in w:
		for j in h:
			var px := x + i
			var py := y + j
			if px >= 0 and py >= 0 and px < img.get_width() and py < img.get_height():
				img.set_pixel(px, py, c)


static func _outline(img: Image, c: Color = Color(0.07, 0.06, 0.10, 1.0)) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var src := img.duplicate()
	for y in h:
		for x in w:
			if src.get_pixel(x, y).a > 0.0:
				continue
			var near := false
			if x > 0 and src.get_pixel(x - 1, y).a > 0.0:
				near = true
			elif x < w - 1 and src.get_pixel(x + 1, y).a > 0.0:
				near = true
			elif y > 0 and src.get_pixel(x, y - 1).a > 0.0:
				near = true
			elif y < h - 1 and src.get_pixel(x, y + 1).a > 0.0:
				near = true
			if near:
				img.set_pixel(x, y, c)


# ---------------------------------------------------------------- 人形本体

static func _body(img: Image, o: Dictionary) -> void:
	var dy: int = o["dy"]
	var hx := 16
	var lb: int = o["leg_back"]
	var lf: int = o["leg_front"]

	# 后腿 / 前腿（裤子 3x6 + 靴子 5x2）
	_rect(img, hx - 5 + lb, 18 + dy, 3, 6, o["pants"])
	_rect(img, hx - 6 + lb, 23 + dy, 5, 2, o["boot"])
	_rect(img, hx + 2 + lf, 18 + dy, 3, 6, o["pants"])
	_rect(img, hx + 1 + lf, 23 + dy, 5, 2, o["boot"])

	# 躯干 8x8 + 腰带
	_rect(img, hx - 4, 10 + dy, 8, 8, o["cloth"])
	_rect(img, hx - 4, 16 + dy, 8, 2, o["cloth2"])

	# 重装敌人的肩甲
	if o.get("big", false):
		_rect(img, hx - 6, 10 + dy, 3, 3, o["hair"])
		_rect(img, hx + 3, 10 + dy, 3, 3, o["hair"])

	# 头 8x7
	_rect(img, hx - 4, 3 + dy, 8, 7, o["skin"])
	_rect(img, hx - 4, 3 + dy, 8, 3, o["hair"])
	_rect(img, hx - 5, 4 + dy, 1, 3, o["hair"])
	_rect(img, hx + 4, 4 + dy, 1, 3, o["hair"])

	# 后臂
	_rect(img, hx - 5, 11 + dy, 2, 5, o["cloth2"])

	# 兜帽敌人：帽子压住头顶与两侧，脸部转为阴影
	if o.get("hood", false):
		_rect(img, hx - 5, 2 + dy, 10, 4, o["hair"])
		_rect(img, hx - 6, 3 + dy, 1, 6, o["hair"])
		_rect(img, hx + 5, 3 + dy, 1, 6, o["hair"])
		_rect(img, hx - 4, 6 + dy, 8, 4, Color(0.13, 0.10, 0.14))
	else:
		# 眼睛
		_rect(img, hx + 2, 6 + dy, 1, 1, Color(0.09, 0.08, 0.12))

	# 前臂（皮肤色）
	_rect(img, hx + 4, 11 + dy + int(o["arm_dy"]), 2, 4, o["skin"])

	# 武器
	_weapon(img, hx, dy, String(o["sword"]))


static func _weapon(img: Image, hx: int, dy: int, kind: String) -> void:
	var blade := Color(0.88, 0.92, 0.98)
	var blade2 := Color(0.52, 0.60, 0.76)
	var hilt := Color(1.0, 0.81, 0.36)
	var club := Color(0.46, 0.32, 0.24)
	if kind == "none":
		return
	elif kind == "ready":
		_rect(img, hx + 5, 12 + dy, 3, 2, hilt)
		_rect(img, hx + 6, 3 + dy, 2, 9, blade)
		_rect(img, hx + 6, 3 + dy, 1, 9, blade2)
	elif kind == "wind":
		_rect(img, hx + 3, 11 + dy, 3, 2, hilt)
		_rect(img, hx + 2, 0 + dy, 2, 10, blade)
		_rect(img, hx + 2, 0 + dy, 1, 10, blade2)
	elif kind == "slash":
		_rect(img, hx + 5, 12 + dy, 4, 3, hilt)
		_rect(img, hx + 8, 11 + dy, 9, 3, blade)
		_rect(img, hx + 8, 12 + dy, 9, 1, blade2)
	elif kind == "thrust":
		_rect(img, hx + 5, 12 + dy, 3, 2, hilt)
		_rect(img, hx + 7, 12 + dy, 10, 2, blade)
		_rect(img, hx + 7, 13 + dy, 10, 1, blade2)
	elif kind == "guard":
		# 竖剑格挡：剑身立在身前，手抬到胸口，剑侧加一条青色光（和举剑蓄力区分开）
		_rect(img, hx + 2, 13 + dy, 3, 2, hilt)
		_rect(img, hx + 3, 1 + dy, 2, 13, blade)
		_rect(img, hx + 3, 1 + dy, 1, 13, blade2)
		_rect(img, hx + 6, 3 + dy, 1, 10, Color(0.45, 0.88, 1.0))
	elif kind == "dagger":
		# 双匕：前手短刃朝前，后手短刃压在身后
		_rect(img, hx + 4, 12 + dy, 2, 2, hilt)
		_rect(img, hx + 6, 9 + dy, 2, 6, blade)
		_rect(img, hx - 7, 10 + dy, 2, 5, blade2)
	elif kind == "spear":
		# 长枪：一根长杆立到底，枪尖在最上
		_rect(img, hx + 5, 1 + dy, 2, 23, Color(0.55, 0.38, 0.24))
		_rect(img, hx + 5, 1 + dy, 1, 23, Color(0.38, 0.25, 0.16))
		_rect(img, hx + 5, 0 + dy, 2, 4, blade)
	elif kind == "axe":
		# 战斧：木柄 + 单边厚斧刃
		_rect(img, hx + 5, 5 + dy, 2, 14, Color(0.55, 0.38, 0.24))
		_rect(img, hx + 7, 4 + dy, 5, 6, blade2)
		_rect(img, hx + 7, 4 + dy, 1, 6, blade)
	elif kind == "hammer":
		# 战锤：木柄 + 方正锤头
		_rect(img, hx + 5, 7 + dy, 2, 12, Color(0.55, 0.38, 0.24))
		_rect(img, hx + 4, 3 + dy, 8, 5, Color(0.45, 0.47, 0.55))
		_rect(img, hx + 4, 3 + dy, 8, 1, blade)
	elif kind == "club":
		_rect(img, hx + 5, 12 + dy, 3, 2, Color(0.30, 0.22, 0.18))
		_rect(img, hx + 7, 8 + dy, 3, 6, club)
		_rect(img, hx + 7, 8 + dy, 3, 2, Color(0.60, 0.44, 0.33))
	elif kind == "club_wind":
		# 举棒过头
		_rect(img, hx + 3, 11 + dy, 3, 2, Color(0.30, 0.22, 0.18))
		_rect(img, hx + 3, 3 + dy, 3, 9, club)
		_rect(img, hx + 3, 3 + dy, 3, 2, Color(0.60, 0.44, 0.33))
	elif kind == "club_slash":
		# 横扫
		_rect(img, hx + 5, 12 + dy, 3, 3, Color(0.30, 0.22, 0.18))
		_rect(img, hx + 8, 11 + dy, 5, 4, club)
		_rect(img, hx + 8, 11 + dy, 5, 1, Color(0.60, 0.44, 0.33))
	elif kind == "club_wind_big":
		_rect(img, hx + 2, 11 + dy, 4, 3, Color(0.30, 0.22, 0.18))
		_rect(img, hx + 2, 0 + dy, 4, 11, club)
		_rect(img, hx + 2, 0 + dy, 4, 3, Color(0.60, 0.44, 0.33))
	elif kind == "club_slash_big":
		_rect(img, hx + 4, 11 + dy, 4, 5, Color(0.30, 0.22, 0.18))
		_rect(img, hx + 8, 9 + dy, 9, 7, club)
		_rect(img, hx + 8, 9 + dy, 9, 2, Color(0.60, 0.44, 0.33))


# ---------------------------------------------------------------- 玩家帧

static func player(state: String, frame: int, weapon: String = "") -> ImageTexture:
	var key := "p|%s|%d|%s" % [state, frame, weapon]
	if _cache.has(key):
		return _cache[key]
	var img := _new_image()
	var o := {
		"dy": 0,
		"leg_front": 0,
		"leg_back": 0,
		"arm_dy": 0,
		"sword": "ready",
		"hood": false,
		"hair": Color(0.90, 0.36, 0.33),
		"skin": Color(0.96, 0.79, 0.63),
		"cloth": Color(0.30, 0.72, 0.86),
		"cloth2": Color(0.16, 0.48, 0.64),
		"pants": Color(0.20, 0.22, 0.33),
		"boot": Color(0.11, 0.12, 0.19),
	}
	match state:
		"idle":
			o["dy"] = frame % 2
		"run":
			o["dy"] = 1 if frame % 2 == 0 else 0
			var offs := [-2, 0, 2, 0]
			o["leg_front"] = offs[frame % 4]
			o["leg_back"] = -offs[frame % 4]
			o["arm_dy"] = -1 if frame % 2 == 0 else 1
		"jump":
			o["dy"] = -1
			o["leg_front"] = 2
			o["leg_back"] = -2
		"dash":
			o["dy"] = 1
			o["leg_front"] = 3
			o["leg_back"] = -3
			o["sword"] = "none"
		"atk":
			match frame:
				0:
					o["sword"] = "wind"
				1:
					o["sword"] = "slash"
				2:
					o["leg_front"] = 2
					o["sword"] = "thrust"
		"hurt":
			o["dy"] = 1
			o["leg_front"] = -2
			o["leg_back"] = 2
			o["sword"] = "none"
		"guard":
			o["leg_front"] = 1
			o["leg_back"] = -1
			o["sword"] = "guard"
	# 指定武器时覆盖默认姿态（用于武器对照图与后续换武器）
	if weapon != "":
		o["sword"] = weapon
	_body(img, o)
	_outline(img)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


# ---------------------------------------------------------------- 敌人帧

static func enemy(state: String, frame: int, kind: String = "grunt") -> ImageTexture:
	var key := "e|%s|%d|%s" % [state, frame, kind]
	if _cache.has(key):
		return _cache[key]
	var brute := kind == "brute"
	var img := _new_image()
	var o := {
		"dy": 0,
		"leg_front": 0,
		"leg_back": 0,
		"arm_dy": 0,
		"sword": "club",
		"hood": true,
		"big": brute,
		"hair": Color(0.34, 0.26, 0.52) if brute else Color(0.55, 0.22, 0.28),
		"skin": Color(0.26, 0.22, 0.34) if brute else Color(0.32, 0.20, 0.24),
		"cloth": Color(0.28, 0.22, 0.44) if brute else Color(0.26, 0.13, 0.22),
		"cloth2": Color(0.18, 0.14, 0.30) if brute else Color(0.22, 0.09, 0.15),
		"pants": Color(0.15, 0.13, 0.22) if brute else Color(0.17, 0.13, 0.18),
		"boot": Color(0.09, 0.08, 0.13),
	}
	match state:
		"idle":
			o["dy"] = frame % 2
		"walk":
			var offs := [-2, 2]
			o["leg_front"] = offs[frame % 2]
			o["leg_back"] = -offs[frame % 2]
			o["dy"] = 1 if frame == 0 else 0
		"wind":
			o["dy"] = -1
			o["sword"] = "club_wind_big" if brute else "club_wind"
		"atk":
			o["sword"] = "club_slash_big" if brute else "club_slash"
		"hurt":
			o["dy"] = 1
	_body(img, o)
	_outline(img)
	# 兜帽下的发光眼睛
	_rect(img, 18, 6 + int(o["dy"]), 1, 1, Color(1.0, 0.86, 0.38))
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex
