class_name Anims
extends RefCounted
## Общая библиотека мокап-анимаций Mixamo (res://animations/*.glb, CLAUDE.md §2 «Анимации людей»).
## Каждый файл импортируется как AnimationLibrary с ретаргетом через models/mixamo_bone_map.tres —
## дорожки вида "%GeneralSkeleton:Hips", поэтому любая анимация подходит любой модели из res://models/.
## Здесь все собраны в одну библиотеку (имя анимации = имя файла), плюс скорость записи для speed_scale.
## Таблица — animations/README.md.

const DIR := "res://animations/"

## Имя → [тип, скорость записи м/с (0 — на месте)]. Тип: loop — цикл на месте, once — разово
## (смещение в кости Root, root motion), pose — один кадр.
const LIST := {
	"saint_run": ["loop", 5.6],
	"edge_stand": ["loop", 0.0],
	"bridge_fall": ["once", 0.0],
	"idle": ["loop", 0.0], "idle_old": ["loop", 0.0], "idle_sway": ["loop", 0.0], "idle_sway_2": ["loop", 0.0],
	"idle_defeated": ["loop", 0.0],
	"walk": ["loop", 1.66], "walk_slow": ["loop", 0.53], "walk_calm": ["loop", 0.92], "walk_sad": ["loop", 0.76],
	"walk_injured": ["loop", 0.74], "walk_injured_fast": ["loop", 1.66], "walk_carry": ["loop", 1.16],
	"carry_idle": ["loop", 0.0], "walk_back": ["loop", 1.05], "strafe_left": ["loop", 1.61],
	"strafe_right": ["loop", 1.61], "run": ["loop", 4.11], "run_fast": ["loop", 5.5], "run_back": ["loop", 2.95],
	"crouch_walk": ["loop", 1.32], "crouch_idle": ["loop", 0.0], "crouch_pose": ["pose", 0.0], "crawl": ["loop", 0.47],
	"crawl_back": ["loop", 0.73],
	"walk_start": ["once", 0.0], "walk_stop": ["once", 0.0], "terrified": ["once", 0.0], "shoved": ["once", 0.0],
	"shoved_spin": ["once", 0.0], "fall_flat": ["once", 0.0], "walk_collapse": ["once", 0.0],
	"get_up": ["once", 0.0], "get_up_slow": ["once", 0.0], "kneel_down": ["once", 0.0],
	"kneel_stand_up": ["once", 0.0],
	"pray_stand": ["loop", 0.0], "pray_bow": ["loop", 0.0], "pray_kneel": ["loop", 0.0],
	"pray_kneel_down": ["once", 0.0], "pray_stand_up": ["once", 0.0],
	"dying": ["loop", 0.0], "lying_idle": ["loop", 0.0], "lying_pose": ["pose", 0.0],
	# Второй набор (ноябрь): паника, давка, схватка, броски
	"yell": ["once", 0.0], "yell_out": ["once", 0.0], "point": ["once", 0.0], "point_angry": ["once", 0.0],
	"look_around": ["loop", 0.0], "look_around_back": ["loop", 0.0], "look_nervous": ["loop", 0.0],
	"scared_cower": ["loop", 0.0], "push_walk": ["loop", 0.67], "push_heavy": ["once", 0.0],
	"walk_shoved": ["loop", 1.07], "stumble": ["once", 0.0], "fall_back": ["once", 0.0], "hit_fall": ["once", 0.0],
	"hit_collapse": ["once", 0.0], "thrown": ["once", 0.0], "hold_off": ["loop", 0.0], "ground_kick": ["loop", 0.0],
	"hold_down": ["once", 0.0], "kneel_idle": ["loop", 0.0], "kneel_inspect": ["loop", 0.0],
	"reach_pose": ["pose", 0.0], "cover_peek": ["loop", 0.0], "throw": ["once", 0.0], "throw_big": ["once", 0.0],
	"throw_left": ["once", 0.0], "throw_big_left": ["once", 0.0],
	# Quaternius UAL1 (CC0, свой скелет — models/quaternius_bone_map.tres): на коленях, руки работают у земли;
	# удар сверху (меч) — замах правой для удара камнем
	"kneel_fix": ["loop", 0.0], "sword_attack": ["once", 0.0],
	# Полировка демо 6: падение замертво (тела — scripts/corpse_placer.gd)
	"death01": ["once", 0.0],
	"crucified": ["loop", 0.0], "crucified_scream": ["once", 0.0],
	"crucified_speak": ["loop", 0.0], "crucified_die": ["once", 0.0],
	"hammer_feet": ["loop", 0.0], "hold_feet": ["loop", 0.0],
	"drag_body": ["loop", 0.7], "drop_and_rise": ["once", 0.0],
	"tuck_blanket": ["loop", 0.0],
	"wash_body": ["loop", 0.0],
	"wring_cloth": ["loop", 0.0],
	"kneel_light_a": ["loop", 0.0],
	"kneel_light_b": ["loop", 0.0],
	"kneel_light_c": ["loop", 0.0],
	"rank_stand_a": ["loop", 0.0],
	"rank_stand_b": ["loop", 0.0],
}

## Дорожка кости Root — для AnimationMixer.root_motion_track.
const ROOT_TRACK := ^"%GeneralSkeleton:Root"

static var _lib: AnimationLibrary


## Все анимации одной библиотекой (грузится один раз, ~40 небольших файлов).
static func library() -> AnimationLibrary:
	if _lib:
		return _lib
	_lib = AnimationLibrary.new()
	for n: String in LIST:
		var src: AnimationLibrary = load(DIR + n + ".glb")
		if src == null or src.get_animation_list().is_empty():
			push_warning("Anims: нет анимации %s" % n)
			continue
		_lib.add_animation(n, src.get_animation(src.get_animation_list()[0]))
	return _lib


static func is_loop(anim_name: String) -> bool:
	return LIST.has(anim_name) and LIST[anim_name][0] == "loop"


## С какой скоростью шли в записи, м/с (0 — анимация на месте).
static func speed(anim_name: String) -> float:
	return float(LIST[anim_name][1]) if LIST.has(anim_name) else 0.0


## speed_scale, чтобы ноги не скользили при движении со скоростью v (для анимаций на месте — 1).
static func scale_for(anim_name: String, v: float) -> float:
	var s := speed(anim_name)
	return v / s if s > 0.0 else 1.0


## Поза — один кадр анимации anim_name в момент time (с) как отдельная анимация-поза (по ключу на дорожку).
## Нужна для стоек, которых нет в библиотеке: стойка героя — конец walk_stop.
static func pose_from(anim_name: String, time: float) -> Animation:
	var src := library().get_animation(anim_name)
	var out := Animation.new()
	out.length = 1.0 / 30.0
	for i in src.get_track_count():
		var type := src.track_get_type(i)
		var t := out.add_track(type)
		out.track_set_path(t, src.track_get_path(i))
		match type:
			Animation.TYPE_POSITION_3D:
				out.position_track_insert_key(t, 0.0, src.position_track_interpolate(i, time))
			Animation.TYPE_ROTATION_3D:
				out.rotation_track_insert_key(t, 0.0, src.rotation_track_interpolate(i, time))
			Animation.TYPE_SCALE_3D:
				out.scale_track_insert_key(t, 0.0, src.scale_track_interpolate(i, time))
			_:
				out.remove_track(t)
	return out
