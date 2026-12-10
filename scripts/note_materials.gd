class_name NoteMaterials
extends RefCounted
## Фоны экрана чтения записок (CLAUDE.md §6 «Записки»): материал записки рисуется кодом в Image 320×240, без скачанных
## текстур. Вне формы — прозрачно (видна затемнённая игра). У каждого материала — форма, место под текст (rect,
## пиксели экрана) и цвета букв: ink — текст и цитата, faint — подпись-источник и приписка, shadow — тень букв
## (процарапанные на воске, резьба по камню и свинцу) или прозрачная.
##   scroll — свиток: пергамент, сверху и снизу закатанные валики («Молельня»);
##   wax    — восковая табличка: тёмный воск в деревянной рамке, светлые процарапанные буквы («Трапеза»);
##   wood   — тонкая светлая дощечка с волокнами, чернила (как таблички Виндоланды; солдатские, доска у поста);
##   shard  — черепок: неровный контур битой глины, буквы углём («Подвал»);
##   stone  — известняк с вырезанной рамкой (водоём);
##   lead   — свинцовая гиря с бортиком (гиря менялы).
## Текстуры считаются один раз — при загрузке уровня (prewarm из NotesUI, полировка демо 12), дальше из кэша.

const W := 320
const H := 240

static var _cache := {}


## {"tex": ImageTexture, "rect": Rect2, "ink": Color, "faint": Color, "shadow": Color}
static func get_material(name: String) -> Dictionary:
	if not _cache.has(name):
		_cache[name] = _make(name)
	return _cache[name]


## Посчитать все фоны заранее (при загрузке уровня), чтобы открытие записки не подлагивало.
static func prewarm() -> void:
	for n: String in ["scroll", "wax", "wood", "shard", "stone", "lead"]:
		get_material(n)


static func _make(name: String) -> Dictionary:
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var d := {}
	match name:
		"wax":
			_wax(img)
			d = {"rect": Rect2(52, 44, 216, 152), "ink": Color(0.82, 0.74, 0.56), "faint": Color(0.66, 0.58, 0.42),
				"shadow": Color(0.0, 0.0, 0.0, 0.85)}
		"wood":
			_wood(img)
			d = {"rect": Rect2(36, 48, 248, 144), "ink": Color(0.10, 0.075, 0.06), "faint": Color(0.27, 0.20, 0.14),
				"shadow": Color(0, 0, 0, 0)}
		"shard":
			_shard(img)
			d = {"rect": Rect2(58, 46, 204, 146), "ink": Color(0.07, 0.055, 0.05), "faint": Color(0.19, 0.12, 0.09),
				"shadow": Color(0, 0, 0, 0)}
		"stone":
			_stone(img)
			d = {"rect": Rect2(44, 60, 232, 120), "ink": Color(0.27, 0.23, 0.18), "faint": Color(0.36, 0.32, 0.26),
				"shadow": Color(0.95, 0.92, 0.84, 0.55)}
		"lead":
			_lead(img)
			d = {"rect": Rect2(80, 52, 160, 136), "ink": Color(0.80, 0.80, 0.76), "faint": Color(0.66, 0.66, 0.63),
				"shadow": Color(0.05, 0.05, 0.06, 0.9)}
		_:
			_scroll(img)
			d = {"rect": Rect2(56, 36, 208, 168), "ink": Color(0.22, 0.13, 0.07), "faint": Color(0.36, 0.25, 0.15),
				"shadow": Color(0, 0, 0, 0)}
	d["tex"] = ImageTexture.create_from_image(img)
	return d


# ─── Шум ─────────────────────────────────────────────────────────────────────

static func _hash(x: int, y: int, s: int) -> float:
	var h := (x * 374761393 + y * 668265263 + s * 1442695041) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float(h & 0xffff) / 65535.0


static func _vnoise(x: float, y: float, s: int) -> float:
	var xi := floori(x)
	var yi := floori(y)
	var fx := x - xi
	var fy := y - yi
	fx = fx * fx * (3.0 - 2.0 * fx)
	fy = fy * fy * (3.0 - 2.0 * fy)
	var a := lerpf(_hash(xi, yi, s), _hash(xi + 1, yi, s), fx)
	var b := lerpf(_hash(xi, yi + 1, s), _hash(xi + 1, yi + 1, s), fx)
	return lerpf(a, b, fy)


static func _fbm(x: float, y: float, s: int) -> float:
	return _vnoise(x, y, s) * 0.55 + _vnoise(x * 2.1, y * 2.1, s + 7) * 0.3 + _vnoise(x * 4.3, y * 4.3, s + 13) * 0.15


static func _put(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < W and y < H:
		img.set_pixel(x, y, Color(clampf(c.r, 0, 1), clampf(c.g, 0, 1), clampf(c.b, 0, 1), c.a))


# ─── Свиток ──────────────────────────────────────────────────────────────────

static func _scroll(img: Image) -> void:
	var base := Color(0.80, 0.70, 0.52)
	# Лист между валиками: края чуть неровные, к краям темнее, пятна
	for y in range(18, 222):
		var jl := int(_vnoise(0.5, y * 0.15, 3) * 4.0)
		var jr := int(_vnoise(9.5, y * 0.15, 3) * 4.0)
		for x in range(40 + jl, 281 - jr):
			var n := _fbm(x * 0.06, y * 0.06, 1)
			var edge := minf(minf(x - 40.0, 280.0 - x), 18.0) / 18.0
			var k := 0.78 + n * 0.3 - (1.0 - edge) * 0.22
			var stain := _vnoise(x * 0.03, y * 0.03, 5)
			if stain > 0.72:
				k -= (stain - 0.72) * 0.9
			_put(img, x, y, Color(base.r * k, base.g * k, base.b * k * 0.96))
	_roll(img, 8, 28)
	_roll(img, 212, 232)


## Закатанный край: цилиндр из того же пергамента, по торцам — спираль витков.
static func _roll(img: Image, y0: int, y1: int) -> void:
	var h := float(y1 - y0)
	for y in range(y0, y1):
		var v := (y - y0 + 0.5) / h
		var shade := 0.45 + sin(v * PI) * 0.55
		for x in range(34, 287):
			var n := _fbm(x * 0.08, y * 0.3, 11)
			var k := shade * (0.75 + n * 0.3)
			# Складки поперёк валика
			k *= 0.92 + 0.08 * sin(x * 0.35 + _vnoise(x * 0.05, 0.0, 2) * 6.0)
			_put(img, x, y, Color(0.74 * k, 0.62 * k, 0.44 * k))
	# Торцы: эллипс с кольцами витков
	var cy := (y0 + y1) * 0.5
	for cx: float in [35.0, 286.0]:
		for y in range(y0, y1):
			for x in range(int(cx) - 5, int(cx) + 6):
				var dx := (x - cx) / 5.0
				var dy := (y - cy) / (h * 0.5)
				var r := sqrt(dx * dx + dy * dy)
				if r <= 1.0:
					var ring := 0.5 + 0.5 * sin(r * 16.0)
					var k := 0.35 + ring * 0.35
					_put(img, x, y, Color(0.70 * k, 0.56 * k, 0.38 * k))


# ─── Восковая табличка ───────────────────────────────────────────────────────

static func _wax(img: Image) -> void:
	for y in range(20, 221):
		for x in range(28, 293):
			var inner := x >= 44 and x < 277 and y >= 36 and y < 205
			if not inner:
				# Рамка: дерево, волокна вдоль длинной стороны, фаска по краю
				var g := _vnoise(x * 0.02, y * 0.5, 21) * 0.6 + _vnoise(x * 0.05, y * 1.3, 22) * 0.4
				var k := 0.72 + g * 0.4
				var ed := mini(mini(x - 28, 292 - x), mini(y - 20, 220 - y))
				if ed < 2:
					k *= 0.7
				var id := mini(mini(44 - x, x - 276), mini(36 - y, y - 204))
				if id >= -2 and id <= 0:
					k *= 1.18
				_put(img, x, y, Color(0.46 * k, 0.31 * k, 0.17 * k))
			else:
				# Воск: почти чёрный с коричневым, разводы от заглаживания; у рамки тень
				var n := _fbm(x * 0.05, y * 0.12, 25)
				var k := 0.85 + n * 0.35
				var dt := mini(y - 36, x - 44)
				if dt < 5:
					k *= 0.55 + dt * 0.09
				_put(img, x, y, Color(0.105 * k, 0.085 * k, 0.06 * k))
	# Дырки под шнурок на левой планке
	for cy: int in [70, 170]:
		for y in range(cy - 2, cy + 3):
			for x in range(33, 38):
				if Vector2(x - 35, y - cy).length() <= 2.2:
					_put(img, x, y, Color(0.05, 0.035, 0.02))


# ─── Деревянная дощечка ──────────────────────────────────────────────────────

static func _wood(img: Image) -> void:
	for y in range(34, 207):
		var jl := int(_vnoise(0.0, y * 0.2, 31) * 3.0)
		var jr := int(_vnoise(5.0, y * 0.2, 31) * 3.0)
		for x in range(16 + jl, 305 - jr):
			# Выемки для шнурка посередине коротких сторон
			if (x < 24 or x > 296) and absi(y - 120) < 6 - mini(absi(x - 16), absi(304 - x)) / 2:
				continue
			var top := 34 + int(_vnoise(x * 0.1, 0.0, 33) * 2.0)
			var bot := 206 - int(_vnoise(x * 0.1, 3.0, 33) * 2.0)
			if y < top or y > bot:
				continue
			# Волокна: тонкие полосы вдоль, с волной
			var wave := _vnoise(x * 0.01, y * 0.04, 34) * 8.0
			var grain := pow(0.5 + 0.5 * sin((y + wave) * 0.9 + _vnoise(x * 0.004, y * 0.3, 36) * 3.0), 6.0)
			var n := _vnoise(x * 0.02, y * 0.35, 35)
			var k := 0.9 + n * 0.1 - grain * 0.16
			var ed := mini(mini(x - 16, 304 - x), mini(y - top, bot - y))
			if ed < 3:
				k *= 0.8
			_put(img, x, y, Color(0.76 * k, 0.64 * k, 0.45 * k))
	# Две дырочки для шнурка
	for cx: int in [26, 294]:
		for y in range(108, 113):
			for x in range(cx - 2, cx + 3):
				if Vector2(x - cx, y - 110).length() <= 1.6:
					_put(img, x, y, Color(0.18, 0.13, 0.08))


# ─── Черепок ─────────────────────────────────────────────────────────────────

static func _shard(img: Image) -> void:
	# Битый край: несколько длинных прямых изломов и мелкие сколы между ними. Вершины — по неравным углам, радиус
	# не меньше эллипса, в котором лежит место под текст (иначе буквы вылезут за край)
	var c := Vector2(160, 118)
	var pts := PackedVector2Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = 26
	var angles: Array[float] = [0.0, 0.55, 0.8, 1.45, 2.2, 2.45, 3.0, 3.55, 4.05, 4.3, 4.95, 5.6, 5.85]
	for i in angles.size():
		var a := angles[i] + rng.randf_range(-0.06, 0.06)
		var f := rng.randf_range(1.06, 1.3)
		var p := c + Vector2(cos(a) * 150.0, sin(a) * 104.0) * f
		pts.append(Vector2(clampf(p.x, 4.0, W - 5.0), clampf(p.y, 4.0, H - 14.0)))
		# Скол: мелкая ступенька к следующей вершине
		if i % 3 == 1:
			var a2 := a + 0.12
			var p2 := c + Vector2(cos(a2) * 150.0, sin(a2) * 104.0) * (f - 0.07)
			pts.append(Vector2(clampf(p2.x, 4.0, W - 5.0), clampf(p2.y, 4.0, H - 14.0)))
	for y in H:
		for x in W:
			var q := Vector2(x + 0.5, y + 0.5)
			if not Geometry2D.is_point_in_polygon(q, pts):
				continue
			var dist := _edge_dist(q, pts)
			var nn := _fbm(x * 0.05, y * 0.05, 41)
			var k := 0.82 + nn * 0.3
			# Следы гончарного круга: пологие дуги поперёк черепка
			k *= 0.97 + 0.03 * sin((y + (x - 160.0) * (x - 160.0) * 0.0016) * 0.45)
			var col := Color(0.64 * k, 0.36 * k, 0.21 * k)
			# Излом: светлая сердцевина у края, тёмный кант
			if dist < 1.5:
				col = Color(0.38, 0.22, 0.13)
			elif dist < 4.0:
				col = Color(0.74 * k, 0.50 * k, 0.34 * k)
			# Вкрапления и потёки нагара
			if _hash(x, y, 43) > 0.985:
				col = col.darkened(0.3)
			var soot := _vnoise(x * 0.02, y * 0.02, 44)
			if soot > 0.68:
				col = col.darkened((soot - 0.68) * 1.2)
			_put(img, x, y, col)


static func _edge_dist(q: Vector2, pts: PackedVector2Array) -> float:
	var best := 1e9
	for i in pts.size():
		var p := Geometry2D.get_closest_point_to_segment(q, pts[i], pts[(i + 1) % pts.size()])
		best = minf(best, q.distance_to(p))
	return best


# ─── Камень ──────────────────────────────────────────────────────────────────

static func _stone(img: Image) -> void:
	for y in range(40, 201):
		for x in range(22, 299):
			var n := _fbm(x * 0.07, y * 0.07, 51)
			var k := 0.8 + n * 0.25
			if _hash(x, y, 52) > 0.97:
				k -= 0.12
			var ed := mini(mini(x - 22, 298 - x), mini(y - 40, 200 - y))
			if ed < 2:
				k *= 0.75
			# Вырезанная рамка: тёмная канавка, под ней светлый край
			if ed == 9 or ed == 10:
				k *= 0.62
			elif ed == 11:
				k *= 1.12
			_put(img, x, y, Color(0.74 * k, 0.70 * k, 0.60 * k))


# ─── Свинец ──────────────────────────────────────────────────────────────────

static func _lead(img: Image) -> void:
	for y in range(36, 205):
		for x in range(64, 257):
			var n := _fbm(x * 0.06, y * 0.06, 61)
			var k := 0.8 + n * 0.3
			var col := Color(0.34 * k, 0.35 * k, 0.37 * k)
			# Белёсый окисел пятнами
			var ox := _vnoise(x * 0.05, y * 0.05, 62)
			if ox > 0.7:
				col = col.lerp(Color(0.62, 0.63, 0.6), (ox - 0.7) * 1.6)
			# Бортик: светлый сверху-слева, тёмный снизу-справа
			var dl := x - 64
			var dt := y - 36
			var dr := 256 - x
			var db := 204 - y
			var ed := mini(mini(dl, dr), mini(dt, db))
			if ed < 7:
				col = col.lightened(0.18) if mini(dl, dt) <= mini(dr, db) else col.darkened(0.35)
			elif ed < 9:
				col = col.darkened(0.3)
			_put(img, x, y, col)
