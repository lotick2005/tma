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
