class_name AntoniaRock
extends RefCounted
## Скала Антонии (уровень 1, CLAUDE.md §3 «Площадь у ворот»): неровный ArrayMesh вместо гладкой коробки.
## Грань скалы — сетка ~0,7 м, каждую вершину выдвигает из плоскости грани (наружу — d > 0):
##  • низ (нижние ~2/3) — голый рваный известняк: шум ~1 м, уступы с козырьками (над линией уступа скала выступает
##    вперёд), вертикальные трещины, отдельные выступы, у подножия — расширение к осыпи;
##  • верх (~1/3) — остатки гладкой облицовки: плиты 2 × 1,05 м вровень с плоскостью грани, часть выбита (там — рваная
##    скала чуть глубже), по нижней кромке облицовки — уступ;
##  • верхний край — неровный (выше края скалы бугры), крышка от края внутрь.
## Две поверхности: скала (rock) и облицовка (slab); нормали плоские (PS1).

## Шаг сетки, м.
const STEP := 0.7
## Доля высоты, с которой начинается облицовка.
const CLAD_FROM := 0.66
## Плита облицовки (вдоль, вверх), м; сколько плит осталось (доля).
const PLATE := Vector2(2.0, 1.05)
const PLATE_KEEP := 0.68
## Насколько за плитами рваная скала, м.
const PLATE_DEPTH := 0.32
## Насколько неровен верхний край (выше края скалы), м.
const TOP_BUMPS := 0.9

var _noise := FastNoiseLite.new()
var _noise2 := FastNoiseLite.new()
var _rock := SurfaceTool.new()
var _clad := SurfaceTool.new()
var _seed := 0


func _init(seed_value: int) -> void:
	_seed = seed_value
	_noise.seed = seed_value
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_noise.frequency = 0.09
	_noise.fractal_octaves = 3
	_noise2.seed = seed_value + 7
	_noise2.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_noise2.frequency = 0.23
	_rock.begin(Mesh.PRIMITIVE_TRIANGLES)
	_clad.begin(Mesh.PRIMITIVE_TRIANGLES)


## Грань скалы. origin — низ начала грани (на base_y), along — вдоль грани (единичный, горизонтальный), out — наружу,
## length — длина, м; base_y — низ (под землёй), ground — уровень земли у подножия, top — край скалы.
## flat_zones — [u_от, u_до, max_d]: здесь скала не выходит наружу больше max_d (щель у стены, тропа).
## taper — у обоих концов грани выдвижение плавно сходит к 0,15 м на этой длине (стык граней на углу).
func face(origin: Vector3, along: Vector3, out: Vector3, length: float, base_y: float, ground: float, top: float,
		flat_zones: Array = [], taper := 1.5) -> void:
	var nu := maxi(int(ceil(length / STEP)), 1)
	var height := top - base_y
	var nv := maxi(int(ceil(height / STEP)), 1)
	var clad_y := ground + (top - ground) * CLAD_FROM
	# Узлы сетки: [u][v] → точка; на верхнем ряду — бугры края
	var pts := []
	for i in nu + 1:
		var u := length * i / nu
		var col := []
		for j in nv + 1:
			var y := base_y + height * j / nv
			if j == nv:
				y = top + maxf(0.0, _noise2.get_noise_2d(u * 0.6, 40.0 + _seed)) * TOP_BUMPS
			var d := _disp(u, y, ground, top, clad_y, length, flat_zones, taper, j == nv)
			col.append(origin + along * u + Vector3(0.0, y - origin.y, 0.0) + out * d)
		pts.append(col)
	for i in nu:
		for j in nv:
			var a: Vector3 = pts[i][j]
			var b: Vector3 = pts[i + 1][j]
			var c: Vector3 = pts[i + 1][j + 1]
			var e: Vector3 = pts[i][j + 1]
			var uc := length * (i + 0.5) / nu
			var yc := base_y + height * (j + 0.5) / nv
			var st := _clad if (yc >= clad_y and _plate_kept(uc, yc, clad_y) and not _in_flat(uc, flat_zones)) else _rock
			var tile := 4.0 if st == _clad else 3.0
			_quad(st, a, b, c, e, along, tile, out)
	# Крышка: от неровного верхнего края внутрь скалы, на 1,2 м, до ровного края
	for i in nu:
		var a: Vector3 = pts[i][nv]
		var b: Vector3 = pts[i + 1][nv]
		var ib := origin + along * (length * (i + 1) / nu) - out * 1.2
		var ia := origin + along * (length * i / nu) - out * 1.2
		ib.y = top
		ia.y = top
		_quad(_rock, a, b, ib, ia, along, 3.0, Vector3.UP)


## Выдвижение точки грани наружу, м.
func _disp(u: float, y: float, ground: float, top: float, clad_y: float, length: float, flat_zones: Array,
		taper: float, top_row: bool) -> float:
	var d := 0.0
	if y >= clad_y and not top_row:
		# Облицовка: плита — вровень с плоскостью, выбитая — рваная скала глубже
		if _plate_kept(u, y, clad_y) and not _in_flat(u, flat_zones):
			d = 0.0
		else:
			d = -PLATE_DEPTH + 0.15 * _noise.get_noise_2d(u * 2.0, y * 2.0)
		# Нижняя кромка облицовки — уступ над рваным низом
		if y < clad_y + 0.4:
			d = maxf(d, 0.35)
	elif top_row:
		d = 0.1 * _noise.get_noise_2d(u, 99.0)
	else:
		var n := _noise.get_noise_2d(u, y)
		d = 0.5 + 0.7 * n
		# Уступы с козырьками: над волнистой линией скала резко выходит вперёд и уходит назад к следующему уступу
		for lk: float in [ground + 5.5, ground + 11.5]:
			var line := lk + 0.8 * _noise2.get_noise_2d(u * 0.5, lk)
			if y > line:
				d += 0.75 * clampf(1.0 - (y - line) / 2.6, 0.0, 1.0)
		# Вертикальные трещины
		for k in 5:
			var uc := length * (0.12 + 0.19 * k) + 1.5 * _noise2.get_noise_2d(k * 13.0, 3.0)
			var span_lo := ground + 1.0 + 4.0 * absf(_noise2.get_noise_2d(k * 7.0, 1.0))
			var span_hi := clad_y - 1.0 - 3.0 * absf(_noise2.get_noise_2d(k * 5.0, 2.0))
			if y > span_lo and y < span_hi:
				d -= 0.75 * exp(-pow((u - uc) / 0.32, 2.0))
		# Выступы скалы
		for k in 3:
			var cu := length * (0.2 + 0.3 * k) + 2.0 * _noise2.get_noise_2d(k * 11.0, 8.0)
			var cy := ground + 3.0 + 7.0 * absf(_noise2.get_noise_2d(k * 3.0, 9.0))
			var r2 := (pow(u - cu, 2.0) + pow((y - cy) * 1.3, 2.0)) / (2.0 * 1.8 * 1.8)
			d += 1.3 * exp(-r2)
		# Подножие шире — к осыпи
		d += 0.7 * clampf(1.0 - (y - ground) / 3.0, 0.0, 1.0)
	# Стык с соседней гранью на углу — почти вровень
	var edge := minf(u, length - u)
	if edge < taper:
		d = lerpf(0.15, d, edge / taper)
	for z: Array in flat_zones:
		if u >= float(z[0]) - 1.0 and u <= float(z[1]) + 1.0:
			var k := clampf(minf(u - (float(z[0]) - 1.0), float(z[1]) + 1.0 - u), 0.0, 1.0)
			d = lerpf(d, minf(d, float(z[2])), k)
	return d


func _in_flat(u: float, flat_zones: Array) -> bool:
	for z: Array in flat_zones:
		if u >= float(z[0]) and u <= float(z[1]) and float(z[2]) <= 0.0:
			return true
	return false


## Осталась ли плита облицовки в этом месте (ряды плит вразбежку; выбиты пятнами).
func _plate_kept(u: float, y: float, clad_y: float) -> bool:
	var row := floori((y - clad_y) / PLATE.y)
	var col := floori((u + (PLATE.x * 0.5 if row % 2 else 0.0)) / PLATE.x)
	var h := absi((col * 73856093) ^ (row * 19349663) ^ (_seed * 83492791)) % 1000 / 1000.0
	# Выбитые — чаще к низу облицовки и пятнами
	var patch := _noise2.get_noise_2d(col * 0.9, row * 0.9)
	return h + 0.25 * patch < PLATE_KEEP


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, e: Vector3, along: Vector3, tile: float, out: Vector3) -> void:
	var uv := func(p: Vector3) -> Vector2:
		return Vector2(p.dot(along), -p.y) / tile
	# Треугольники a-b-c, a-c-e; лицевая сторона — наружу (в Godot лицевая — по часовой: нормаль (C−A)×(B−A))
	var order := [a, b, c, a, c, e]
	if (c - a).cross(b - a).dot(out) < 0.0:
		order = [a, c, b, a, e, c]
	for p: Vector3 in order:
		st.set_uv(uv.call(p))
		st.add_vertex(p)


## Готовые меши: [скала, облицовка] (облицовка может быть пустой — тогда null).
func commit() -> Array:
	_rock.generate_normals()
	var rock := _rock.commit()
	_clad.generate_normals()
	var clad := _clad.commit()
	return [rock, clad if clad.get_surface_count() > 0 else null]
