extends Node3D
## Уровень 1 «Западная улица» (блокаут): от площади A у арки Робинсона через жилой квартал
## западнее Западной стены (долина Тиропеон) до ворот Антонии. Во тьме.
## Все координаты и размеры — в res://data/level_1_western_street.gd; здесь только сборка.
## Точки карты в игру переводит WorldCoords (k применяется только там); квартал строит QuarterBuilder.

## Герой вошёл в триггер за воротами Антонии.
signal level_finished

const D := preload("res://data/level_1_western_street.gd")
const P := preload("res://data/props.gd")
## Насколько низ построек уходит под мостовую, м: чтобы на уклоне не было щелей.
const SINK := 0.3
## Тонкие жерди лесов не режем на ячейки по 1 м: текстура на них почти не плывёт.
const THIN_CELL := 4.0
## Дальность «местной» геометрии (квартал, предметы): во тьме дальше тумана рисовать незачем.
const DETAIL_RANGE_DARK := 36.0
const DETAIL_RANGE_DAY := 70.0
const SAINT_SCENE := preload("res://scenes/actors/saint.tscn")
const FIRST_SAINT_CUTSCENE := "res://data/cutscenes/first_saint.gd"
## Светильник горит на камне впереди героя (полировка демо 5: раньше лежал вплотную, в 1,3 м): на таком расстоянии
## от места пробуждения, м (если ближе стена — ближе к герою, но не меньше LAMP_DIST_MIN); камень — LAMP_STONE (x, y, z), м.
const LAMP_DIST := 3.0
const LAMP_DIST_MIN := 1.6
const LAMP_STONE := Vector3(0.46, 0.32, 0.38)

## Новый забег начинается с главного меню (тесты, которые ставят уровень сами, его выключают).
@export var use_menu := true
## Пресеты освещения: «тьма» — вся игра, «день» — вступление (этап 4). Переключатель — в панели (0).
@export var darkness: LightingPreset
@export var day: LightingPreset
const DAY_CLASSIC: LightingPreset = preload("res://data/lighting/day_classic.tres")
var cinematic_day := true

## Цепочка ключей заставы (уровень 1).
## Щель у скалы: где завал (набор gap_barricade) и где огонь за ним.
var _gap_at := Vector3.INF
var _gap_fire := Vector3.INF
## Скала Антонии: верх, м, и прямоугольник по земле (x, z, ширина, глубина) — для отсвета по краю и тёплых пятен
var _rock_top := 0.0
var _rock_rect := Rect2()
var _gap_block := AABB()
## Прорыв (этап 8): тропа за щелью и концовка после креста. В сборке itch — null.
var _trail: BreakoutTrail
var _breakout: Breakout
var _keys: KeyChain
var _intro: Intro
## Главное меню, пока оно открыто (иначе null).
var _menu: MainMenu
var _b: LevelBuilder
var _quarter: QuarterBuilder
var _glows := Glows.new()
var _beacon_glows := Glows.new()
var _m := {}
## Y верха стены Храмовой горы (платформы) в игре.
var _wall_top := 0.0
## Y мостовой площади A.
var _plaza_y := 0.0
var _finished := false
var _is_day := false
var fire_shadows := true
var _fires: Array[OmniLight3D] = []
var _shadow_fire: OmniLight3D
var _fire_check := 0.0
var _audio_token := 0
## Светильник на земле, пока герой его не взял.
var _lamp: LampPickup
## Чекпойнт, который герой прошёл во время катсцены или поимки: сохраняется, когда управление вернётся ([id, точка, взгляд]).
var _pending_checkpoint: Array = []
## Что было в мире на последнем чекпойнте: предметы с физикой и то, что в левой руке (_respawn возвращает всё это).
var _snapshot := {}
var _flash: ColorRect
## Предметы, которые появляются только после тьмы (следы людей у арки, на площади, на местах толпы).
var _aftermath: Node3D
var _after_b: LevelBuilder
var _after_glows := Glows.new()
## Источники звука, которые звучат только днём / только во тьме.
var _day_sounds: Array[SoundEmitter] = []
var _dark_sounds: Array[SoundEmitter] = []
## Герой в доме с подвалом, куда сложили мёртвых (звучит слой dark_ambience).
var _in_cellar := false
## Святой у выхода из подвала: 0 — ещё не было, 1 — ждёт снаружи, 2 — было (DEAD_CELLAR.watcher).
var _cellar_watch := 0
## Стелс (этап 5): предметы с физикой, святые, первый святой и его катсцена.
var _phys: PhysProps
var _saints: Array[Saint] = []
var _first_saint: Saint
var _first_scene := false
## Середина створок ворот Антонии у земли (для конца демо).
var _gate_point := Vector3.ZERO
## Коробки скалы, здания, башен Антонии и стены у ворот (мир) — по ним конец демо ищет край скалы на фоне неба.
var _skyline_boxes: Array[AABB] = []
var _stealth := false
## Записки (этап 5б): в мире и экран чтения / журнал.
var _notes: Notes
var _glints: PickGlints
var _lure_active := false
var _lure_jug: PhysProp
var _lure_mark: MeshInstance3D
var _lure_t := 0.0
var _notes_ui: NotesUI
## Подсказки управления (этап 5б).
var _hints: Hints
## Сколько секунд пекся навмеш (для отчёта / отладки).
var nav_bake_ms := 0
## Расстановщик предметов и тел (полировка демо 6).
var _placer: PropPlacer
var _corpses: CorpsePlacer
## Анимация падения затоптанного → поза тела (data/props.gd POSES).
## Концы fall_back и hit_fall вычеркнуты (вывернуты) — такие лежат навзничь (death01).
const FALL_POSES := {"fall_flat": "collapse", "fall_back": "supine", "hit_fall": "supine", "hit_collapse": "hit_collapse"}
## Головы тел по id (CORPSES, опция id).
var _body_heads := {}
## Предметы с физикой и записки — места посчитаны расстановщиком при сборке: [вид, точка, поворот (, внутри)].
var _phys_spawns: Array = []
## Где на башне Антонии стоит жаровня маяка (её ставит расстановщик).
var _beacon_at := Vector3.INF
var _note_spots: Array = []

@onready var _player: Player = $Player
@onready var _geometry: Node3D = $Geometry
@onready var _sky: DarkSky = $DarkSky


func _ready() -> void:
	GameState.current_level = "level_1"
	PropRegistry.clear()
	_make_materials()
	_plaza_y = WorldCoords.gy(D.PLAZA.h)
	_wall_top = _plaza_y + D.TEMPLE_WALL.height
	_b = LevelBuilder.new(_geometry)
	var q: Dictionary = D.QUARTER.duplicate()
	q.shop = D.SHOP
	q.crown = D.WILSON_ARCH.crown
	q.styles = D.HOUSE_STYLES
	q.roof_holes = D.KEY_CHAIN.roof_holes
	q.parapet_gaps = D.KEY_CHAIN.parapet_gaps
	q.burnt = D.KEY_CHAIN.burnt.rect
	q.burnt_beams = D.KEY_CHAIN.burnt.beams
	q.burnt_landings = D.KEY_CHAIN.burnt.landings
	q.burnt_beam_width = D.KEY_CHAIN.burnt.beam_width
	_quarter = QuarterBuilder.new(_b, _m, q, D.QUARTER_MAP, D.TERRACES,
		WorldCoords.point(D.QUARTER.x, D.QUARTER.y), _plaza_y, _wall_top)
	_quarter.build()
	# Сначала вся геометрия, потом предметы: расстановщик опускает их лучом на то, что уже построено
	_build_ground()
	_build_temple_mount()
	_build_royal_stoa()
	_build_robinson_arch()
	_build_wilson_causeway()
	_build_houses()
	_build_construction()
	_build_antonia()
	_build_bounds()
	_build_props()
	_build_lights()
	# Запечённый свет (Свет 1): тёплые пятна у огоньков в нишах и жаровен
	# Огоньки «после тьмы» (светильники на площади и у её переулков) греют те же плиты: их строитель свет не
	# запекает (полировка демо 8 — раньше у этих светильников не было тёплого пятна)
	_b.warm_spots = _beacon_glows.light_spots() + _glows.light_spots() + _after_glows.light_spots()
	_b.warm_spots.append_array(_rock_warm_spots(_b.warm_spots))
	_b.commit()
	print("Запечённый свет: %d мс" % _b.bake_ms)
	_glows.commit(_geometry)
	var beacon := Node3D.new()
	_geometry.add_child(beacon)
	_beacon_glows.commit(beacon)
	for node in beacon.get_children():
		if node is VisualInstance3D:
			node.layers = 1 << (DemoEnd.FORTRESS_LAYER - 1)
	_build_navigation()
	_place_player()
	_notes_ui = NotesUI.new()
	_notes_ui.name = "NotesUI"
	add_child(_notes_ui)
	_notes_ui.setup(_player)
	_hints = Hints.new()
	_hints.name = "Hints"
	add_child(_hints)
	_hints.setup(_player)
	_setup_audio()
	# Вступление — днём; если оно уже пройдено, уровень сразу во тьме. Новый забег начинается с главного меню
	# (MainMenu): тот же собранный уровень во тьме с камерой-пролётом, по «Начать» — день и вступление.
	_is_day = not GameState.intro_done and not use_menu
	Awaken.respawn_handler = _respawn
	if GameState.intro_done:
		show_aftermath()
	else:
		_intro = Intro.new()
		_intro.name = "Intro"
		add_child(_intro)
		_intro.setup(self, D.INTRO, _player)
		if use_menu:
			_open_menu()
	_apply_lighting()


# ─── Главное меню ────────────────────────────────────────────────────────────

## Меню поверх собранного уровня: тьма, следы после неё, людей и дневных лотков нет, героя нет (камера меню своя).
func _open_menu() -> void:
	_intro.waiting = true
	_intro.set_shown(false)
	_aftermath.visible = true
	_player.visible = false
	_player.process_mode = Node.PROCESS_MODE_DISABLED
	_notes_ui.process_mode = Node.PROCESS_MODE_DISABLED
	_hints.process_mode = Node.PROCESS_MODE_DISABLED
	_hints.visible = false
	_menu = MainMenu.new()
	add_child(_menu)
	_menu.setup(self)
	_menu.start_requested.connect(_on_menu_start)
	var cts := get_node_or_null("ClickToStart")
	if cts:
		cts.blocked = true
	_menu.show_ui()


## «Начать» (экран уже чёрный): день, люди на площади, герой — и вступление, без второй сборки уровня.
func _on_menu_start() -> void:
	_aftermath.visible = false
	_intro.set_shown(true)
	_player.visible = true
	_player.process_mode = Node.PROCESS_MODE_INHERIT
	_player.eye_camera().make_current()
	_notes_ui.process_mode = Node.PROCESS_MODE_ALWAYS
	_hints.process_mode = Node.PROCESS_MODE_ALWAYS
	_hints.visible = true
	set_day(true, 0.0)
	var cts := get_node_or_null("ClickToStart")
	if cts:
		cts.blocked = false
	_menu = null
	_intro.waiting = false


# ─── Вступление: что днём и что после тьмы ───────────────────────────────────

## Делит PROPS и WALL_PROPS: что в рядах от INTRO.aftermath_from_row (видно с площади) — «после тьмы».
func _split_aftermath(props_list: Array, walls_list: Array) -> Dictionary:
	var out := {"props": [], "walls": [], "after_props": [], "after_walls": []}
	var from_row: int = D.INTRO.aftermath_from_row
	var always: Array = D.INTRO.always
	for e in props_list:
		var late: bool = e[2] >= from_row and not always.has(e[0])
		(out.after_props if late else out.props).append(e)
	for e in walls_list:
		var late: bool = e[2] >= from_row and not always.has(e[0])
		(out.after_walls if late else out.walls).append(e)
	return out


## Все предметы и тела уровня — через расстановщик (PropPlacer, CorpsePlacer; реестр data/props.gd).
## Что в рядах от INTRO.aftermath_from_row (видно с площади) и следы тьмы на площади — в узел «после тьмы».
func _build_props() -> void:
	var t0 := Time.get_ticks_msec()
	_placer = PropPlacer.new(_b.place_world(), _quarter, _b, _glows, int(D.PROP_DENSITY.get("seed", 7)))
	_placer.route_points = _route_points()
	var split := _split_aftermath(D.PROPS + _trail_props(), D.WALL_PROPS)
	var props := QuarterProps.new(_quarter, _placer, D.PROP_DENSITY)
	props.build(D.ROOMS, split.props, split.walls)
	_b.local = true
	# Предметы с физикой: место и высоту считает расстановщик, тела RigidBody3D появятся со стелсом
	for e in D.PHYS_PROPS:
		var off := Vector3(e[4] if e.size() > 4 else 0.0, 0.0, e[5] if e.size() > 5 else 0.0)
		var po: Dictionary = {"phys": true}
		if e[e.size() - 1] is Dictionary:
			po.merge(e[e.size() - 1])
		_placer.place(e[0], cell_point(e[1], e[2]) + off, deg_to_rad(e[3]), po)
	_phys_spawns = _placer.phys_spawns
	# Записки: на полу или поверх того, что лежит (подстилка в подвале)
	for e in D.NOTES:
		var opts: Dictionary = e[e.size() - 1] if e[e.size() - 1] is Dictionary else {}
		var p := cell_point(e[1], e[2]) + Vector3(e[4] if e.size() > 4 and not e[4] is Dictionary else 0.0, 0.0,
			e[5] if e.size() > 5 and not e[5] is Dictionary else 0.0)
		p.y = _placer.rest_height(p, -0.35 if opts.get("below", false) else 1.2)
		_note_spots.append([e[0], p, deg_to_rad(e[3]), _quarter.cell(e[1], e[2]) in QuarterBuilder.INDOOR])
	for e in _quarter.door_decor:
		_placer.emit(e[0], e[1], false)
	if _beacon_at != Vector3.INF:
		_placer.glows = _beacon_glows
		_placer.place("brazier", _beacon_at, 0.0, {"scale": 1.6, "no_shift": true, "solo": true, "tag": "маяк"})
		_placer.glows = _glows
	for e in _quarter.barricades:
		_placer.place_set("barricade", e[0], e[1], {"indoor": true})
	for e in D.PLAZA_PROPS:
		_placer.place(e[0], map_point(Vector2(e[1], e[2])), deg_to_rad(e[3]))
	_corpses = CorpsePlacer.new(_placer)
	for i in D.CORPSES.size():
		if D.CORPSES[i][3] < D.INTRO.aftermath_from_row:
			_place_corpse(i)
	_build_dead_cellar()
	# Завал в щели между стеной у ворот и скалой (землетрясение): телега на боку, балки, щиты, рогатки
	if _gap_at != Vector3.INF:
		# Каждый предмет — свой узел: в прорыве герой их растаскивает
		var pieces := Node3D.new()
		pieces.name = "GapBarricade"
		add_child(pieces)
		_placer.place_set("gap_barricade", _gap_at, 0.0, {"node": pieces, "solid": true})
		var body := StaticBody3D.new()
		body.name = "GapBlock"
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = _gap_block.size
		cs.shape = box
		body.add_child(cs)
		add_child(body)
		body.global_position = _gap_block.get_center()
		if _trail:
			_breakout = Breakout.new()
			add_child(_breakout)
			_breakout.build(self, _placer, _m, _trail, _gap_at, pieces, body)
	# Цепочка ключей заставы: ключи, лестница, решётка с замками, дверь на засове (scripts/key_chain.gd)
	_keys = KeyChain.new()
	add_child(_keys)
	_keys.build(self, _placer)
	_b.local = false
	_build_aftermath(props, split)
	props.place_list(D.HOUSE_DETAILS)
	props.weathering()
	add_child(_yard)
	_yard.build(self, _placer)
	add_child(_siege)
	_siege.build(self, _placer)
	add_child(_refuge)
	_refuge.build(self, _placer)
	add_child(_voice)
	_voice.build(self, _placer)
	CorpsePlacer.free_models()
	print("Расстановка: %d мс" % (Time.get_ticks_msec() - t0))
	if OS.is_debug_build() or ProjectSettings.get_setting_with_override("tma/debug/keys"):
		print(_placer.report("уровень 1"))
		print("Тела на виду: %d (не считая груды)\n  %s" % [_corpses.visible_count, "\n  ".join(_corpses.lines)])


## Точки маршрутов святых: рядом с ними ничего не ставится (PropPlacer.ROUTE_CLEAR).
func _route_points() -> Array:
	var out := []
	for e in D.SAINTS:
		out.append(cell_point(e[1], e[2]))
		for c: Vector2i in e[5]:
			out.append(cell_point(c.x, c.y))
	var fs: Dictionary = D.FIRST_SAINT
	for c: Vector2i in fs.patrol + fs.leaves_to:
		out.append(cell_point(c.x, c.y))
	return out


## Тело из CORPSES (номер i — ключ запекания "c:i"): [модель, как погиб или поза, колонка, ряд, голова °,
## (сдвиг x, z), {опции}].
func _place_corpse(i: int) -> void:
	var e: Array = D.CORPSES[i]
	var opts: Dictionary = {}
	var nums := []
	for k in range(4, e.size()):
		if e[k] is Dictionary:
			opts = e[k]
		else:
			nums.append(e[k])
	var spec := opts.duplicate()
	spec.model = e[0]
	if P.POSES.has(e[1]):
		spec.pose = e[1]
	else:
		spec.death = e[1]
	spec.at = cell_point(e[2], e[3]) + Vector3(float(nums[1]) if nums.size() > 1 else 0.0, 0.0,
		float(nums[2]) if nums.size() > 2 else 0.0)
	spec.head = NAN if nums.is_empty() or nums[0] == null else deg_to_rad(float(nums[0]))
	if opts.get("roof", false):
		# Тело на крыше (цепочка ключей): опора — верх крыши, а не мостовая
		var top: float = _placer.world.floor_at(spec.at, 14.0, 4.0)
		if not is_nan(top):
			spec.at.y = top
	if opts.has("side"):
		var d: Vector2i = QuarterProps.SIDES[opts.side]
		spec.side = Vector3(d.x, 0.0, d.y)
	var res: Dictionary = _corpses.place_body("c:%d" % i, spec)
	if res.is_empty():
		return
	if opts.has("id"):
		_body_heads[opts.id] = res.head


## Узел «после тьмы»: свой строитель (пакеты, коллизия) и свои огоньки; спрятан, пока вступление не прошло.
func _build_aftermath(props: QuarterProps, split: Dictionary) -> void:
	_aftermath = Node3D.new()
	_aftermath.name = "Aftermath"
	add_child(_aftermath)
	_after_b = LevelBuilder.new(_aftermath)
	# Мелочь «после тьмы» лежит на площади без своих стен — затенять её не по чему
	_after_b.bake_light = false
	props.set_builder(_after_b, _after_glows)
	props.place_list(split.after_props, split.after_walls)
	_after_b.local = true
	for i in D.CORPSES.size():
		if D.CORPSES[i][3] >= D.INTRO.aftermath_from_row:
			_place_corpse(i)
	for e in D.PLAZA_AFTERMATH:
		_placer.place(e[0], map_point(Vector2(e[1], e[2])), deg_to_rad(e[3]))
	# Дневной рынок у краёв площади после паники (полировка демо 10): брошенное там, где стояли ряды
	for e: Array in D.INTRO.day_market:
		if String(e[4]) != "":
			_placer.place_set(e[4], map_point(Vector2(e[1], e[2])), deg_to_rad(e[3]))
	# На местах людей толпы — брошенное и растоптанное (сами люди убежали или их унесли)
	for e in D.INTRO.crowd:
		if e[5] != "":
			_placer.place(e[5], map_point(Vector2(e[0], e[1])), deg_to_rad(e[2]))
	# Затоптанные лежат там, где упали в панике: поза — конец той же анимации падения (data/props.gd POSES),
	# голова — по ходу бега (упал вперёд) или назад (навзничь); где именно легли — запекание физикой
	var fi := 0
	for f: Dictionary in Intro.falls(D.INTRO, self):
		var k: Array = Corpses.KINDS[f.kind]
		var pose: String = FALL_POSES.get(k[1], "collapse")
		var back: bool = pose == "supine"
		# Тело — той же модели, что человек толпы (полировка демо 9: торговец, старик, пожилая женщина)
		var who: String = CutsceneActor.model_for_variant(int(D.INTRO.crowd[f.index][4]))
		_corpses.place_body("f:%d" % fi, {"model": who, "pose": pose, "at": f.at, "head": float(f.yaw) + (PI if back else 0.0),
			"fixed": true, "story": {"pool": "body"}, "label": "затоптан на площади (%s)" % f.anim})
		fi += 1
	# То, что опрокинули: лоток на боку, кувшин вдребезги
	for e in D.INTRO.day_props:
		var yaw := deg_to_rad(e[4])
		if String(e[5]).begins_with("set:"):
			# Брошенный лоток и рассыпанный товар (полировка демо 11: лоток стоит, набор *_abandoned) — там, где стоял
			_placer.place_set(String(e[5]).trim_prefix("set:"), map_point(Vector2(e[2], e[3])), yaw)
		else:
			_placer.place(e[5], map_point(Vector2(e[2], e[3])) + Basis(Vector3.UP, yaw) * Vector3(0.0, 0.0, 0.5), yaw, {"force": true})
	# Истории тел (лужи, брызги, предметы рядом) — по итоговой позе, после всего остального
	_corpses.place_stories()
	_after_b.local = false
	props.set_builder(_b, _glows)
	_after_b.commit()
	_after_glows.commit(_aftermath)
	_aftermath.visible = false
	_after_b.body.process_mode = Node.PROCESS_MODE_DISABLED


## Полосы волочения (DRAG_TRAILS) — в строки формата PROPS: кусок следа каждые 2,4 м вдоль ломаной, длинной осью
## по ходу. Рисунок куска (blood_trail_1…4) — по очереди вперемешку, каждый шестой кусок пропущен (след рвётся),
## куски чуть гуляют вбок. "blood_trail_wide" — тащили двоих: два следа рядом, со сдвигом вдоль и разными рисунками.
## На ступенях террас (земля в начале и в конце куска на разной высоте) кусков нет.
func _trail_props() -> Array:
	var out := []
	var step := PropLibrary.TRAIL_SIZE.y
	var n := 0
	for trail: Array in D.DRAG_TRAILS:
		var pts: Array = trail[1]
		var lanes := [-0.2, 0.22] if trail[0] == "blood_trail_wide" else [0.0]
		for lane_i in lanes.size():
			for i in pts.size() - 1:
				var a: Vector2 = pts[i]
				var b: Vector2 = pts[i + 1]
				var length := a.distance_to(b)
				var count := maxi(1, roundi(length / step))
				var dir := (b - a) / length
				var side := Vector2(-dir.y, dir.x)
				for k in count:
					n += 1
					var h := hash(Vector3i(n, lane_i, 71))
					if h % 6 == 0 and count > 1:
						continue
					var along := (k + 0.5 + (0.35 if lane_i == 1 else 0.0)) / count
					if along > 1.0:
						continue
					var mid := a + dir * (length * along) + side * (float(lanes[lane_i]) + (float(h / 7 % 100) / 99.0 - 0.5) * 0.12)
					var r0 := clampi(floori(mid.y - dir.y * step * 0.5), 0, _quarter.h - 1)
					var r1 := clampi(floori(mid.y + dir.y * step * 0.5), 0, _quarter.h - 1)
					if not is_equal_approx(_quarter.ground[r0], _quarter.ground[r1]):
						continue
					var c := floori(mid.x)
					var r := floori(mid.y)
					# Локальная −Z куска — по ходу волочения
					var yaw := rad_to_deg(atan2(-dir.x, -dir.y))
					var kind := "blood_trail_%d" % (1 + (h / 700) % PropLibrary.TRAIL_VARIANTS)
					out.append([kind, c, r, yaw, mid.x - c - 0.5, mid.y - r - 0.5, 0.0, 1.0])
	return out


## Подвал, куда сложили мёртвых (DEAD_CELLAR): груда тел в пеленах — одна модель corpse_pile у восточной стены.
func _build_dead_cellar() -> void:
	# Полировка демо 9: груда — одна модель prop_corpse_pile (тела в пеленах), ставит расстановщик к восточной стене
	var heap: Dictionary = D.DEAD_CELLAR.heap
	var center: Vector2 = heap.center
	var floor_y: float = _quarter.ground[floori(center.y)] - D.QUARTER.basement_depth
	var at := Vector3(_quarter.x0 + center.x, floor_y, _quarter.z0 + center.y)
	_placer.place("corpse_pile", at, deg_to_rad(float(heap.yaw)), {"indoor": true, "tag": "груда в подвале"})


## В подвале с мёртвыми и на лестнице к нему — тёмный гул поверх фона тьмы (плавно).
func _process(delta: float) -> void:
	if _quarter == null or _player == null:
		return
	_fire_check -= delta
	if _fire_check <= 0.0:
		_fire_check = 0.12
		_update_fire_shadow()
	if _stealth:
		_check_first_saint()
		_advance_patrol(floori(_player.global_position.z - _quarter.z0))
		_update_lure(delta)
		_check_peek_hint()
		if not _pending_checkpoint.is_empty() and not _control_busy():
			var c := _pending_checkpoint
			_set_checkpoint(c[0], c[1], c[2], c[3])
	var z: Array = D.DEAD_CELLAR.zone
	var c := floori(_player.global_position.x - _quarter.x0)
	var r := floori(_player.global_position.z - _quarter.z0)
	var inside: bool = not _is_day and c >= z[0] and c <= z[2] and r >= z[1] and r <= z[3]
	if inside == _in_cellar:
		return
	_in_cellar = inside
	if inside:
		AudioManager.set_layer("cellar", "dark_ambience", D.DEAD_CELLAR.fade_in)
	else:
		AudioManager.clear_layer("cellar", D.DEAD_CELLAR.fade_out)
	_cellar_watcher(inside)


## Святой у выхода из подвала (полировка демо 6, DEAD_CELLAR.watcher) — один раз: пока герой в доме, первый святой
## (если бродит спокойно) встаёт в 4–5 м от двери лицом к ней; герой вышел — он смотрит look с и уходит по своему
## маршруту (FIRST_SAINT.patrol мимо подвала больше не проходит). Раньше маршрут шёл мимо самой двери, и святой
## оказывался вплотную при каждом выходе.
func _cellar_watcher(inside: bool) -> void:
	var w: Dictionary = D.DEAD_CELLAR.watcher
	var fs: Saint = _first_saint
	if fs == null or not _first_scene or not w.get("on", true):
		return
	if inside and _cellar_watch == 0:
		if fs.state != Saint.State.WANDER and fs.state != Saint.State.PRAY:
			return
		var at := cell_point(w.cell.x, w.cell.y)
		var door := cell_point(w.door.x, w.door.y)
		var to := door - at
		fs.setup(at, atan2(-to.x, -to.z), [], Saint.State.PRAY)
		_cellar_watch = 1
	elif not inside and _cellar_watch == 1:
		_cellar_watch = 2
		await get_tree().create_timer(float(w.look)).timeout
		if fs.state == Saint.State.PRAY:
			var pts := []
			for c: Vector2i in D.FIRST_SAINT.patrol:
				pts.append(cell_point(c.x, c.y))
			fs.setup(fs.global_position, fs.rotation.y, pts, Saint.State.WANDER)


func show_aftermath() -> void:
	_aftermath.visible = true
	_after_b.body.process_mode = Node.PROCESS_MODE_INHERIT
	_start_stealth()
	_spawn_lamp()


## Светильник героя лежит перед ним, где он очнулся (в сторону цели): герой берёт его сам (E), до этого в руке пусто.
func _spawn_lamp() -> void:
	if GameState.has_lamp or _lamp != null:
		return
	var to := goal_point() - _player.global_position
	to.y = 0.0
	to = to.normalized()
	var space := get_world_3d().direct_space_state
	# Не за стеной: луч на высоте пояса, камень встаёт в 0,5 м перед препятствием
	var dist := LAMP_DIST
	var eye := _player.global_position + Vector3.UP * 0.8
	var wq := PhysicsRayQueryParameters3D.create(eye, eye + to * (LAMP_DIST + 0.5), 1, [_player.get_rid()])
	var wall := space.intersect_ray(wq)
	if not wall.is_empty():
		dist = maxf(LAMP_DIST_MIN, eye.distance_to(wall.position) - 0.5)
	var at := _player.global_position + to * dist
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.0, at + Vector3.DOWN * 1.0, 1)
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		at = hit.position
	# Камень, на котором стоит светильник (с коллизией: высота ниже шага героя — можно наступить)
	var stone := StaticBody3D.new()
	stone.name = "LampStone"
	add_child(stone)
	# Камень — предмет реестра (lamp_stone) через расстановщик: высоту он находит сам
	var mi := place_node("lamp_stone", at, atan2(-to.x, -to.z) + 0.35, stone, {"solo": true, "force": true, "tag": "камень светильника"})
	var top := at.y + LAMP_STONE.y
	if mi:
		stone.global_transform = mi.global_transform
		mi.transform = Transform3D()
		top = stone.global_position.y + LAMP_STONE.y
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = LAMP_STONE
	cs.shape = shape
	cs.position = Vector3.UP * LAMP_STONE.y * 0.5
	stone.add_child(cs)
	_lamp = LampPickup.new()
	add_child(_lamp)
	_lamp.global_position = Vector3(at.x, top, at.z) if mi == null else stone.global_position + Vector3.UP * LAMP_STONE.y
	_lamp.rotation.y = atan2(-to.x, -to.z) + deg_to_rad(40.0)
	if _player.hands():
		_player.hands().lamp = _lamp


# ─── Стелс (этап 5) ──────────────────────────────────────────────────────────

## Навмеш для святых: печётся при запуске из коллизий квартала (стены, предметы с коллизией, ступени).
## Только в пределах карты квартала (с площадью у ворот Антонии); крыши выше max_y не входят.
func _build_navigation() -> void:
	var t0 := Time.get_ticks_msec()
	var nm := NavigationMesh.new()
	nm.agent_radius = 0.25
	nm.agent_height = 1.6
	nm.agent_max_climb = 0.4
	nm.agent_max_slope = 40.0
	nm.cell_size = 0.25
	nm.cell_height = 0.1
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = 1
	var lo := INF
	var hi := -INF
	for g in _quarter.ground:
		lo = minf(lo, g)
		hi = maxf(hi, g)
	nm.filter_baking_aabb = AABB(Vector3(_quarter.x0 - 1.0, lo - 3.0, _quarter.z0 - 1.0),
		Vector3(_quarter.w + 2.0, hi - lo + 5.0, _quarter.h + 2.0))
	# Полировка демо 8: и то, что «после тьмы» (предметы с коллизией у площади и в нижних рядах): навмеш строится после
	# расстановки всех предметов и тел, святые не упираются в лотки и сундуки, которых нет в навмеше
	var src := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, src, _geometry)
	if _aftermath:
		var src2 := NavigationMeshSourceGeometryData3D.new()
		NavigationServer3D.parse_source_geometry_data(nm, src2, _aftermath)
		src.merge(src2)
	NavigationServer3D.bake_from_source_geometry_data(nm, src)
	NavigationServer3D.map_set_cell_height(get_world_3d().navigation_map, nm.cell_height)
	var region := NavigationRegion3D.new()
	region.name = "Navigation"
	region.navigation_mesh = nm
	add_child(region)
	nav_bake_ms = Time.get_ticks_msec() - t0
	print("Навмеш: %d мс, %d вершин, %d многоугольников" % [nav_bake_ms, nm.get_vertices().size(), nm.get_polygon_count()])


## Горожанин прячется у стены в разорённом доме.
var _yard := preload("res://scripts/courtyard.gd").new()
var _siege := preload("res://scripts/siege.gd").new()
var _refuge := preload("res://scripts/refuge.gd").new()
var _voice := preload("res://scripts/voice_house.gd").new()


## После тьмы: предметы с физикой, святые, чекпойнты (один раз).
func _start_stealth() -> void:
	if _stealth:
		return
	_stealth = true
	_refuge.player = _player
	_siege.start(_player, _keys)
	if _breakout:
		_breakout.start(_player)
	_phys = PhysProps.new()
	_phys.name = "PhysProps"
	add_child(_phys)
	for e: Array in _phys_spawns:
		_phys.spawn(e[0], e[1], e[2], true, "prop_placer")
	# Полировка демо 12: блик на том, что можно взять и кинуть (и на ключах заставы — KeyChain)
	_glints = PickGlints.new()
	_glints.name = "PickGlints"
	add_child(_glints)
	_glint_pickables()
	_keys.glints = _glints
	_notes = Notes.new()
	_notes.name = "Notes"
	add_child(_notes)
	for e: Array in _note_spots:
		_notes.spawn(e[0], e[1], e[2], e[3])
	# Надписи на предметах (полировка демо 11: водоём, гиря менялы, доска у поста под аркой)
	for e: Array in _placer.signs:
		_notes.add_sign(e[0], e[1], e[2])
	if _player.hands():
		_player.hands().props = _phys
		_player.hands().notes = _notes
		_player.hands().notes_ui = _notes_ui
	for e in D.SAINTS:
		var pts := []
		for c: Vector2i in e[5]:
			pts.append(cell_point(c.x, c.y))
		var st := Saint.State.WANDER if e[4] == "wander" else Saint.State.PRAY
		var off := Vector3(e[6] if e.size() > 6 else 0.0, 0.0, e[7] if e.size() > 7 else 0.0)
		var sn := _spawn_saint(e[0], cell_point(e[1], e[2]) + off, deg_to_rad(e[3]), pts, st)
		if e[4] == "kneel":
			sn.pray_anim = "pray_kneel"
		elif e[4] == "kneel_guard":
			# Над ключом на рынке (цепочка ключей): слышит даже присед рядом
			var kg: Dictionary = D.KEY_SAINT
			sn.pray_anim = "pray_kneel"
			sn.hearing = kg.hearing
			sn.sight_close = kg.sight_close
			sn.lamp_sight = kg.lamp_sight
		elif e[4] in ["watch", "kneel_watch"]:
			var w: Dictionary = D.WATCH_SAINT
			sn.pray_anim = "pray_kneel" if e[4] == "kneel_watch" else w.anim
			sn.hearing = w.hearing
			sn.sight_close = w.sight_close
			sn.lamp_sight = w.lamp_sight
			sn.hold_ground = w.hold_ground
			sn.object_hearing = w.object_hearing
	_place_first_saint()
	_keys.start(_player, _phys)
	_yard.start(_player, _keys, _glints)
	_voice.start(_player, _keys)
	for e in D.CHECKPOINTS:
		var area := Area3D.new()
		area.name = "Checkpoint_" + e[0]
		area.collision_mask = 1
		var cs := CollisionShape3D.new()
		var sphere := SphereShape3D.new()
		sphere.radius = e[4]
		cs.shape = sphere
		area.add_child(cs)
		add_child(area)
		area.global_position = cell_point(e[1], e[2]) + Vector3.UP
		var at := cell_point(e[1], e[2])
		var yaw := deg_to_rad(e[3])
		area.body_entered.connect(func(b: Node3D) -> void:
			if b is Player:
				_set_checkpoint(e[0], at, yaw))
	if not GameState.has_checkpoint:
		var c0: Array = D.CHECKPOINTS[0]
		_set_checkpoint(c0[0], cell_point(c0[1], c0[2]), deg_to_rad(c0[3]))


func _spawn_saint(variant: int, at: Vector3, yaw: float, points: Array, first_state: Saint.State) -> Saint:
	var v: Array = D.SAINT_VARIANTS[variant]
	var sn: Saint = SAINT_SCENE.instantiate()
	sn.model = v[0]
	sn.height_scale = v[1]
	sn.blood = v[2]
	sn.chant = v[3]
	sn.name = "Saint%d" % _saints.size()
	add_child(sn)
	sn.setup(at, yaw, points, first_state)
	sn.caught_player.connect(_on_caught)
	_saints.append(sn)
	return sn


## Первый святой: на коленях над телом в переулке, бьёт камнем; после катсцены — бродит (FIRST_SAINT.patrol).
var _patrol_stage := -1

# Патруль идёт своим ходом к уже посещённому участку дороги.
func _advance_patrol(row: int) -> void:
	if not _first_scene or not _first_saint or _first_saint.state != Saint.State.WANDER:
		return
	for i in D.ROAD_PATROL.size():
		var route: Array = D.ROAD_PATROL[i]
		if i <= _patrol_stage or row > route[0]:
			continue
		_patrol_stage = i
		_first_saint.patrol.clear()
		for p: Vector2i in route[1]:
			_first_saint.patrol.append(cell_point(p.x,p.y))
		_first_saint._patrol_i = 0


func _place_first_saint() -> void:
	_patrol_stage = -1
	var fs: Dictionary = D.FIRST_SAINT
	var pts := []
	for c: Vector2i in fs.patrol:
		pts.append(cell_point(c.x, c.y))
	var at := cell_point(fs.cell.x, fs.cell.y) + Vector3(fs.offset.x, 0.0, fs.offset.y)
	if _first_saint == null:
		_first_saint = _spawn_saint(fs.variant, at, deg_to_rad(fs.yaw), pts, Saint.State.PRAY)
	if _first_scene:
		# Катсцена уже была: очнулся — святой бродит, начиная с переулка
		var l: Vector2i = fs.leaves_to[0]
		_first_saint.setup(cell_point(l.x, l.y), deg_to_rad(0.0), pts, Saint.State.WANDER)
		# Очнулся: святой сначала уходит на север (от площади и чекпойнта), а не идёт прямо на героя
		_first_saint._patrol_i = mini(2, pts.size() - 1)
	else:
		_first_saint.setup(at, deg_to_rad(fs.yaw), pts, Saint.State.PRAY)
		_first_saint.strike_target = _victim_head()
		_first_saint.start_strikes()


## Голова жертвы первого святого (тело с id "victim" в CORPSES): сюда падает камень.
func _victim_head() -> Vector3:
	if _body_heads.has("victim"):
		return _body_heads.victim + Vector3.UP * 0.06
	var v: Vector2i = D.FIRST_SAINT.victim
	return cell_point(v.x, v.y) + Vector3.UP * 0.15


func set_checkpoint(id: String, at: Vector3, yaw: float) -> void:
	_set_checkpoint(id, at, yaw)


## Чекпойнт сохраняется только когда игрок сам управляет героем: пройдён во время катсцены, обморока или «очнулся» —
## ждёт, пока управление вернётся (_process), и тогда сохраняется со вспышкой.
## Рука снимается в момент входа в зону (held_at_entry — [вид, сколько]), а не когда чекпойнт сохранится: полировка
## демо 6 — раньше отложенный чекпойнт запоминал то, что оказалось в руке позже, и после поимки «возвращал» кувшин,
## которого на чекпойнте не было.
func _set_checkpoint(id: String, at: Vector3, yaw: float, held_at_entry: Array = []) -> void:
	if GameState.current_checkpoint == id and GameState.has_checkpoint:
		return
	if held_at_entry.is_empty():
		var h := _player.hands()
		held_at_entry = [h.held_kind if h else "", h.held_count if h else 0, h.held_origins.duplicate() if h else []]
	if _control_busy():
		_pending_checkpoint = [id, at, yaw, held_at_entry]
		return
	_pending_checkpoint = []
	GameState.current_checkpoint = id
	GameState.checkpoint_position = at
	GameState.checkpoint_yaw = yaw
	GameState.has_checkpoint = true
	_take_snapshot(held_at_entry)
	# В прорыве голову как раз дёрнуло назад: вспышка закрыла бы улицу
	if id != "breakout":
		_flash_checkpoint()


func _control_busy() -> bool:
	return Cutscenes.playing or Awaken.busy or _player.locked


## Снимок мира на чекпойнте: все предметы с физикой (вид, положение). То, что было в руке, — на место, где его взяли
## (полировка демо 11: после смерти рука всегда пустая, взятое лежит там, где лежало).
func _take_snapshot(held: Array) -> void:
	var items := []
	if _phys:
		for p in _phys.bodies:
			if is_instance_valid(p):
				items.append([p.kind, p.global_transform])
	if held.size() > 2:
		for o: Array in held[2]:
			items.append([o[0], o[1]])
	_snapshot = {"items": items}


## Вернуть мир к снимку: предметы — по местам (подобранные и разбитые возвращаются, брошенные — туда, где лежали),
## рука — пустая.
func _restore_snapshot() -> void:
	var hands := _player.hands()
	if hands:
		hands.drop_all()
	if _snapshot.is_empty() or _phys == null:
		return
	for p in _phys.bodies.duplicate():
		if is_instance_valid(p):
			p.queue_free()
	_phys.bodies.clear()
	for it: Array in _snapshot.items:
		var p := _phys.spawn(it[0], (it[1] as Transform3D).origin, 0.0)
		if p:
			p.global_transform = it[1]
	_glint_pickables()


## Блик (PickGlints) на всём, что можно взять в руку и кинуть: малые кувшины, камни, черепки.
func _glint_pickables() -> void:
	if _glints == null:
		return
	for p in _phys.bodies:
		if is_instance_valid(p) and p.pick_limit() > 0:
			_glints.add(p)


## Короткая белая вспышка: «сохранено» (чекпойнт записан).
func _flash_checkpoint() -> void:
	if _flash == null:
		var layer := CanvasLayer.new()
		layer.layer = 5
		add_child(layer)
		_flash = ColorRect.new()
		_flash.color = Color(1.0, 1.0, 1.0, 0.0)
		_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
		_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(_flash)
	var tw := create_tween()
	tw.tween_property(_flash, "color:a", 0.28, 0.25)
	tw.tween_property(_flash, "color:a", 0.0, 0.75)


func _on_caught(saint: Saint) -> void:
	for sn in _saints:
		if sn != saint and sn.state == Saint.State.CHASE:
			sn.reset()
	Awaken.caught_by_saint(saint, _player)


## В черноте после «поймали»: герой — к последнему чекпойнту, святые — по местам.
func _respawn() -> void:
	_voice.interrupt()
	_yard.leave()
	_pending_checkpoint = []
	_restore_snapshot()
	if _keys:
		_keys.on_respawn()
		_siege.reset()
	_player.teleport(GameState.checkpoint_position + Vector3.UP * 0.05, GameState.checkpoint_yaw)
	for sn in _saints:
		if sn != _first_saint:
			sn.reset()
	_place_first_saint()
	if _breakout:
		_breakout.on_respawn()


## Первый святой: герой ближе trigger_radius к устью переулка и видит его (в поле зрения, не за стеной) — катсцена.
## Полировка демо 12: раньше нужно было видеть самого святого — а его видно только вплотную у переулка.
func _check_first_saint() -> void:
	if _first_scene or _first_saint == null or Cutscenes.playing or Awaken.busy or _player.locked:
		return
	var fs: Dictionary = D.FIRST_SAINT
	var mouth := _first_mouth()
	var eye := _player.eye_camera().global_position
	var to := mouth + Vector3.UP * 1.0 - eye
	if Vector2(to.x, to.z).length() > float(fs.trigger_radius):
		return
	var look := -_player.eye_camera().global_basis.z
	if look.angle_to(to) > deg_to_rad(float(fs.trigger_angle)) or not _player.eye_camera().is_position_in_frustum(eye + to):
		return
	var q := PhysicsRayQueryParameters3D.create(eye, mouth + Vector3.UP * 1.0, 1, [_player.get_rid()])
	if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		return
	_first_scene = true
	_play_first_saint()


## Обучение броску после первого святого (один раз за игру, FIRST_SAINT.lure_jug / lure_mark): малый кувшин рядом с
## героем светится сильнее обычного; взял его — на дороге у устья переулка слабая метка «сюда». Кинул — метка гаснет.
func _start_lure() -> void:
	if GameState.story_flags.get("lure_done", false) or _phys == null or _glints == null:
		return
	var lj: Array = D.FIRST_SAINT.lure_jug
	var at := cell_point(lj[0].x, lj[0].y) + Vector3(lj[1], 0.0, lj[2])
	var best: PhysProp = null
	for p in _phys.bodies:
		if is_instance_valid(p) and p.kind == "jug_small" and p.global_position.distance_to(at) < 1.6:
			best = p
	if best == null:
		push_warning("Первый святой: нет малого кувшина у FIRST_SAINT.lure_jug")
		GameState.story_flags.lure_done = true
		return
	_lure_active = true
	_lure_jug = best
	_lure_t = 0.0
	_glints.add(best, true)
	var hands := _player.hands()
	if not hands.picked_up.is_connected(_on_lure_pick):
		hands.picked_up.connect(_on_lure_pick)


func _on_lure_pick(prop: PhysProp) -> void:
	if _lure_active and prop == _lure_jug and _lure_mark == null:
		_show_lure_mark()


func _update_lure(delta: float) -> void:
	if not _lure_active:
		return
	var hands := _player.hands()
	var holding := hands != null and hands.held_kind == "jug_small"
	if _lure_mark == null:
		if not is_instance_valid(_lure_jug):
			_lure_active = false
			GameState.story_flags.lure_done = true
		return
	_lure_t += delta
	var m := _lure_mark.material_override as StandardMaterial3D
	var a := 0.22 + 0.12 * sin(_lure_t * 3.2)
	m.albedo_color.a = a
	if not holding:
		_lure_active = false
		_lure_mark.queue_free()
		_lure_mark = null
		_lure_jug = null
		GameState.story_flags.lure_done = true


## Метка «сюда»: бледное тёплое кольцо со стрелкой-точкой на мостовой (своя текстура 32×32, без освещения, сквозь
## туман видна). Это подсказка, а не предмет — не через реестр.
func _show_lure_mark() -> void:
	var cell: Vector2i = D.FIRST_SAINT.lure_mark
	var at := cell_point(cell.x, cell.y)
	at.y = _placer.rest_height(at, 1.2) + 0.03
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var d := Vector2(x - 15.5, y - 15.5).length()
			var ring := 1.0 - clampf(absf(d - 12.0) / 1.6, 0.0, 1.0)
			var dot := 1.0 - clampf((d - 2.5) / 1.2, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 0.85, 0.6, maxf(ring, dot)))
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.albedo_color = Color(1.0, 0.85, 0.6, 0.3)
	mat.disable_fog = true
	mat.no_depth_test = false
	mat.render_priority = 1
	var q := PlaneMesh.new()
	q.size = Vector2(1.2, 1.2)
	_lure_mark = MeshInstance3D.new()
	_lure_mark.name = "LureMark"
	_lure_mark.set_meta("placed_by", "hint")
	_lure_mark.mesh = q
	_lure_mark.material_override = mat
	_lure_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_lure_mark)
	_lure_mark.global_position = at
	_lure_t = 0.0


## Устье переулка первого святого (у главной дороги).
func _first_mouth() -> Vector3:
	var fs: Dictionary = D.FIRST_SAINT
	var off: Vector2 = fs.mouth_offset
	return cell_point(fs.mouth.x, fs.mouth.y) + Vector3(off.x, 0.0, off.y)


func _play_first_saint() -> void:
	var sn := _first_saint
	var victim := _victim_head()
	# Куда падает камень (голова лежащего, чуть выше — в кадре рука и камень) и где висит свет катсцены
	var strike := victim + Vector3.UP * 0.25
	var to_hero := (_player.global_position - sn.global_position).normalized()
	await Cutscenes.play_file(FIRST_SAINT_CUTSCENE, {"actors": {"saint": sn},
		"points": {"stone": func() -> Vector3: return sn.stone_point(),
			"victim": victim + Vector3.UP * 0.15, "strike": strike,
			"alley_light": strike + Vector3.UP * 1.5 + to_hero * 0.8},
		"target": self, "level": self})
	if sn.state == Saint.State.SCENE:
		first_saint_leave()
	# Сцена кончилась, управление вернулось — здесь сохранение (со вспышкой)
	_set_checkpoint("first_saint", _player.global_position, _player.rotation.y)
	# После первого святого нужны присед и светильник (подсказки — один раз)
	_hints.request("crouch")
	_hints.request("lamp")
	_start_lure()


## Шаг катсцены: бьёт ровно, без пауз.
func first_saint_steady() -> void:
	if _first_saint and _first_saint.state == Saint.State.SCENE:
		_first_saint.strike_steady(true)


## Шаг катсцены: замер и поворачивает голову к камере.
func first_saint_freeze() -> void:
	if _first_saint and _first_saint.state == Saint.State.SCENE:
		_first_saint.stop_strikes()
		var cam := get_viewport().get_camera_3d()
		if cam:
			_first_saint.scene_look(cam.global_position)


## Шаг катсцены: святой встаёт и уходит вглубь переулка.
func first_saint_leave() -> void:
	if _first_saint and _first_saint.state == Saint.State.SCENE:
		_first_saint.stand_and_leave()
		# Вставая, роняет камень рядом с телом (полировка демо 6): глухой стук, камень лежит у головы убитого
		await get_tree().create_timer(0.45).timeout
		var from := _first_saint.drop_stone()
		if from == Vector3.INF:
			return
		var head := _victim_head()
		var side := (from - head)
		side.y = 0.0
		var at := head + (side.normalized() if side.length() > 0.05 else Vector3.RIGHT) * 0.32
		at.y = head.y
		var mi := place_node("stone_bloody", at, randf() * TAU, self, {"solo": true, "force": true, "tag": "камень святого"})
		if mi == null:
			return
		mi.name = "DroppedStone"
		AudioManager.play_3d("stone_drop", mi.global_position, {"db": -2.0})


## «Q / E — выглянуть» — у первого угла рядом со святым (PEEK_HINT), один раз за игру.
func _check_peek_hint() -> void:
	# Не перед самой катсценой первого святого: она бы спрятала строку
	if GameState.hints_shown.has("peek") or not _first_scene:
		return
	var ph: Dictionary = D.PEEK_HINT
	if _player.global_position.distance_to(cell_point(ph.cell.x, ph.cell.y)) > ph.radius:
		return
	for sn in _saints:
		if sn.global_position.distance_to(_player.global_position) < ph.saint_within:
			_hints.request("peek")
			return


## Для отладки и тестов.
func saints() -> Array[Saint]:
	return _saints


func phys_props() -> PhysProps:
	return _phys


func breakout() -> Breakout:
	return _breakout


func key_chain() -> KeyChain:
	return _keys


func hints() -> Hints:
	return _hints


## Отладка (панель 0, «К воротам»): решётка открыта, герой у ворот Антонии, концовка — ещё впереди.
func debug_to_gate() -> void:
	if Awaken.busy or _is_day:
		return
	_keys.debug_open()
	var end := get_node_or_null("DemoEnd")
	if end:
		end.queue_free()
		end.name = "DemoEndOld"
	_player.set_locked(false)
	if _breakout:
		_breakout.rewind()
	_first_scene = true
	_finished = false
	var g: Dictionary = D.ANTONIA_GATE
	_player.teleport(_gate_point + Vector3(0.6, 0.1, float(g.thickness) + float(g.trigger_depth) + 3.5), 0.0)


## Точка карты (x, y) на мостовой площади A.
## Предмет отдельным узлом через расстановщик (вступление, катсцены): PropPlacer.place_node.
func place_node(kind: String, approx: Vector3, yaw: float, parent: Node, opts: Dictionary = {}) -> MeshInstance3D:
	if _placer == null:
		return null
	return _placer.place_node(kind, approx, yaw, parent, opts)


func map_point(p: Vector2) -> Vector3:
	var pos := WorldCoords.point(p.x, p.y)
	pos.y = _plaza_y
	return pos


## Середина клетки карты квартала на земле.
func cell_point(c: int, r: int) -> Vector3:
	return _quarter.cell_center(c, r)


## Куда смотреть в конце вступления: на север по главной дороге, к кварталу и маяку.
func goal_point() -> Vector3:
	return _quarter.cell_center(20, 150) + Vector3.UP * 3.0


# ─── Звук ────────────────────────────────────────────────────────────────────

## Зоны эха по карте квартала, источники звука из данных, поверхность под ногами, точки ложных тревог.
func _setup_audio() -> void:
	var zones := SoundZones.new()
	zones.name = "SoundZones"
	add_child(zones)
	zones.build_quarter(_quarter, D.QUARTER)
	# Площадь A у арки — широкое эхо (вне карты квартала)
	var p: Dictionary = D.PLAZA
	zones.add_box(SoundZones.PLAZA,
		Vector3(WorldCoords.gx(p.x_west), _plaza_y - 0.5, WorldCoords.gz(p.y_south)),
		Vector3(WorldCoords.gx(p.x_east), _plaza_y + SoundZones.PLAZA_HEIGHT, WorldCoords.gz(p.y_north)), 0.5)
	AudioManager.surface_provider = _surface_at
	AudioManager.false_alarm_points = zones.alarm_points
	for e in D.SOUND_SOURCES:
		var pos := _quarter.cell_center(e[1], e[2]) + Vector3.UP * float(e[3])
		_add_sound(e[0], pos, e[4])
	# Огонь за завалом в щели у скалы (тропа на север) — тихий треск во тьме
	if _gap_fire != Vector3.INF:
		_add_sound("fire_crackle_far", _gap_fire, "dark")
	# Треск огня у каждой жаровни (реестр: fire) — во тьме
	for f: Dictionary in _placer.fires:
		if f.sound != "":
			_add_sound(f.sound, f.at, "dark")
	for e in D.PLAZA_SOUND_SOURCES:
		var pos := WorldCoords.point(e[1], e[2])
		pos.y = _plaza_y + float(e[3])
		_add_sound(e[0], pos, e[4])


func _add_sound(sound_name: String, pos: Vector3, when: String) -> void:
	var em := AudioManager.add_emitter(sound_name, self, pos, {"active": false})
	if em == null:
		return
	match when:
		"day":
			_day_sounds.append(em)
		"dark":
			_dark_sounds.append(em)
		_:
			em.set_active(true)


## Днём — гомон площади и дневные источники, во тьме — фон тьмы с ветром, хор в молельне и ложные тревоги.
## delay — через сколько секунд включить фон (гул, ветер), emitter_delay — 3D-источники и ложные тревоги («очнулся»:
## всё не разом, data/sounds.gd WAKE).
func _apply_audio(fade := 3.0, delay := 0.0, emitter_delay := 0.0) -> void:
	_audio_token += 1
	var token := _audio_token
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
		if token != _audio_token:
			return
	AudioManager.set_layer("bg", "ambience_day_crowd" if _is_day else "ambient_drone", fade)
	# Во тьме под гулом — тихий ветер (второй слой)
	if _is_day:
		AudioManager.clear_layer("wind", fade)
	else:
		AudioManager.set_layer("wind", "wind_drone", fade)
	if emitter_delay > delay:
		await get_tree().create_timer(emitter_delay - delay).timeout
		if token != _audio_token:
			return
	for em in _day_sounds:
		em.set_active(_is_day)
	for em in _dark_sounds:
		em.set_active(not _is_day)
	AudioManager.false_alarms_enabled = not _is_day


## Поверхность под ногами для шагов: мостки и лестницы на крыши — дерево, дворы, комнаты и крыши — земля,
## остальное (мостовая, площадь, ступени) — камень.
func _surface_at(pos: Vector3) -> String:
	var c := floori(pos.x - _quarter.x0)
	var r := floori(pos.z - _quarter.z0)
	var ch := _quarter.cell(c, r)
	if ch == " ":
		return "stone"
	if ch in "b/":
		return "wood"
	# На крыше (выше этажа) — глиняная обмазка
	if pos.y > _quarter.ground[clampi(r, 0, _quarter.h - 1)] + 2.5:
		return "earth"
	if ch in ",_:m":
		return "earth"
	return "stone"


## Y земли в точке z: в квартале — по террасам, южнее — площадь, севернее — у ворот Антонии.
func _ground_y(z: float) -> float:
	if _quarter == null or z > _quarter.z0 + _quarter.h:
		return _plaza_y
	return _quarter.ground_at_z(z)


# ─── Свет ────────────────────────────────────────────────────────────────────

func _current_preset() -> LightingPreset:
	return _day_preset() if _is_day else darkness


func _day_preset() -> LightingPreset:
	return day if cinematic_day else DAY_CLASSIC


## Сравнение при той же камере, без перезапуска толпы, музыки и катсцены.
func set_cinematic_day(on: bool) -> void:
	cinematic_day = on
	if _is_day:
		_apply_visual_lighting()


func _apply_lighting(audio_fade := 3.0, audio_delay := 0.0, emitter_delay := 0.0) -> void:
	_apply_visual_lighting()
	_apply_audio(audio_fade, audio_delay, emitter_delay)


func _apply_visual_lighting() -> void:
	var preset := _current_preset()
	preset.apply($WorldEnvironment.environment, $Sun, _player.get_node("Head/Camera3D"), _sky,
		1 << (LevelBuilder.INTERIOR_LAYER - 1))
	_set_detail_range(DETAIL_RANGE_DAY if _is_day else DETAIL_RANGE_DARK)
	if is_instance_valid(_menu) and not _menu.is_starting():
		PsxMaterial.set_global("psx_fog_color", D.MENU.fog)
		PsxMaterial.set_global("psx_fog_start", 2.5)
		PsxMaterial.set_global("psx_fog_end", D.MENU.fog_end)


func _set_detail_range(r: float) -> void:
	_b.set_detail_range(r)
	if _after_b:
		_after_b.set_detail_range(r)


## День или тьма (свет и звук). audio_fade — за сколько секунд сменится фон.
func set_day(on: bool, audio_fade := 3.0, audio_delay := 0.0, emitter_delay := 0.0) -> void:
	_is_day = on
	_apply_lighting(audio_fade, audio_delay, emitter_delay)


## Для катсцен (шаг «lighting»): смесь пресетов "day" / "darkness", t от 0 до 1. Звук не трогает.
func blend_lighting(from: String, to: String, t: float) -> void:
	var presets := {"day": _day_preset(), "darkness": darkness}
	var a: LightingPreset = presets[from]
	var b: LightingPreset = presets[to]
	LightingPreset.apply_blend(a, b, t, $WorldEnvironment.environment, $Sun, _player.get_node("Head/Camera3D"), _sky,
		1 << (LevelBuilder.INTERIOR_LAYER - 1))
	var ranges := {"day": DETAIL_RANGE_DAY, "darkness": DETAIL_RANGE_DARK}
	_set_detail_range(lerpf(ranges[from], ranges[to], t))


## Плавно заглушить дневные источники с этим звуком (пустое имя — все).
func fade_day_sound(sound_name: String, time: float) -> void:
	for em in _day_sounds:
		if sound_name == "" or em.sound_name == sound_name:
			em.fade_out(time)


## Для отладочной панели: день / тьма.
func toggle_day() -> void:
	_is_day = not _is_day
	_apply_lighting()


func is_day() -> bool:
	return _is_day


func _make_materials() -> void:
	# Фото-текстуры Poly Haven (textures/photo/, что куда — textures/README.md). Яркость и оттенок фото
	# подогнаны цветом материала под прежние (под них настроен свет): _photo(имя, средний цвет).
	# Фирменные рисунки — иродианская рустовка, плиты мостовой, гладкие плиты Антонии — процедурные,
	# в них фото подмешано зерном (ProcTextures.with_grain).
	var limestone := Color(0.84, 0.78, 0.64)
	_m.ashlar = PsxMaterial.make(ProcTextures.with_grain(ProcTextures.ashlar(128, 4, limestone, 11), "sandstone_blocks_04", 0.7))
	_m.slab = PsxMaterial.make(ProcTextures.with_grain(
		ProcTextures.ashlar(128, 3, Color(0.8, 0.77, 0.68), 12, 0, false, 0.4, 0.9, 0.2, 0.025), "rock_face_03", 0.45))
	_m.paving = PsxMaterial.make(ProcTextures.with_grain(
		ProcTextures.ashlar(64, 2, Color(0.7, 0.66, 0.58), 13, 0, false, 0.25, 0.6, 0.45, 0.05), "rock_wall_03", 0.45))
	# Главная дорога — крупные светлые плиты; боковые переулки — мелкая мостовая (фото); водосток — тот же камень чуть темнее
	var main_paving := ProcTextures.with_grain(
		ProcTextures.ashlar(64, 2, Color(0.84, 0.8, 0.7), 15, 0, false, 0.3, 0.7, 0.3, 0.04), "sandstone_blocks_04", 0.6)
	_m.paving_main = PsxMaterial.make(main_paving)
	_m.paving_dark = _photo("rock_wall_06", Color(0.5, 0.47, 0.42))
	_m.gutter = PsxMaterial.make(main_paving, Color(0.84, 0.82, 0.78))
	_m.gutter_edge = PsxMaterial.make(main_paving, Color(0.62, 0.6, 0.56))
	_m.lintel = PsxMaterial.make(ProcTextures.with_grain(
		ProcTextures.ashlar(64, 2, Color(0.82, 0.78, 0.68), 14, 2, true, 0.4, 0.8, 0.35, 0.04), "sandstone_blocks_04", 0.6))
	# Дома разные (§3): белая штукатурка богатых, простая кремовая, облупленная, охристая обмазка, бут
	_m.white = _photo("white_stucco_02", Color(0.92, 0.91, 0.87))
	_m.plaster_a = _photo("rough_plaster_03", Color(0.84, 0.8, 0.7))
	_m.plaster_b = _photo("white_rough_plaster", Color(0.82, 0.77, 0.67))
	_m.plaster_in = _photo("rough_plaster_03", Color(0.76, 0.72, 0.64))
	_m.ochre = _photo("clay_block_wall", Color(0.78, 0.67, 0.5))
	_m.rubble = _photo("yellow_stone_wall", Color(0.72, 0.66, 0.55))
	_m.rubble_in = _photo("rustic_stone_wall_02", Color(0.6, 0.55, 0.46))
	# Земля дворов, утоптанный пол комнат, плоские крыши (известковая обмазка)
	_m.earth = _photo("gravelly_sand", Color(0.55, 0.45, 0.33))
	_m.floor = _photo("dirt_floor", Color(0.5, 0.43, 0.34))
	_m.roof = _photo("rough_plaster_03", Color(0.68, 0.64, 0.56))
	# Дерево: балки потолка и кедр стои — тёмные доски, леса и мостки — старые доски
	_m.ceiling = _photo("dark_wooden_planks", Color(0.38, 0.27, 0.17))
	_m.wood = _photo("old_wood_floor", Color(0.5, 0.36, 0.22))
	# Сгоревший дом (полировка демо 12): закопчённая штукатурка, зола на полу, обугленное дерево балок
	_m.burnt = _photo("rough_plaster_03", Color(0.34, 0.3, 0.27))
	_m.burnt_floor = _photo("dirt_floor", Color(0.3, 0.27, 0.24))
	_m.charred = _photo("old_wood_floor", Color(0.24, 0.19, 0.15))
	# Скала Антонии: голый рваный известняк (низ скалы, откос у тропы)
	_m.rock = _photo("rock_face_03", Color(0.66, 0.62, 0.54))
	_m.door = PsxMaterial.make(ProcTextures.photo_door("old_wood_floor", Color(0.46, 0.32, 0.19), Color(0.36, 0.26, 0.17), 2))
	_m.cedar = _photo("dark_wooden_planks", Color(0.42, 0.27, 0.16))
	_m.column = _photo("white_stucco_02", Color(0.93, 0.91, 0.86))
	_m.gate = PsxMaterial.make(ProcTextures.photo_door("dark_wooden_planks", Color(0.42, 0.28, 0.16), Color(0.66, 0.47, 0.2), 3))
	_m.water = PsxMaterial.make(null, Color(0.08, 0.12, 0.13))


## Материал на фото-текстуре, средний цвет которой подогнан к target.
func _photo(name: String, target: Color) -> ShaderMaterial:
	return PsxMaterial.make(ProcTextures.photo(name), ProcTextures.photo_tint(name, target))


## ─── Мостовая площади и у ворот ──────────────────────────────────────────────
func _build_ground() -> void:
	var p: Dictionary = D.PLAZA
	var flat := func(_x: float, _z: float) -> float: return _plaza_y
	# Площадь A (под аркой и южнее), на восток — вдоль Южной стены
	var z_n := WorldCoords.gz(p.y_north)
	var z_s := WorldCoords.gz(p.y_south) + 2.0
	_terrain(-17.5, 0.5, z_s, z_n, flat)
	_terrain(0.5, WorldCoords.gx(p.x_east) + 2.0, z_s, WorldCoords.gz(D.TEMPLE_WALL.y_south) - 0.5, flat)
	# У ворот Антонии и за ними — на уровне северной террасы
	var top := _quarter.ground[0]
	var gate_flat := func(_x: float, _z: float) -> float: return top
	_terrain(WorldCoords.gx(D.ANTONIA_GATE.x_west), 0.5, _quarter.z0 + 0.5, WorldCoords.gz(520.0), gate_flat)


## Рельеф кусками по 20 м: каждый кусок — свой пакет, чтобы камера отсекала дальние.
func _terrain(x0: float, x1: float, z_south: float, z_north: float, height_at: Callable) -> void:
	var z := z_south
	while z > z_north + 0.01:
		var z_next := maxf(z - 20.0, z_north)
		var mesh := PsxMesh.terrain(x0, x1, z, z_next, height_at, 4.0, _b.cell)
		_b.mesh_with_trimesh(mesh, Transform3D(), _m.paving, false)
		z = z_next


## ─── Храмовая гора: Западная и Южная стены ───────────────────────────────────
func _build_temple_mount() -> void:
	var w: Dictionary = D.TEMPLE_WALL
	var bottom := _plaza_y - 2.0
	var z_sw := WorldCoords.gz(w.y_south)
	var z_nw := WorldCoords.gz(w.y_north)
	var t: float = w.thickness
	# Южная стена от ЮЗ угла на восток; Западная — от неё на север (стык без двойных граней)
	_b.box_between(Vector3(0.0, bottom, z_sw), Vector3(WorldCoords.gx(w.x_east), _wall_top, z_sw - t),
		_m.ashlar, 4.0, true, PsxMesh.FACE_NORTH | PsxMesh.FACE_BOTTOM | PsxMesh.FACE_TOP, 2.0)
	_b.box_between(Vector3(0.0, bottom, z_sw - t), Vector3(t, _wall_top, z_nw),
		_m.ashlar, 4.0, true, PsxMesh.FACE_EAST | PsxMesh.FACE_SOUTH | PsxMesh.FACE_NORTH | PsxMesh.FACE_BOTTOM | PsxMesh.FACE_TOP, 2.0)
	# Над платформой: низкий парапет над Царской стоей и задняя стена Западного портика дальше на север
	var stoa_north := z_sw - D.ROYAL_STOA.rows[-1] - 3.0
	var ph: float = w.parapet_height
	_b.box_between(Vector3(0.0, _wall_top, z_sw), Vector3(WorldCoords.gx(w.x_east), _wall_top + ph, z_sw - 0.5),
		_m.ashlar, 4.0, false, PsxMesh.FACE_BOTTOM)
	_b.box_between(Vector3(0.0, _wall_top, z_sw - 0.5), Vector3(0.5, _wall_top + ph, stoa_north),
		_m.ashlar, 4.0, false, PsxMesh.FACE_BOTTOM)
	_b.box_between(Vector3(0.0, _wall_top, stoa_north), Vector3(w.upper_thickness, _wall_top + w.upper_height, z_nw),
		_m.ashlar, 4.0, false, PsxMesh.FACE_BOTTOM | PsxMesh.FACE_NORTH | PsxMesh.FACE_EAST, 2.0)


## ─── Царская стоя: колонны на краю платформы ────────────────────────────────
func _build_royal_stoa() -> void:
	var s: Dictionary = D.ROYAL_STOA
	var z_sw := WorldCoords.gz(D.TEMPLE_WALL.y_south)
	var x0 := WorldCoords.gx(s.x_from)
	var x1 := WorldCoords.gx(s.x_to)
	var top: float = _wall_top + s.column_height
	var x := x0
	while x <= x1:
		for row in s.rows:
			_b.column(Vector3(x, _wall_top, z_sw - row), s.column_radius, s.column_height, _m.column, 10, 2.0, false)
		x += s.step
	var rows: Array = s.rows
	var roof_n: float = z_sw - rows[-1] - 2.0
	_b.box_between(Vector3(x0 - 2.0, top, z_sw - 1.0), Vector3(x1 + 2.0, top + s.roof_thickness, roof_n),
		_m.cedar, 2.0, false, PsxMesh.FACE_TOP, 2.0)
	# Средний неф между вторым и третьим рядом — выше
	_b.box_between(Vector3(x0 - 2.0, top + s.roof_thickness, z_sw - rows[1]),
		Vector3(x1 + 2.0, top + s.roof_thickness + s.nave_raise, z_sw - rows[2]), _m.ashlar, 4.0, false,
		PsxMesh.FACE_BOTTOM | PsxMesh.FACE_TOP, 2.0)


## ─── Арка Робинсона и лестница на 7 малых арках ─────────────────────────────
func _build_robinson_arch() -> void:
	var a: Dictionary = D.ROBINSON_ARCH
	var zc := WorldCoords.gz(a.y)
	var hw: float = a.width * 0.5
	var sy := _ground_y(zc) - 0.1
	var span: float = a.span
	var pier: float = a.pier
	var deck: float = sy + a.height
	# Арка от лица стены на запад; восточная опора уходит в стену
	var mesh := PsxMesh.arch_block(span + pier * 2.0, a.height, a.width, span, a.spring, 4.0, _b.cell)
	_b.mesh_with_trimesh(mesh, Transform3D(Basis(), Vector3(-span * 0.5, sy, zc)), _m.ashlar)
	# Парапеты моста и дверь в стене на уровне моста
	for side in [-1.0, 1.0]:
		var z: float = zc + side * (hw - 0.2)
		_b.box_between(Vector3(-span - pier, deck, z - 0.2), Vector3(0.0, deck + 1.1, z + 0.2), _m.ashlar, 4.0, false)
	_b.box_between(Vector3(-0.08, deck, zc - a.door_width * 0.5), Vector3(0.0, deck + a.door_height, zc + a.door_width * 0.5),
		_m.gate, 2.0, false, PsxMesh.FACE_EAST)

	# Лестница: от опоры на юг, вниз до мостовой. Пролёт 0 — у опоры, последний — внизу.
	var st: Dictionary = D.ROBINSON_STAIR
	var n: int = st.segments
	var seg: float = st.length / n
	var x_w := -span - pier
	var x_e := -span
	var z_top := zc + hw
	var z_foot: float = z_top + st.length
	var foot_y := _ground_y(z_foot)
	var stair_y := func(z: float) -> float: return lerpf(deck, foot_y, (z - z_top) / st.length)
	for i in n:
		var z_n := z_top + seg * i
		var z_s := z_n + seg
		var base := minf(_ground_y(z_s), _ground_y(z_n)) - SINK
		var block_top: float = stair_y.call(z_s)
		var bh := block_top - base
		if i < n - 1 and bh > 0.5:
			var r := minf(st.arch_span * 0.5, (bh - 0.6) * 0.5)
			var rot := Basis(Vector3.UP, PI * 0.5)
			var origin := Vector3((x_w + x_e) * 0.5, base, (z_n + z_s) * 0.5)
			if r >= 0.4:
				var spring := maxf(0.0, bh - r - 0.6)
				var arch := PsxMesh.arch_block(seg, bh, pier, r * 2.0, spring, 4.0, _b.cell)
				_b.mesh_with_trimesh(arch, Transform3D(rot, origin), _m.ashlar)
				# Задняя стенка ниши (под проходной аркой её нет — там ход в квартал)
				var zc_seg := (z_n + z_s) * 0.5
				if i != st.passage:
					_b.box_between(Vector3(x_w + 0.05, base, zc_seg - r), Vector3(x_e - st.niche_depth, base + spring + r, zc_seg + r),
						_m.ashlar, 4.0, false)
			else:
				_b.box_between(Vector3(x_w, base, z_n), Vector3(x_e, block_top, z_s), _m.ashlar, 4.0, true)
		else:
			block_top = base
		# Ступени поверх пролёта (верхние unfinished пролётов — недостроены)
		if i < st.unfinished:
			continue
		var rise: float = stair_y.call(z_n) - block_top
		var count := maxi(1, roundi(rise / st.step_rise))
		var tread := seg / count
		for k in count:
			var y_top := block_top + rise * (k + 1) / count
			_b.box_between(Vector3(x_w, block_top, z_s - tread * (k + 1)), Vector3(x_e, y_top, z_s - tread * k),
				_m.paving, 4.0, false)


## ─── Мост Уилсона западнее квартала (над кварталом — опоры V на карте) ─────────
func _build_wilson_causeway() -> void:
	var rows := []
	for r in _quarter.h:
		if (D.QUARTER_MAP[r] as String).contains("V"):
			rows.append(r)
	if rows.is_empty():
		return
	var z_n: float = _quarter.z0 + rows[0]
	var z_s: float = _quarter.z0 + rows[rows.size() - 1] + 1
	var g := _quarter.ground_at_z(z_s - 0.5)
	_b.box_between(Vector3(WorldCoords.gx(D.WILSON_ARCH.causeway_x), g - 1.0, z_n), Vector3(_quarter.x0, _wall_top, z_s),
		_m.ashlar, 4.0, false, PsxMesh.FACE_BOTTOM | PsxMesh.FACE_EAST, 2.0)


## ─── Дома на юге площади и Верхний город фоном ───────────────────────────────
func _build_houses() -> void:
	for i in D.PLAZA_HOUSES.size():
		var e: Array = D.PLAZA_HOUSES[i]
		_house(WorldCoords.gx(e[0]), WorldCoords.gx(e[1]), WorldCoords.gz(e[3]), WorldCoords.gz(e[2]), e[4],
			_m.plaster_a if i % 2 else _m.plaster_b, Vector3.FORWARD, i + 100)
	# Стены по краям площади: за ними не видно пустоты за краем мостовой
	for e: Array in D.PLAZA_WALLS:
		_b.box_between(Vector3(WorldCoords.gx(e[0]), _plaza_y - SINK, WorldCoords.gz(e[2])),
			Vector3(WorldCoords.gx(e[1]), _plaza_y + e[4], WorldCoords.gz(e[3])), _m[e[5]], 4.0, true, PsxMesh.FACE_BOTTOM, 2.0)
	for i in D.BACKDROP.size():
		var e: Array = D.BACKDROP[i]
		var z_s := WorldCoords.gz(e[2])
		var z_n := WorldCoords.gz(e[3])
		_b.box_between(Vector3(WorldCoords.gx(e[0]), _plaza_y - SINK, z_s), Vector3(WorldCoords.gx(e[1]), _plaza_y + e[4], z_n),
			_m.plaster_b if i % 2 else _m.plaster_a, 4.0, false, PsxMesh.FACE_BOTTOM, 4.0)


## Дом-коробка с плоской крышей, парапетом, закрытой дверью и ставнями на северном фасаде.
func _house(x0: float, x1: float, z_n: float, z_s: float, height: float, mat: Material, _facing: Vector3, seed: int) -> void:
	var base := minf(_ground_y(z_s), _ground_y(z_n)) - SINK
	var top: float = _ground_y((z_n + z_s) * 0.5) + height
	_b.box_between(Vector3(x0, base, z_n), Vector3(x1, top, z_s), mat, 3.0, true,
		PsxMesh.FACE_BOTTOM | PsxMesh.FACE_TOP | PsxMesh.FACE_SOUTH)
	var p := 0.25
	var ph: float = D.QUARTER.parapet
	_b.box_between(Vector3(x0, top - 0.1, z_n - 0.03), Vector3(x1, top + ph, z_n + p), mat, 3.0, false, PsxMesh.FACE_BOTTOM)
	_b.box_between(Vector3(x0, top - 0.1, z_n + p), Vector3(x0 + p, top + ph, z_s), mat, 3.0, false, PsxMesh.FACE_BOTTOM)
	_b.box_between(Vector3(x1 - p, top - 0.1, z_n + p), Vector3(x1, top + ph, z_s), mat, 3.0, false, PsxMesh.FACE_BOTTOM)
	# Дверь (закрытая створка в проёме) с каменной перемычкой и ставни на окнах
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var gy := _ground_y(z_n)
	var dh: float = D.QUARTER.door_height
	var dx := rng.randf_range(x0 + 1.5, x1 - 1.5)
	_b.box_between(Vector3(dx - 0.48, gy, z_n - 0.06), Vector3(dx + 0.48, gy + dh, z_n), _m.door, 1.0, false, PsxMesh.FACE_SOUTH)
	_b.box_between(Vector3(dx - 0.75, gy + dh, z_n - 0.1), Vector3(dx + 0.75, gy + dh + 0.3, z_n), _m.lintel, 1.0, false, PsxMesh.FACE_SOUTH)
	if height >= 6.0:
		var n := maxi(1, floori((x1 - x0) / 4.0))
		for k in n:
			var wx := lerpf(x0 + 1.0, x1 - 1.0, (k + 0.5) / n)
			var wy := top - 2.4
			_b.box_between(Vector3(wx - 0.35, wy, z_n - 0.07), Vector3(wx + 0.35, wy + 0.8, z_n), _m.wood, 1.0, false, PsxMesh.FACE_SOUTH)


## ─── Стройка: леса и кучи камня ──────────────────────────────────────────────
func _build_construction() -> void:
	for e in D.SCAFFOLDS:
		var x := WorldCoords.gx(e[0])
		var z := WorldCoords.gz(e[1])
		_scaffold(Vector3(x, _ground_y(z), z), Vector3(e[2], e[3], e[4]))
	for e in D.STONE_PILES:
		var x := WorldCoords.gx(e[0])
		var z := WorldCoords.gz(e[1])
		_stone_pile(Vector3(x, 0.0, z), e[2], e[3])


## Леса: стойки по периметру, перекладины через 2 м, настил через ярус вдоль длинных сторон.
## Внутрь не зайти: коллизия — одна коробка на весь объём.
func _scaffold(base: Vector3, size: Vector3) -> void:
	var pole := 0.12
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	var nx := maxi(1, ceili(size.x / 2.0))
	var nz := maxi(1, ceili(size.z / 2.0))
	var y0 := base.y - SINK
	var top := base.y + size.y
	for i in nx + 1:
		for j in nz + 1:
			if i != 0 and i != nx and j != 0 and j != nz:
				continue
			var p := base + Vector3(lerpf(-hx, hx, float(i) / nx), 0.0, lerpf(-hz, hz, float(j) / nz))
			_b.box(Vector3(p.x, y0, p.z), Vector3(pole, top - y0, pole), _m.wood, 1.0, false, 0.0, 0, THIN_CELL)
	var levels := floori(size.y / 2.0)
	for l in levels:
		var y := base.y + 2.0 * (l + 1)
		for zs in [-hz, hz]:
			_b.box(Vector3(base.x, y, base.z + zs), Vector3(size.x + pole, 0.1, 0.1), _m.wood, 1.0, false, 0.0, 0, THIN_CELL)
		for xs in [-hx, hx]:
			_b.box(Vector3(base.x + xs, y, base.z), Vector3(0.1, 0.1, size.z + pole), _m.wood, 1.0, false, 0.0, 0, THIN_CELL)
		if l % 2 == 1:
			# Настил вдоль длинных сторон
			if size.x >= size.z:
				for zs in [-hz, hz]:
					_b.box(Vector3(base.x, y + 0.1, base.z + zs * 0.85), Vector3(size.x, 0.06, minf(0.9, size.z * 0.3)), _m.wood, 1.0, false,
						0.0, 0, THIN_CELL)
			else:
				for xs in [-hx, hx]:
					_b.box(Vector3(base.x + xs * 0.85, y + 0.1, base.z), Vector3(minf(0.9, size.x * 0.3), 0.06, size.z), _m.wood, 1.0, false,
						0.0, 0, THIN_CELL)
	_b.collision_box(Transform3D(Basis(), Vector3(base.x, base.y + size.y * 0.5, base.z)), Vector3(size.x, size.y, size.z))


## Куча отёсанных блоков: нижний ряд, на нём поменьше, сверху один.
func _stone_pile(center: Vector3, size: float, seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var counts := [5, 3, 1]
	var y := _ground_y(center.z) - 0.05
	var radius := size * 0.4
	for layer in counts.size():
		var lowest := INF
		for k in counts[layer]:
			var a := rng.randf() * TAU
			var r := rng.randf() * radius
			var s := Vector3(rng.randf_range(0.7, 1.4), rng.randf_range(0.45, 0.8), rng.randf_range(0.6, 1.1)) * (size / 3.0)
			var p := center + Vector3(cos(a) * r, 0.0, sin(a) * r)
			p.y = y
			_b.box(p, s, _m.ashlar, 2.0, true, rng.randf() * PI)
			lowest = minf(lowest, s.y)
		y += lowest - 0.08
		radius *= 0.5


## ─── Антония и ворота ────────────────────────────────────────────────────────
func _build_antonia() -> void:
	var a: Dictionary = D.ANTONIA
	var x0 := WorldCoords.gx(a.x_from)
	var x1 := WorldCoords.gx(a.x_to)
	var z_s := WorldCoords.gz(a.y_from)
	var z_n := WorldCoords.gz(a.y_to)
	var sy := _ground_y(z_s)
	var rock_top: float = sy + a.rock
	_rock_top = rock_top
	_rock_rect = Rect2(x0, z_n, x1 - x0, z_s - z_n)
	_skyline_boxes.append(AABB(Vector3(x0, sy - 2.0, z_n), Vector3(x1 - x0, rock_top + a.low_wall - sy + 2.0, z_s - z_n)))
	_skyline_boxes.append(AABB(Vector3(x0 + a.inset, rock_top, z_n + a.inset),
		Vector3(x1 - x0 - a.inset * 2.0, a.building, z_s - z_n - a.inset * 2.0)))
	# Скала: коробка — коллизия и невидимые с уровня грани (север, восток); западная и южная грани — неровный меш
	# (рваный известняк внизу, остатки облицовки сверху — scripts/antonia_rock.gd)
	_b.box_between(Vector3(x0, sy - 2.0, z_s), Vector3(x1, rock_top, z_n), _m.slab, 4.0, true,
		PsxMesh.FACE_BOTTOM | PsxMesh.FACE_TOP | PsxMesh.FACE_WEST | PsxMesh.FACE_SOUTH, 2.0)
	var g0: Dictionary = D.ANTONIA_GATE
	var zg0 := WorldCoords.gz(g0.y)
	var rk := AntoniaRock.new(int(a.rock_seed))
	# Западная грань — с юга на север; у стены с воротами — щель (вровень), вдоль тропы — почти вровень
	var u_wall := z_s - zg0
	var ht0: float = g0.thickness * 0.5
	# Тропа прорыва идёт вдоль скалы до её северного угла
	var u_trail_end: float = z_s - z_n if Breakout.enabled() else u_wall + ht0 + float(g0.trail) + 1.0
	rk.face(Vector3(x0, sy - 2.0, z_s), Vector3.FORWARD, Vector3.LEFT, z_s - z_n, sy - 2.0, sy, rock_top,
		[[u_wall - ht0 - 1.2, u_wall + ht0 + 0.5, 0.05], [u_wall + ht0 + 0.5, u_trail_end, 0.05 if Breakout.enabled() else 0.3]])
	# Южная грань — с востока на запад (видна над крышами квартала)
	rk.face(Vector3(x1, sy - 2.0, z_s), Vector3.LEFT, Vector3.BACK, x1 - x0, sy - 2.0, sy, rock_top)
	var rm: Array = rk.commit()
	_b.mesh_with_trimesh(rm[0], Transform3D(), _m.rock, false)
	if rm[1]:
		_b.add_mesh(rm[1], Transform3D(), _m.slab)
	# Низкая стенка по краю скалы
	var lw: float = a.low_wall
	_b.box_between(Vector3(x0, rock_top, z_s - 0.4), Vector3(x1, rock_top + lw, z_s), _m.ashlar, 4.0, false, PsxMesh.FACE_BOTTOM)
	_b.box_between(Vector3(x0, rock_top, z_n), Vector3(x0 + 0.4, rock_top + lw, z_s - 0.4), _m.ashlar, 4.0, false, PsxMesh.FACE_BOTTOM)
	# Верх крепости отдельным слоем для финального ракурса из-за скалы.
	var previous_layer := _b.layer
	_b.layer = DemoEnd.FORTRESS_LAYER
	var ins: float = a.inset
	_b.box_between(Vector3(x0 + ins, rock_top, z_s - ins), Vector3(x1 - ins, rock_top + a.building, z_n + ins),
		_m.ashlar, 4.0, false, PsxMesh.FACE_BOTTOM | PsxMesh.FACE_TOP, 2.0)
	_merlons(Vector3(x0 + ins, 0.0, z_s - ins), Vector3(x1 - ins, 0.0, z_s - ins), rock_top + a.building)
	_merlons(Vector3(x0 + ins, 0.0, z_n + ins), Vector3(x0 + ins, 0.0, z_s - ins), rock_top + a.building)
	# Башни по углам: ЮЗ, СЗ, СВ, ЮВ
	var ts: float = a.tower_size
	var corners := [Vector2(x0 + 0.5, z_s - 0.5), Vector2(x0 + 0.5, z_n + 0.5 + ts), Vector2(x1 - 0.5 - ts, z_n + 0.5 + ts),
		Vector2(x1 - 0.5 - ts, z_s - 0.5)]
	for i in 4:
		var c: Vector2 = corners[i]
		var th: float = rock_top + a.towers[i]
		_skyline_boxes.append(AABB(Vector3(c.x, rock_top, c.y - ts), Vector3(ts, th - rock_top, ts)))
		_b.box_between(Vector3(c.x, rock_top - 0.2, c.y - ts), Vector3(c.x + ts, th, c.y), _m.ashlar, 4.0, false,
			PsxMesh.FACE_BOTTOM | PsxMesh.FACE_TOP, 2.0)
		_merlons(Vector3(c.x, 0.0, c.y), Vector3(c.x + ts, 0.0, c.y), th)
		_merlons(Vector3(c.x, 0.0, c.y - ts), Vector3(c.x, 0.0, c.y), th)
		_merlons(Vector3(c.x + ts, 0.0, c.y - ts), Vector3(c.x + ts, 0.0, c.y), th)
		_merlons(Vector3(c.x, 0.0, c.y - ts), Vector3(c.x + ts, 0.0, c.y - ts), th)
		if i == a.beacon_tower:
			_beacon(Vector3(c.x + a.beacon_offset.x, th, c.y - a.beacon_offset.y))

	_b.layer = previous_layer
	# Стена поперёк улицы с воротами
	var g: Dictionary = D.ANTONIA_GATE
	var zg := WorldCoords.gz(g.y)
	var gy := _ground_y(zg) - 0.2
	var ht: float = g.thickness * 0.5
	var gx := WorldCoords.gx(g.x)
	var pier := 2.5
	var gw: float = g.span + pier * 2.0
	var gate := PsxMesh.arch_block(gw, g.height, g.thickness, g.span, g.spring, 4.0, _b.cell)
	# Стена оторвана от скалы землетрясением: восточный конец — за gap м до скалы, последние broken м обломаны ниже
	var wall_end: float = x0 - float(g.gap)
	var broken_x: float = wall_end - float(g.broken)
	_skyline_boxes.append(AABB(Vector3(WorldCoords.gx(g.x_west), gy, zg - ht), Vector3(broken_x - WorldCoords.gx(g.x_west), g.height, ht * 2.0)))
	_skyline_boxes.append(AABB(Vector3(broken_x, gy, zg - ht), Vector3(wall_end - broken_x, g.broken_height, ht * 2.0)))
	_b.mesh_with_trimesh(gate, Transform3D(Basis(), Vector3(gx, gy, zg)), _m.ashlar)
	_b.box_between(Vector3(WorldCoords.gx(g.x_west), gy, zg + ht), Vector3(gx - gw * 0.5, gy + g.height, zg - ht), _m.ashlar, 4.0, true)
	_b.box_between(Vector3(gx + gw * 0.5, gy, zg + ht), Vector3(broken_x, gy + g.height, zg - ht), _m.ashlar, 4.0, true)
	_b.box_between(Vector3(broken_x, gy, zg + ht), Vector3(wall_end, gy + float(g.broken_height), zg - ht), _m.ashlar, 4.0, true)
	# Обломанный край: уступами вниз, торчащие блоки
	for i in 4:
		var bx := broken_x + 0.1 + i * 0.32
		var top_y := gy + float(g.broken_height) + (2.6 - i * 0.8)
		_b.box_between(Vector3(bx, gy + float(g.broken_height) - 0.2, zg + ht - 0.2 - 0.15 * (i % 2)),
			Vector3(bx + 0.45, top_y, zg - ht + 0.25 + 0.2 * (i % 2)), _m.ashlar, 2.0, false)
	_merlons(Vector3(WorldCoords.gx(g.x_west), 0.0, zg + ht - 0.3), Vector3(broken_x, 0.0, zg + ht - 0.3), gy + g.height)
	_build_gap_trail(g, x0, zg, gy, ht, wall_end)
	# Створки — сразу за проёмом, закрыты
	var door_h: float = g.spring + g.span * 0.5 + 0.3
	var leaf: float = g.span * 0.5 + 0.25
	for side in [-1.0, 1.0]:
		var xa: float = gx + side * 0.015
		var xb: float = gx + side * leaf
		_b.box_between(Vector3(minf(xa, xb), gy, zg - ht - 0.25), Vector3(maxf(xa, xb), gy + door_h, zg - ht),
			_m.gate, 2.25, true)
	_gate_point = Vector3(gx, gy + 0.2, zg - ht)
	# Перед воротами — триггер «конец демо»: подошёл к створкам вплотную
	var area := Area3D.new()
	area.name = "LevelExit"
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(g.span + 2.0, 3.0, g.trigger_depth)
	area.add_child(shape)
	area.position = Vector3(gx, gy + 1.5, zg + ht + g.trigger_depth * 0.5)
	area.body_entered.connect(_on_exit_body_entered)
	add_child(area)


## Щель между стеной и скалой (землетрясение) и тропа из неё на север вдоль подножия скалы — путь уровня 2.
## Тропа: ступени в камне, слегка вверх; с запада — каменистый откос. Щель завалена (набор gap_barricade ставит
## расстановщик, _build_props), за завалом — отсвет огня и тихий треск (огонь там, куда ведёт тропа).
## Отсвет огня лагеря по краю скалы над щелью: сколько пятен, радиус, м, сила.
const ROCK_EDGE_GLOWS := 6
const ROCK_EDGE_GLOW_R := 6.0
const ROCK_EDGE_GLOW_I := 0.45


func _build_gap_trail(g: Dictionary, rock_x: float, zg: float, gy: float, ht: float, wall_end: float) -> void:
	var w: float = g.trail_width
	var length: float = g.trail
	var steps := maxi(int(length / float(g.steps)), 1)
	var rise: float = g.trail_rise
	var z0 := zg - ht
	for i in steps:
		var za := z0 - length * i / steps
		var zb := z0 - length * (i + 1) / steps
		var y := gy + 0.2 + rise * (i + 1) / steps
		_b.box_between(Vector3(rock_x - w - 0.2, gy - 1.0, za + 0.02), Vector3(rock_x + 0.4, y, zb), _m.paving_dark, 2.0, true)
	# Откос с запада: каменистый, выше тропы (тропа видна только из щели)
	# В полной игре его строит BreakoutTrail: там по тропе бегут, стене нельзя выступать
	if not Breakout.enabled():
		var bank := AntoniaRock.new(int(D.ANTONIA.rock_seed) + 5)
		bank.face(Vector3(rock_x - w, gy - 1.0, z0 - length - 1.0), Vector3.BACK, Vector3.RIGHT, length + 1.0, gy - 1.0,
			gy + 0.4, gy + rise + 3.2, [], 1.0)
		var bm: Array = bank.commit()
		_b.mesh_with_trimesh(bm[0], Transform3D(), _m.rock, false)
	# Невидимая стена в щели — завал в рост, не пройти (видимое — набор gap_barricade); ставится после предметов
	# (_build_props), иначе расстановщик принял бы её за стену и не поставил завал
	var gap_w := rock_x - wall_end
	_gap_block = AABB(Vector3(wall_end - 0.2, gy, zg - ht), Vector3(gap_w + 0.4, 3.0, ht * 2.0))
	_gap_at = Vector3(wall_end + gap_w * 0.5, gy + 0.2, zg + ht - 0.6)
	# За завалом — отсвет огня над тропой и тихий треск
	if Breakout.enabled():
		# Тропа проходимая: огонь — настоящая жаровня (BREAKOUT.fires), дальше — ущелье
		_trail = BreakoutTrail.new(D.BREAKOUT, Vector3(rock_x - w * 0.5, gy + 0.2, z0), length, rise, steps)
		_trail.build(_b, _m)
	else:
		var fire := Vector3(rock_x - w * 0.5, gy + rise * 0.5 + 1.2, z0 - length * 0.55)
		_gap_fire = fire
		_glows.add(fire, 1.6, Glows.Kind.NEAR, Glows.FIRE, 0.9)
		_glows.add(fire + Vector3(0.0, 1.5, 2.0), 4.0, Glows.Kind.FAR, Color(0.9, 0.42, 0.15), 0.55)
	# Отсвет огня лагеря по верхнему краю скалы над щелью и тропой: слабые тёплые пятна в полосе между краем и стеной здания, низом ниже
	# края — рваный силуэт скалы читается на чёрном небе (тепла в запечённый свет не дают)
	for i in ROCK_EDGE_GLOWS:
		var t := float(i) / (ROCK_EDGE_GLOWS - 1)
		var at := Vector3(rock_x + 0.9 + 0.4 * sin(i * 2.1), _rock_top + 0.4 + 0.8 * sin(i * 1.3), z0 + 2.0 - (length + 6.0) * t)
		_glows.add(at, ROCK_EDGE_GLOW_R * (0.8 + 0.4 * absf(sin(i * 0.7))), Glows.Kind.FAR, Color(0.85, 0.38, 0.14),
			ROCK_EDGE_GLOW_I, false)


## Жаровни площади у ворот Антонии греют подножие скалы дальше, чем мостовую: те же пятна жаровен (WARM_FAR) не
## дальше WARM_ROCK м от скалы — ещё раз, с радиусом WARM_ROCK и только для материала скалы (без OmniLight).
func _rock_warm_spots(spots: Array) -> Array:
	var out := []
	for sp: Array in spots:
		if sp.size() > 3 or not is_equal_approx(float(sp[1]), VertexLight.WARM_FAR):
			continue
		var p: Vector3 = sp[0]
		if p.y > _rock_top - 6.0:
			continue
		var q := Vector2(clampf(p.x, _rock_rect.position.x, _rock_rect.end.x), clampf(p.z, _rock_rect.position.y, _rock_rect.end.y))
		if q.distance_to(Vector2(p.x, p.z)) < VertexLight.WARM_ROCK * 0.9:
			out.append([p, VertexLight.WARM_ROCK, float(sp[2]) * VertexLight.WARM_ROCK_K, _m.rock])
	return out


## Маяк — сигнальный огонь на башне Антонии: железная корзина с огнём и большое мерцающее пятно,
## видное сквозь туман через весь уровень (огоньки FAR). Это цель уровня.
func _beacon(base: Vector3) -> void:
	_b.box(base, Vector3(1.2, 0.5, 1.2), _m.ashlar, 2.0, false)
	# Жаровня маяка — через расстановщик (data/props.gd: brazier), когда он появится (_build_props)
	_beacon_at = base + Vector3.UP * 0.5
	var fire := base + Vector3.UP * 2.3
	_beacon_glows.add(fire, 1.3, Glows.Kind.FAR, Glows.FIRE, 2.2)
	_beacon_glows.add(fire + Vector3.UP * 0.8, 4.5, Glows.Kind.FAR, Glows.FIRE, 1.2)
	_beacon_glows.add(fire + Vector3.UP * 2.0, 11.0, Glows.Kind.FAR, Color(0.9, 0.4, 0.15), 0.7)


## Только один близкий огонь помимо лампы может занимать кубическую карту теней.
## Запас в 0,7 м не даёт переключать тени при каждом шаге между двумя жаровнями.
func _update_fire_shadow() -> void:
	var cam := get_viewport().get_camera_3d()
	var chosen: OmniLight3D = null
	var best := INF
	if fire_shadows and not _is_day and cam:
		for fire in _fires:
			if not is_instance_valid(fire) or not fire.is_visible_in_tree():
				continue
			var distance := cam.global_position.distance_to(fire.global_position)
			var score := distance - (0.7 if fire == _shadow_fire else 0.0)
			if distance < 8.0 and score < best:
				best = score
				chosen = fire
	if chosen == _shadow_fire:
		return
	if is_instance_valid(_shadow_fire):
		_shadow_fire.shadow_enabled = false
	_shadow_fire = chosen
	if chosen:
		chosen.omni_shadow_mode = OmniLight3D.SHADOW_CUBE
		chosen.shadow_bias = 0.11
		chosen.shadow_normal_bias = 1.4
		chosen.shadow_opacity = 0.42
		chosen.shadow_enabled = true


## Настоящий свет из LIGHTS и огонь жаровен из реестра PropPlacer.fires.
func _build_lights() -> void:
	for f: Dictionary in _placer.fires:
		var fl := OmniLight3D.new()
		fl.name = "Fire_" + String(f.kind)
		fl.light_color = Color(1.0, 0.55, 0.25)
		# У ворот два огня перекрываются с тёплым пятном в вершинах.
		fl.light_energy = float(f.energy) * (0.46 if f.kind == "brazier" else 1.0)
		fl.omni_range = f.range
		fl.omni_attenuation = 1.32 if f.kind == "brazier" else 0.9
		fl.shadow_enabled = false
		fl.position = f.light
		fl.set_script(preload("res://scripts/flicker_light.gd"))
		add_child(fl)
		fl.add_to_group("exposing_fires")
		_fires.append(fl)
	for e in D.LIGHTS:
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.55, 0.25)
		light.light_energy = e[3]
		light.omni_range = e[4]
		light.omni_attenuation = 0.9
		light.shadow_enabled = false
		light.position = _quarter.cell_center(e[0], e[1]) + Vector3.UP * float(e[2])
		light.set_script(preload("res://scripts/flicker_light.gd"))
		add_child(light)
		_fires.append(light)


## Зубцы по отрезку a → b (по XZ) на высоте y: 0,8 м зубец, 0,8 м промежуток.
func _merlons(a: Vector3, b: Vector3, y: float) -> void:
	var d := Vector3(b.x - a.x, 0.0, b.z - a.z)
	var length := d.length()
	var n := floori(length / 1.6)
	if n < 1:
		return
	var yaw := atan2(-d.z, d.x)
	for i in n:
		var p := a + d * ((i + 0.5) / n)
		_b.box(Vector3(p.x, y, p.z), Vector3(0.8, 1.2, 0.5), _m.ashlar, 4.0, false, yaw, PsxMesh.FACE_BOTTOM)


## ─── Невидимые границы ───────────────────────────────────────────────────────
func _build_bounds() -> void:
	# Невидимые стены не заслоняют запечённый свет
	_b.occlude = false
	for e in D.BOUNDS:
		var a := WorldCoords.point(e[0], e[1])
		var b := WorldCoords.point(e[2], e[3])
		var d := b - a
		var center := (a + b) * 0.5
		center.y = _ground_y(center.z) + 10.0
		_b.collision_box(Transform3D(Basis(Vector3.UP, atan2(-d.z, d.x)), center), Vector3(d.length() + 1.0, 40.0, 1.0))
	_b.occlude = true


func _place_player() -> void:
	var z := WorldCoords.gz(D.SPAWN.y)
	_player.position = Vector3(WorldCoords.gx(D.SPAWN.x), _ground_y(z) + 0.05, z)
	_player.rotation.y = deg_to_rad(D.SPAWN_YAW)


func _on_exit_body_entered(body: Node3D) -> void:
	if _finished or not body is Player or Awaken.busy or Cutscenes.playing:
		return
	_finished = true
	level_finished.emit()
	# Конец демо (этап 5б): только звук из-за скалы, потом чернота и титр
	var end := DemoEnd.new()
	end.name = "DemoEnd"
	add_child(end)
	var g: Dictionary = D.ANTONIA_GATE
	var zg := WorldCoords.gz(g.y)
	end.run(self, _player, _gate_point, _gate_point + g.sound_offset, _saints, _skyline_boxes, _gap_at, _breakout)
