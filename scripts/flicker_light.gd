extends OmniLight3D
## Мерцание огня у настоящего источника света (жаровни): яркость «проседает» по шуму.

@export_range(0.0, 1.0) var flicker_amount := 0.3
@export var flicker_speed := 7.0

var _origin := Vector3.ZERO
var _base := 0.0
var _time := 0.0
var _noise := FastNoiseLite.new()


func _ready() -> void:
	_origin = position
	_base = light_energy
	_noise.frequency = 1.0
	_noise.seed = randi()


## Разгорелся: ярче в times раз, светит на reach метров — за sec секунд.
func swell(times: float, reach: float, sec: float) -> void:
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	tw.tween_property(self, "_base", _base * times, sec)
	tw.tween_property(self, "omni_range", reach, sec)


func _process(delta: float) -> void:
	_time += delta * flicker_speed
	# Низкочастотное движение фитиля отделено от быстрых всплесков яркости.
	var phase := _time * 0.43
	position = _origin + Vector3(_noise.get_noise_2d(phase, 7.0) * 0.045,
			_noise.get_noise_2d(phase, 19.0) * 0.065, _noise.get_noise_2d(phase, 31.0) * 0.045)
	light_energy = _base * (1.0 - flicker_amount * (_noise.get_noise_1d(_time) * 0.5 + 0.5))
