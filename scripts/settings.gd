class_name Settings
extends RefCounted
## Настройки игрока (этап 5б, меню демо): чувствительность мыши, общая громкость и яркость (гамма). Хранятся в
## user://settings.cfg (в браузере — в IndexedDB страницы), читаются при старте (ClickToStart), меняются на странице
## «Настройки» главного меню и паузы (SettingsPanel).

const PATH := "user://settings.cfg"
## Чувствительность — множитель к Player.mouse_sensitivity.
const MOUSE_MIN := 0.25
const MOUSE_MAX := 3.0
## Яркость — гамма поверх кадра (глобальный параметр шейдера psx_gamma в пост-эффекте): 1 — как задумано.
const GAMMA_MIN := 0.6
const GAMMA_MAX := 1.8

## Множитель чувствительности мыши (1 — как задумано).
static var mouse := 1.0
## Общая громкость 0..1 (шина Master).
static var volume := 1.0
## Яркость (гамма), 1 — как задумано.
static var gamma := 1.0
static var _loaded := false


## Прочитать из файла (один раз за запуск) и применить.
static func load_and_apply() -> void:
	if not _loaded:
		_loaded = true
		var cfg := ConfigFile.new()
		if cfg.load(PATH) == OK:
			mouse = clampf(float(cfg.get_value("input", "mouse", 1.0)), MOUSE_MIN, MOUSE_MAX)
			volume = clampf(float(cfg.get_value("audio", "volume", 1.0)), 0.0, 1.0)
			gamma = clampf(float(cfg.get_value("video", "gamma", 1.0)), GAMMA_MIN, GAMMA_MAX)
	apply()


static func apply() -> void:
	AudioManager.set_bus_volume("Master", linear_to_db(maxf(volume, 0.0001)))
	RenderingServer.global_shader_parameter_set("psx_gamma", gamma)


static func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("input", "mouse", mouse)
	cfg.set_value("audio", "volume", volume)
	cfg.set_value("video", "gamma", gamma)
	cfg.save(PATH)
