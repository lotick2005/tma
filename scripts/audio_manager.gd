extends Node
## Звук игры (autoload AudioManager). CLAUDE.md §5.
##
##  • Реестр звуков по именам — data/sounds.gd: у каждого либо файл из audio/, либо процедурная заглушка
##    (SoundSynth). Заглушки генерируются в фоне по одной за кадр, пока висит «Кликни, чтобы начать»
##    (сначала нужные во тьме); если звук понадобился раньше — генерируется сразу.
##  • play_3d() — разовый 3D-звук в точке; add_emitter() — постоянный источник (хор, птицы…).
##  • set_layer() / clear_layer() — слои фона (не 3D) с плавным фейдом; set_ambience_muted() — заглушить фон.
##  • Громкость шин: set_bus_volume() / get_bus_volume().
##  • Окклюзия: раз в OCCLUSION_INTERVAL с луч от слушателя к каждому 3D-источнику; за стеной — тише и глуше.
##  • Ложные тревоги: раз в 40–120 с где-то в переулке вне поля зрения (параметры — FALSE_ALARMS в data/sounds.gd).
##  • Всё звучит только после клика на «Кликни, чтобы начать» (unlock()): браузер иначе молчит.
## Отладка (tma/debug/keys): 2 — заглушить фон / вернуть, 3 — angel_chord рядом с игроком.

## Изменилось «показать звуковые зоны и источники» (для зон эха уровня).
signal debug_visible_changed(on: bool)
## Переключили «Новые звуки»: кто держит поток у себя (HeroAudio — сердце), берёт его заново.
signal new_sounds_changed(on: bool)

const REG := preload("res://data/sounds.gd")
## Шины (CLAUDE.md §5). Шины эха — Reverb_*, на них звук попадает через зоны (SoundZones).
const BUSES := ["Master", "Ambience", "SFX", "Voices", "Angel", "Music", "World"]
## Голоса святых: ближние CROWD_CLEAR звучат как есть, следующие — тише на CROWD_DB (микс 21.12: хор не забивает всё).
const CROWD_VOICES := ["saint_chant_01", "saint_chant_02", "saint_chant_03", "saint_mumble", "saint_drone"]
const CROWD_CLEAR := 3
const CROWD_DB := [-3.0, -6.0]
## Как часто проверять стены между слушателем и источниками, с.
const OCCLUSION_INTERVAL := 0.15
## Слой физики стен (геометрия уровня).
const WALL_MASK := 1
## За сколько секунд фон гаснет / возвращается по «заглушить фон».
const MUTE_FADE := 1.5
## Угроза, при которой фон начинает уходить, и при которой он уже в тишине.
const THREAT_DUCK_FROM := 0.1
const THREAT_DUCK_TO := 0.7
## Сколько копий одного разового звука может звучать сразу (3D и не из точки): лишние не запускаются.
## Толпа из 46 человек шагает одним и тем же step_stone_run — без предела это каша и перегруз.
const MAX_SAME_3D := 3
const MAX_SAME_2D := 2
## play_2d с "rise": стартует на столько дБ тише и нарастает до полной громкости.
const RISE_FROM_DB := 30.0
## Срез фильтра открытой шины, Гц (unmuffle_bus).
const UNMUFFLED_HZ := 20000.0

## Звук разрешён (был клик).
var unlocked := false
## Откуда брать поверхность под ногами: Callable(pos: Vector3) -> "stone" / "earth" / "wood". Задаёт уровень.
var surface_provider := Callable()
## Точки для ложных тревог: "alley" / "door" → PackedVector3Array. Задаёт уровень.
var false_alarm_points := {}
## Ложные тревоги включены (во тьме — да, днём — нет).
var false_alarms_enabled := false
## Показывать отладочные зоны и источники.
var debug_visible := false
## Новые звуки (панель 0, «Звук»): записи шестого набора — поля "new" и "was" реестра. Выключено — как раньше (кнопка «Звуки: новые / старые»).
var new_sounds := true
## Разные поверхности под ногами (земля, дерево). Пока выключено: записаны только шаги по камню,
## surface_at() везде отдаёт "stone"; код поверхностей (surface_provider) оставлен на потом.
var surfaces_enabled := false

## Готовые потоки: имя → Array[AudioStream] (варианты).
var _streams := {}
## Записи реестра с учётом "new" (entry): имя → Dictionary.
var _entries := {}
## Очередь заглушек на фоновую генерацию.
var _pending: Array[String] = []
var _layers := {}
## Последний сыгранный вариант каждого звука (чтобы не повторять подряд).
var _last_variant := {}
var _emitters: Array[SoundEmitter] = []
## Сколько копий каждого разового звука звучит сейчас: имя → число (3D и 2D отдельно).
var _playing_3d := {}
var _playing_2d := {}
var _occlusion_timer := 0.0
var _occlusion_index := 0
## Громкость шин, выставленная игроком / панелью, дБ.
var _user_db := {}
var _unmuffle_token := {}
## Заглушка фона: 1 — звучит, 0 — тишина (плавно).
var _ambience_on := 1.0
var _ambience_on_target := 1.0
## Приглушение фона, дБ (конец демо: звуки из-за скалы поверх фона) и куда оно идёт, дБ/с.
var _ambience_duck := 0.0
var _ambience_duck_target := 0.0
var _ambience_duck_rate := 10.0
var _alarm_timer := 0.0
var _debug_keys := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_debug_keys = ProjectSettings.get_setting_with_override("tma/debug/keys")
	for bus in BUSES:
		var i := AudioServer.get_bus_index(bus)
		if i < 0:
			push_error("AudioManager: нет шины %s — проверь default_bus_layout.tres" % bus)
		else:
			_user_db[bus] = AudioServer.get_bus_volume_db(i)
	# Сначала то, что нужно сразу после клика во тьме (герой, ложные тревоги), потом остальное
	for sound_name in REG.SOUNDS:
		if REG.SOUNDS[sound_name].has("synth") and not REG.SOUNDS[sound_name].has("new"):
			_pending.append(sound_name)
	var first := func(n: String) -> int: return 0 if n.begins_with("breath") or n.begins_with("step") or n == "heartbeat" \
		else (1 if n.begins_with("alarm") or n == "whisper" else 2)
	_pending.sort_custom(func(a: String, b: String) -> bool: return first.call(a) < first.call(b))
	_reset_alarm_timer()


## Первый клик игрока: браузер разрешил звук. Вызывает экран «Кликни, чтобы начать».
func unlock() -> void:
	if unlocked:
		return
	unlocked = true
	for layer_id in _layers:
		var layer: AmbienceLayer = _layers[layer_id]
		if is_instance_valid(layer) and layer.get_child_count() == 0:
			_start_layer(layer)
	for e in _emitters:
		if is_instance_valid(e):
			e.resume()


# ─── Реестр ──────────────────────────────────────────────────────────────────

func has_sound(sound_name: String) -> bool:
	return REG.SOUNDS.has(sound_name)


## Запись реестра; включены «Новые звуки» — поверх неё поля "new".
func entry(sound_name: String) -> Dictionary:
	if not _entries.has(sound_name):
		var e: Dictionary = REG.SOUNDS.get(sound_name, {})
		if new_sounds and e.has("new"):
			e = e.merged(e.new, true)
		_entries[sound_name] = e
	return _entries[sound_name]


## Включить / выключить записи шестого набора (сравнить на слух, не выходя из игры).
func set_new_sounds(on: bool) -> void:
	if on == new_sounds:
		return
	new_sounds = on
	_entries.clear()
	for n in REG.SOUNDS:
		if REG.SOUNDS[n].has("new"):
			_streams.erase(n)
			_last_variant.erase(n)
	# Постоянные источники держат поток у себя (хор ангела)
	for em in _emitters:
		if is_instance_valid(em) and not em.one_shot and REG.SOUNDS.get(em.sound_name, {}).has("new"):
			em.set_stream(get_stream(em.sound_name))
			em.resume()
	new_sounds_changed.emit(on)


## Звука раньше не было, а «Новые звуки» выключены: что играло на этом месте — [имя, opts] ("" — тишина).
func _resolve(sound_name: String, opts: Dictionary) -> Array:
	var was: Variant = REG.SOUNDS.get(sound_name, {}).get("was")
	if new_sounds or was == null:
		return [sound_name, opts]
	if (was as Array).is_empty():
		return ["", opts]
	return [was[0], opts.merged(was[1], true)]


## Поток звука: случайный вариант, не повторяя предыдущий подряд.
func get_stream(sound_name: String) -> AudioStream:
	var list := _variants(sound_name)
	if list.is_empty():
		return null
	var i := randi() % list.size()
	var last: int = _last_variant.get(sound_name, -1)
	if list.size() > 1 and i == last:
		i = (i + 1 + randi() % (list.size() - 1)) % list.size()
	_last_variant[sound_name] = i
	return list[i]


func _variants(sound_name: String) -> Array:
	if _streams.has(sound_name):
		return _streams[sound_name]
	var e := entry(sound_name)
	if e.is_empty():
		push_error("AudioManager: нет звука «%s» в data/sounds.gd" % sound_name)
		_streams[sound_name] = []
		return []
	var list := []
	if e.has("file"):
		var files: Array = e.file if e.file is Array else [e.file]
		for path in files:
			var s := load(path) as AudioStream
			if s == null:
				push_error("AudioManager: не загрузился %s" % path)
				continue
			if e.get("loop", false):
				if s is AudioStreamOggVorbis:
					(s as AudioStreamOggVorbis).loop = true
				elif s is AudioStreamWAV:
					(s as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
					(s as AudioStreamWAV).loop_end = int((s as AudioStreamWAV).get_length() * (s as AudioStreamWAV).mix_rate)
			list.append(s)
	else:
		for v in int(e.get("variants", 1)):
			var w := SoundSynth.make(e.synth, v)
			if w:
				list.append(w)
	_streams[sound_name] = list
	_pending.erase(sound_name)
	return list


func _process(delta: float) -> void:
	# Фоновая генерация заглушек: по одной за кадр, пока ждём клика (потом — только по требованию,
	# чтобы не дёргать кадры во время игры)
	if not _pending.is_empty() and not unlocked:
		_variants(_pending[0])
	_update_buses(delta)
	_occlusion_timer -= delta
	if _occlusion_timer <= 0.0:
		_occlusion_timer = OCCLUSION_INTERVAL
		_update_occlusion()
	if unlocked and false_alarms_enabled and not get_tree().paused:
		_alarm_timer -= delta
		if _alarm_timer <= 0.0:
			_reset_alarm_timer()
			trigger_false_alarm()


func _unhandled_input(event: InputEvent) -> void:
	if not _debug_keys:
		return
	if event.is_action_pressed("debug_2"):
		set_ambience_muted(not is_ambience_muted())
	elif event.is_action_pressed("debug_3"):
		var cam := get_viewport().get_camera_3d()
		if cam:
			var forward := -cam.global_transform.basis.z
			play_3d("angel_chord", cam.global_position + forward * 2.5 + Vector3.UP * 0.5)


# ─── 3D-звуки ────────────────────────────────────────────────────────────────

## Разовый 3D-звук в точке мира. Вернёт источник (или null, если звука нет или ещё не было клика).
## opts: "db" — добавка громкости, "occlude" — проверять стены (по умолчанию да), "reverb" — эхо зон (да),
## "reverb_gain" — доля звука в эхо (1 — полностью), "pitch" — своя высота (иначе случайный разброс из реестра).
## Разброс громкости ±"db_rand" дБ — из реестра.
func play_3d(sound_name: String, pos: Vector3, opts := {}) -> SoundEmitter:
	var r := _resolve(sound_name, opts)
	sound_name = r[0]
	opts = r[1]
	if sound_name == "" or not unlocked or int(_playing_3d.get(sound_name, 0)) >= MAX_SAME_3D:
		return null
	var stream := get_stream(sound_name)
	if stream == null:
		return null
	var e := entry(sound_name)
	var em := _make_emitter(sound_name, e, opts)
	em.one_shot = true
	em.volume_db += randf_range(-1.0, 1.0) * float(e.get("db_rand", 0.0))
	_playing_3d[sound_name] = int(_playing_3d.get(sound_name, 0)) + 1
	em.tree_exiting.connect(func() -> void: _playing_3d[sound_name] = maxi(int(_playing_3d.get(sound_name, 1)) - 1, 0))
	_scene_root().add_child(em)
	em.global_position = pos
	# За стеной — сразу глухо: короткий звук иначе успевал отзвучать в полную силу, пока дойдёт очередь окклюзии
	if em.occlude:
		var cam := get_viewport().get_camera_3d()
		if cam and cam.global_position.distance_to(pos) <= em.hearing_range():
			em.occlusion = _obstruction(cam.get_world_3d().direct_space_state, cam.global_position, pos, _listener_exclusions())
			em.occlusion_target = em.occlusion
	# Громкость с разбросом (и окклюзией) — до первого отсчёта, а не при первой смене окклюзии
	em.apply()
	var pitch: float = opts.get("pitch", 1.0 + randf_range(-1.0, 1.0) * float(e.get("pitch", 0.0)))
	em.play_stream(stream, 0.0, pitch)
	return em


## Разовый звук не из точки (на свою шину из реестра): катсцены, интерфейс. opts: "db" — добавка громкости,
## "always" — звучит и на паузе (экран записки, журнал), "rise" — за сколько секунд нарастает от тишины до полной.
func play_2d(sound_name: String, opts := {}) -> AudioStreamPlayer:
	var r := _resolve(sound_name, opts)
	sound_name = r[0]
	opts = r[1]
	if sound_name == "" or not unlocked or int(_playing_2d.get(sound_name, 0)) >= MAX_SAME_2D:
		return null
	var stream := get_stream(sound_name)
	if stream == null:
		return null
	var e := entry(sound_name)
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.bus = e.get("bus", "SFX")
	p.volume_db = float(e.get("db", 0.0)) + float(opts.get("db", 0.0))
	if opts.get("always", false):
		p.process_mode = Node.PROCESS_MODE_ALWAYS
	p.finished.connect(p.queue_free)
	_playing_2d[sound_name] = int(_playing_2d.get(sound_name, 0)) + 1
	p.tree_exiting.connect(func() -> void: _playing_2d[sound_name] = maxi(int(_playing_2d.get(sound_name, 1)) - 1, 0))
	_scene_root().add_child(p)
	var rise := float(opts.get("rise", 0.0))
	if rise > 0.0:
		var target := p.volume_db
		p.volume_db = target - RISE_FROM_DB
		var tw := p.create_tween()
		tw.tween_property(p, "volume_db", target, rise).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	p.play()
	return p


## Постоянный 3D-источник (зацикленный звук), ребёнок узла parent в точке local_pos.
## Начнёт звучать после клика (со случайного места). set_active(false) — выключить.
func add_emitter(sound_name: String, parent: Node3D, local_pos: Vector3, opts := {}) -> SoundEmitter:
	var stream := get_stream(sound_name)
	if stream == null:
		return null
	var e := entry(sound_name)
	var em := _make_emitter(sound_name, e, opts)
	em.one_shot = false
	em.position = local_pos
	parent.add_child(em)
	em.set_stream(stream)
	em.set_active(opts.get("active", true))
	return em


## Оборвать все разовые 3D-звуки (пропуск катсцены, «тишина сразу»): крики и удары не доигрывают в новой сцене.
func stop_one_shots() -> void:
	for em in _emitters.duplicate():
		if is_instance_valid(em) and em.one_shot:
			em.queue_free()


func _make_emitter(sound_name: String, e: Dictionary, opts: Dictionary) -> SoundEmitter:
	var em := SoundEmitter.new()
	em.name = "Sound_" + sound_name
	em.sound_name = sound_name
	em.occlude = opts.get("occlude", true)
	em.volume_db = opts.get("db", 0.0)
	em.reverb_gain = opts.get("reverb_gain", e.get("reverb_gain", 1.0))
	# Фон дня (шина Ambience) — без эха: его гасит угроза и «заглушить фон», а шины эха — нет
	var reverb: bool = opts.get("reverb", e.get("bus", "SFX") != "Ambience")
	em.setup(e, reverb)
	if debug_visible:
		em.set_debug_visible(true)
	_emitters.append(em)
	em.tree_exiting.connect(func() -> void: _emitters.erase(em))
	return em


func _scene_root() -> Node:
	var scene := get_tree().current_scene
	return scene if scene else get_tree().root


## Есть ли стена между слушателем и источниками — по кругу, все за один проход (их немного).
func _update_occlusion() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or _emitters.is_empty():
		return
	var space := cam.get_world_3d().direct_space_state
	var from := cam.global_position
	var exclude := _listener_exclusions()
	_update_crowd(from)
	for em in _emitters:
		if not is_instance_valid(em) or not em.occlude or not em.is_inside_tree():
			continue
		var to := em.global_position
		if from.distance_to(to) > em.hearing_range():
			continue
		em.occlusion_target = _obstruction(space, from, to, exclude)


## Голоса святых по расстоянию: два ближних — как есть, третий тише, остальные ещё тише.
## Так ближний святой всегда читается, а дальние не сливаются в сплошной хор.
func _update_crowd(from: Vector3) -> void:
	var voices: Array[SoundEmitter] = []
	for em in _emitters:
		if is_instance_valid(em) and em.is_inside_tree() and em.sound_name in CROWD_VOICES:
			voices.append(em)
	voices.sort_custom(func(a: SoundEmitter, b: SoundEmitter) -> bool:
		return a.global_position.distance_squared_to(from) < b.global_position.distance_squared_to(from))
	# У одного святого бывает два слоя (напев и низкая нота в погоне) — считаем по святым, а не по плеерам
	var owners: Array[Node] = []
	for em in voices:
		var who := em.get_parent()
		if not who in owners:
			owners.append(who)
		var rank := owners.find(who)
		var target: float = 0.0 if rank < CROWD_CLEAR else CROWD_DB[mini(rank - CROWD_CLEAR, CROWD_DB.size() - 1)]
		if not is_equal_approx(em.crowd_db, target):
			em.crowd_db = move_toward(em.crowd_db, target, 1.0)
			em.apply()


func _listener_exclusions() -> Array[RID]:
	var exclude: Array[RID] = []
	for p in get_tree().get_nodes_in_group("player"):
		if p is CollisionObject3D:
			exclude.append((p as CollisionObject3D).get_rid())
	return exclude


# Стены квартала могут быть частями одного тела. Обратный луч даёт
# дальнюю границу, даже если у двух стен совпадает RID.
func _obstruction(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3, exclude: Array[RID]) -> float:
	var near_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,WALL_MASK,exclude))
	if near_hit.is_empty():
		return 0.0
	var far_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(b,a,WALL_MASK,exclude))
	if not far_hit.is_empty():
		var span: Vector3 = far_hit.position - near_hit.position
		# Учитываем угол луча к метровой стене.
		if absf(span.dot(near_hit.normal)) > 1.45 or absf(span.dot(far_hit.normal)) > 1.45:
			return 2.0
	return 1.0


## Слышно ли напрямую (без стены) точку pos — для ложных тревог.
func _line_clear(from: Vector3, to: Vector3) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return true
	var exclude := _listener_exclusions()
	var q := PhysicsRayQueryParameters3D.create(from, to, WALL_MASK, exclude)
	return cam.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


# ─── Слои фона ───────────────────────────────────────────────────────────────

## Слой фона layer_id (например, "bg"): плавно сменить звук на sound_name. Тот же звук — ничего не делает.
func set_layer(layer_id: String, sound_name: String, fade := 3.0) -> void:
	var old: AmbienceLayer = _layers.get(layer_id)
	if is_instance_valid(old):
		if old.sound_name == sound_name:
			return
		old.stop(fade)
	var layer := AmbienceLayer.new()
	layer.name = "Layer_%s_%s" % [layer_id, sound_name]
	layer.sound_name = sound_name
	layer.base_db = entry(sound_name).get("db", 0.0)
	layer.set_meta("fade", fade)
	add_child(layer)
	_layers[layer_id] = layer
	if unlocked:
		_start_layer(layer)


func clear_layer(layer_id: String, fade := 3.0) -> void:
	var old: AmbienceLayer = _layers.get(layer_id)
	if is_instance_valid(old):
		old.stop(fade)
	_layers.erase(layer_id)


func _start_layer(layer: AmbienceLayer) -> void:
	var stream := get_stream(layer.sound_name)
	if stream:
		layer.start(stream, entry(layer.sound_name).get("bus", "Ambience"), float(layer.get_meta("fade", 3.0)))


## Заглушить фон (шина Ambience) плавно или вернуть. Перед ангелом гаснет весь фон (CLAUDE.md §5).
func set_ambience_muted(muted: bool) -> void:
	_ambience_on_target = 0.0 if muted else 1.0


func is_ambience_muted() -> bool:
	return _ambience_on_target == 0.0


# ─── Шины ────────────────────────────────────────────────────────────────────

## «Как сквозь вату»: на шину bus ставится ФНЧ со срезом cutoff (Гц) — только во время игры, раскладка шин
## (default_bus_layout.tres) не меняется. on = false — убрать. Вступление: чернота после удара.
func set_bus_muffled(bus: String, on: bool, cutoff := 450.0) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i < 0:
		return
	for k in range(AudioServer.get_bus_effect_count(i) - 1, -1, -1):
		if AudioServer.get_bus_effect(i, k).has_meta("muffle"):
			AudioServer.remove_bus_effect(i, k)
	if on:
		var lp := AudioEffectLowPassFilter.new()
		lp.cutoff_hz = cutoff
		lp.db = AudioEffectFilter.FILTER_24DB
		lp.set_meta("muffle", true)
		AudioServer.add_bus_effect(i, lp)


## Снять приглушение с шины не разом, а плавно: через delay секунд срез фильтра за ramp секунд растёт до открытого.
## «Очнулся»: гул и ветер возвращаются не одновременно со вдохом (CLAUDE.md §5).
func unmuffle_bus(bus: String, delay: float, ramp: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i < 0:
		return
	var token := int(_unmuffle_token.get(bus, 0)) + 1
	_unmuffle_token[bus] = token
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	if int(_unmuffle_token.get(bus, 0)) != token:
		return
	var lp: AudioEffectLowPassFilter = null
	for k in AudioServer.get_bus_effect_count(i):
		var fx := AudioServer.get_bus_effect(i, k)
		if fx.has_meta("muffle") and fx is AudioEffectLowPassFilter:
			lp = fx
	if lp == null:
		return
	var from := lp.cutoff_hz
	var t := 0.0
	while t < ramp:
		await get_tree().process_frame
		if int(_unmuffle_token.get(bus, 0)) != token or not is_instance_valid(lp):
			return
		t += get_process_delta_time()
		# Срез растёт по экспоненте: на слух ровное «открытие»
		lp.cutoff_hz = from * pow(UNMUFFLED_HZ / from, clampf(t / ramp, 0.0, 1.0))
	if int(_unmuffle_token.get(bus, 0)) == token:
		set_bus_muffled(bus, false)


## Приглушить фон на db дБ за time с (0 — вернуть).
func duck_ambience(db: float, time: float) -> void:
	_ambience_duck_target = db
	_ambience_duck_rate = absf(db - _ambience_duck) / maxf(time, 0.01)


func set_bus_volume(bus: String, db: float) -> void:
	_user_db[bus] = db
	if bus != "Ambience":
		var i := AudioServer.get_bus_index(bus)
		if i >= 0:
			AudioServer.set_bus_volume_db(i, db)


func get_bus_volume(bus: String) -> float:
	return _user_db.get(bus, 0.0)


## Шина фона = громкость игрока × «заглушить фон» × уход в тишину по угрозе.
func _update_buses(delta: float) -> void:
	_ambience_on = move_toward(_ambience_on, _ambience_on_target, delta / MUTE_FADE)
	_ambience_duck = move_toward(_ambience_duck, _ambience_duck_target, _ambience_duck_rate * delta)
	var threat: float = ThreatDirector.threat
	var duck := 1.0 - smoothstep(THREAT_DUCK_FROM, THREAT_DUCK_TO, threat)
	var k := _ambience_on * duck
	var i := AudioServer.get_bus_index("Ambience")
	if i >= 0:
		AudioServer.set_bus_volume_db(i, _user_db.get("Ambience", 0.0) + linear_to_db(maxf(k, 1e-4)) + _ambience_duck)


# ─── Поверхность и ложные тревоги ────────────────────────────────────────────

## Поверхность под ногами: "stone" — мостовая, "earth" — земля дворов и комнат, "wood" — мостки и лестницы.
func surface_at(pos: Vector3) -> String:
	if surfaces_enabled and surface_provider.is_valid():
		return surface_provider.call(pos)
	return "stone"


func _reset_alarm_timer() -> void:
	_alarm_timer = randf_range(REG.FALSE_ALARMS.interval_min, REG.FALSE_ALARMS.interval_max)


## Ложная тревога сейчас: случайный звук из списка в точке переулка вне поля зрения, не ближе distance_min.
## force — играть и при высокой угрозе (кнопка в панели). Вернёт false, если подходящей точки нет.
func trigger_false_alarm(force := false) -> bool:
	var cfg: Dictionary = REG.FALSE_ALARMS
	if not force and ThreatDirector.threat > cfg.max_threat:
		return false
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return false
	# Взвешенный случайный порядок: у кого вес больше, тот чаще первый
	var sounds := []
	for s in cfg.sounds:
		sounds.append([pow(randf(), 1.0 / float(s[2])), s])
	sounds.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var from := cam.global_position
	var forward := -cam.global_transform.basis.z
	for pair in sounds:
		var s: Array = pair[1]
		var points: PackedVector3Array = false_alarm_points.get(s[1], PackedVector3Array())
		if points.is_empty():
			continue
		for attempt in 40:
			var p := points[randi() % points.size()]
			var d := from.distance_to(p)
			if d < cfg.distance_min or d > cfg.distance_max:
				continue
			# Вне поля зрения: за спиной / сбоку или за стеной
			var in_view := forward.dot((p - from).normalized()) > 0.45
			if in_view and _line_clear(from, p):
				continue
			play_3d(s[0], p)
			return true
	return false


# ─── Отладка ─────────────────────────────────────────────────────────────────

func set_debug_visible(on: bool) -> void:
	debug_visible = on
	for e in _emitters:
		if is_instance_valid(e):
			e.set_debug_visible(on)
	for n in get_tree().get_nodes_in_group("sound_debug"):
		(n as Node3D).visible = on
	debug_visible_changed.emit(on)


## Сколько заглушек ещё не сгенерировано (для проверки).
func pending_count() -> int:
	return _pending.size()
