class_name SoundEmitter
extends Node3D
## 3D-источник звука (создаёт AudioManager: play_3d — разовый, add_emitter — постоянный).
##
## Внутри два плеера:
##  • main — сам звук на своей шине (SFX, Voices, Angel…), зоны эха его не трогают;
##  • twin — копия того же звука только для эха. Он видит зоны эха (Area3D, слой ZONE_LAYER), и в зоне
##    движок отправляет его на шину эха этой зоны (Reverb_Alley…), а вне зон — на заглушённую Reverb_None.
##    Почему так: в Godot 4 звук внутри Area3D с эхом уходит ТОЛЬКО на шину эха, своя шина пропадает.
## Окклюзия: AudioManager раз в OCCLUSION_INTERVAL с проверяет луч от слушателя; если между ними стена —
## occlusion_target = 1 или 2, и звук плавно становится тише и глуше (ФНЧ встроенного фильтра затухания).

## Слой физики, на котором лежат зоны эха (Area3D). Больше на нём ничего нет.
const ZONE_LAYER := 20
## Без стены / за стеной: срез фильтра, Гц; сила фильтра, дБ; приглушение, дБ.
const CUTOFF_CLEAR := 5000.0
const CUTOFF_OCCLUDED := 1800.0
const FILTER_DB_CLEAR := -24.0
const FILTER_DB_OCCLUDED := -18.0
const OCCLUDED_DB := -6.0
## За сколько секунд звук полностью «уходит за стену» или возвращается.
const OCCLUSION_FADE := 0.3

## Имя звука в реестре.
var sound_name := ""
## Проверять ли стены между слушателем и источником (свои шаги героя — нет).
var occlude := true
## Удалить себя, когда доиграл.
var one_shot := true
## Громкость, дБ (добавка поверх реестра).
var volume_db := 0.0
## Доля звука, идущая в эхо зоны (1 — как у звуков мира; свои шаги героя — почти сухие).
var reverb_gain := 1.0
## Приглушение в толпе голосов (AudioManager._update_crowd), дБ.
var crowd_db := 0.0
## 0 — слышно напрямую, 1 — за углом, 2 — за несколькими стенами.
var occlusion := 0.0
var occlusion_target := 0.0

var main: AudioStreamPlayer3D
var twin: AudioStreamPlayer3D
var _base_db := 0.0
var _range := 30.0
## За стеной тише на столько, дБ (реестр "occl_db", иначе OCCLUDED_DB).
var _occl_db := OCCLUDED_DB
var _active := true
var _debug_mesh: MeshInstance3D
var _fade: Tween
var _fade_keep := 0.0


func setup(entry: Dictionary, reverb: bool) -> void:
	_base_db = entry.get("db", 0.0)
	_range = entry.get("range", 30.0)
	_occl_db = entry.get("occl_db", OCCLUDED_DB)
	main = _make_player(entry, entry.get("bus", "SFX"), 0)
	if reverb:
		twin = _make_player(entry, "Reverb_None", 1 << (ZONE_LAYER - 1))
	main.finished.connect(_on_finished)
	apply()


func _make_player(entry: Dictionary, bus: String, area_mask: int) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.bus = bus
	p.area_mask = area_mask
	p.unit_size = entry.get("unit", 3.0)
	p.max_distance = _range
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
	# Явно Stream (полировка демо 3): в режиме Sample (веб по умолчанию) не работают эффекты шин, зоны эха и фильтр
	# затухания (окклюзия). В проекте и так audio/general/default_playback_type.web = Stream; здесь — на случай,
	# если настройку поменяют: вся схема источника (твин для эха, глушение за стеной) держится на Stream.
	p.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	add_child(p)
	return p


func play_stream(stream: AudioStream, from := 0.0, pitch := 1.0) -> void:
	for p in _players():
		p.stream = stream
		p.pitch_scale = pitch
		if _active:
			p.play(from)


func is_playing() -> bool:
	return main != null and main.playing


## Поток без проигрывания (постоянный источник: заиграет по set_active / resume).
func set_stream(stream: AudioStream) -> void:
	for p in _players():
		p.stream = stream


## Включить / выключить постоянный источник (например, птицы только днём). До клика только запоминает.
func set_active(on: bool) -> void:
	# Включили или выключили посреди fade_out: затухание отменяется, громкость — прежняя
	# (иначе твин доигрывал и выключал источник, который только что включили)
	if _fade and _fade.is_valid():
		_fade.kill()
		_fade = null
		volume_db = _fade_keep
		apply()
	_active = on
	if on:
		resume()
	else:
		for p in _players():
			p.stop()


## Заиграть, если включён и ещё не играет (после клика «Кликни, чтобы начать»).
func resume() -> void:
	if not _active or main == null or main.stream == null or main.playing or not AudioManager.unlocked:
		return
	# Со случайного места: несколько одинаковых источников не звучат в унисон
	var from := randf() * _length(main.stream)
	for p in _players():
		p.play(from)


## Плавно затихнуть за time секунд и выключиться (громкость потом возвращается к прежней).
func fade_out(time: float) -> void:
	if not _active:
		return
	if _fade and _fade.is_valid():
		return
	var keep := volume_db
	_fade_keep = keep
	var tw := create_tween()
	_fade = tw
	var set_db := func(db: float) -> void:
		volume_db = db
		apply()
	var done := func() -> void:
		_fade = null
		set_active(false)
		volume_db = keep
		apply()
	tw.tween_method(set_db, keep, keep - 50.0, maxf(time, 0.01)).set_ease(Tween.EASE_IN)
	tw.tween_callback(done)


## Всегда глухо, как за стеной (окклюзию больше не проверять): далёкие звуки в черноте вступления.
func set_muffled() -> void:
	occlude = false
	occlusion = 1.0
	occlusion_target = 1.0
	apply()


## Перескочить на другое место петли — оба плеера вместе (иначе эхо поёт другое место, чем сам звук).
func seek(to: float) -> void:
	for p in _players():
		if p.playing:
			p.seek(to)


func is_active() -> bool:
	return _active


## Дальность слышимости, м.
func hearing_range() -> float:
	return _range


func _length(stream: AudioStream) -> float:
	var l := stream.get_length()
	return l * 0.95 if l > 0.0 else 0.0


func _players() -> Array[AudioStreamPlayer3D]:
	var out: Array[AudioStreamPlayer3D] = []
	if main:
		out.append(main)
	if twin:
		out.append(twin)
	return out


func _process(delta: float) -> void:
	if occlusion != occlusion_target:
		occlusion = move_toward(occlusion, occlusion_target, delta / OCCLUSION_FADE)
		apply()
	if _debug_mesh:
		var mat := _debug_mesh.material_override as StandardMaterial3D
		mat.albedo_color = Color(0.2, 1.0, 0.3).lerp(Color(1.0, 0.2, 0.2), minf(occlusion, 1.0))
		_debug_mesh.visible = _active


## Пересчитать громкость и фильтр плееров (после смены volume_db, occlusion снаружи).
func apply() -> void:
	var first := minf(occlusion, 1.0)
	var deep := maxf(occlusion - 1.0, 0.0)
	var loss := absf(_occl_db) * (first + 0.8 * deep)
	var cutoff := lerpf(CUTOFF_CLEAR, CUTOFF_OCCLUDED, first) - 600.0 * deep
	var filter_db := lerpf(FILTER_DB_CLEAR, FILTER_DB_OCCLUDED, first) - 4.0 * deep
	main.volume_db = _base_db + volume_db + crowd_db - loss
	main.attenuation_filter_cutoff_hz = cutoff
	main.attenuation_filter_db = filter_db
	if twin:
		# Отражения огибают препятствие и сохраняют разборчивость согласных.
		twin.volume_db = _base_db + volume_db + crowd_db + linear_to_db(maxf(reverb_gain, 1e-4)) - loss * 0.4
		twin.attenuation_filter_cutoff_hz = lerpf(CUTOFF_CLEAR, cutoff, 0.4)
		twin.attenuation_filter_db = filter_db * 0.5


## Отладка (панель 0, «показать звуковые зоны и источники»): шарик — зелёный, если слышно напрямую, красный — за стеной.
func set_debug_visible(on: bool) -> void:
	if on and _debug_mesh == null:
		_debug_mesh = MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.15
		sphere.height = 0.3
		sphere.radial_segments = 8
		sphere.rings = 4
		_debug_mesh.mesh = sphere
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.no_depth_test = true
		_debug_mesh.material_override = mat
		_debug_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_debug_mesh)
	if _debug_mesh:
		_debug_mesh.visible = on and _active
		set_process(true)
		if not on:
			_debug_mesh.queue_free()
			_debug_mesh = null


func _on_finished() -> void:
	if one_shot:
		queue_free()
