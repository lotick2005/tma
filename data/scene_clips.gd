class_name SceneClips
extends RefCounted
## Клипы сцен этапа 8 (прорыв, распятие, лагерь): имя → чем заменить, пока записи нет в animations/ (scripts/anims.gd
## Anims.LIST). Появилась запись под этим именем — играет она, менять ничего не нужно.

const CLIPS := {
	"drop_and_rise": "get_up",
	"crucified": "idle_defeated",
	"crucified_scream": "idle_defeated",
	"crucified_speak": "idle_defeated",
	"crucified_die": "idle_defeated",
	"hammer_feet": "kneel_fix",
	"hold_feet": "kneel_inspect",
	"drag_body": "walk_back",
	# Лагерь: чем заняты. Пока записей нет — ближайшее из того, что есть
	"tuck_blanket": "kneel_fix",
	"wash_body": "kneel_fix",
	"wring_cloth": "idle_old",
	"kneel_light_a": "pray_kneel",
	"kneel_light_b": "pray_kneel",
	"kneel_light_c": "pray_kneel",
	"rank_stand_a": "idle_old",
	"rank_stand_b": "idle_old",
	# Прорыв
	"saint_run": "run_fast",
	"edge_stand": "idle_old",
	"bridge_fall": "fall_back",
}


## Есть ли сама запись.
static func has(clip: String) -> bool:
	return Anims.LIST.has(clip) and ResourceLoader.exists(Anims.DIR + clip + ".glb")


static func pick(clip: String) -> String:
	return clip if has(clip) else String(CLIPS.get(clip, clip))


## Модель роли: первая, что есть в models/ (у centurion.glb скелет без привязки к клипам — нужна centurion_camp.glb).
const MODELS := {"centurion": ["centurion_camp", "soldier"]}


static func model(role: String) -> String:
	for m: String in MODELS[role]:
		if ResourceLoader.exists(CharacterModel.MODEL_DIR + m + ".glb"):
			return m
	return ""
