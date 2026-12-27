class_name Hints
extends CanvasLayer

const TEXT := {
	"hide_dark": "F — убрать светильник",
	"hide_low": "C — спрятаться",
	"hidden": "В укрытии",
	"crouch": "C — присесть",
	"lamp": "F — светильник",
	"take_lamp": "ПКМ — взять",
	"pick": "ПКМ — подобрать",
	"throw": "ЛКМ — бросить",
	"read": "ПКМ — читать",
	"journal": "Tab — журнал",
	"peek": "Q / E — выглянуть",
	"cover": "Пробел — закрыть глаза",
	"run": "Shift — беги",
	"ask": "ПКМ — спросить",
}
## Сколько строка видна, с; появление и угасание; пауза между двумя подсказками подряд.
const SHOW_TIME := 4.0
const THREAT_FROM := 0.3
var _player: Player
var _label: Label
var _shown_id := ""
## Прорыв: показывать только эту подсказку, остальные подождут.
var only := ""
var _requests := {}
var _elapsed := 0.0


func _ready() -> void:
	layer = 6
	process_mode = Node.PROCESS_MODE_ALWAYS
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", UIFonts.TEXT)
	_label.add_theme_color_override("font_color", Color(0.85, 0.8, 0.7))
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_label.add_theme_constant_override("outline_size", 2)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.position = Vector2(0.0, 214.0)
	_label.size = Vector2(320.0, 16.0)
	_label.modulate.a = 0.0
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)


func setup(player: Player) -> void:
	_player = player


## Подсказка нужна сейчас (если ещё не показана и не в очереди).
func request(id: String) -> void:
	if not GameState.hints_shown.has(id):
		_requests[id] = true


func _process(delta: float) -> void:
	if not _player or _player.nook != "" or get_tree().paused or _player.locked or Awaken.busy or not GameState.intro_done:
		_label.hide()
		return
	if _player.is_crouched():
		GameState.hints_shown.crouch = true
	if absf(_player.lean) > 0.01:
		GameState.hints_shown.peek = true
	var id := _current()
	if id != _shown_id:
		_elapsed = 0.0
		_shown_id = id
	_label.visible = id != ""
	if id != "":
		_label.text = TEXT[id]
		_label.modulate.a = 1.0
		_elapsed += delta
		if _elapsed >= SHOW_TIME:
			GameState.hints_shown[id] = true
			_requests.erase(id)


func _current() -> String:
	var hands := _player.hands()
	if not hands:
		return ""
	var done := GameState.hints_shown
	if only != "":
		return only if _requests.has(only) and not done.has(only) else ""
	if _player.cover and not _player.carrying:
		var id := "hide_dark" if GameState.lamp_out else ("hidden" if _player.is_crouched() else "hide_low")
		return "" if done.has(id) else id
	if not done.has("take_lamp") and hands.lamp_pickable():
		return "take_lamp"
	var cam := _player.eye_camera()
	var dir := -cam.global_basis.z
	if hands.notes and not done.has("read") and not hands.notes.readable(cam.global_position, dir, [_player.get_rid()]).is_empty():
		return "read"
	if hands.held_count > 0 and not done.has("throw"):
		return "throw"
	if hands.props and not done.has("pick") and hands.held_count == 0:
		var p := hands.props.pickable(cam.global_position, dir)
		if p and p.pick_limit() > 0:
			return "pick"
	if ThreatDirector.threat > THREAT_FROM:
		request("crouch")
		request("lamp")
	if not GameState.read_notes.is_empty():
		request("journal")
	for key: String in _requests:
		if not done.has(key) and (key != "lamp" or GameState.has_lamp):
			return key
	return ""
