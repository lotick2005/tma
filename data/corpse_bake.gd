extends RefCounted
## Тела уровня 1, запечённые физикой (tools/models/bake_corpses.gd — не править руками, перезапустить).
## id: "c:N" — CORPSES, "f:N" — затоптанные INTRO.falls.
## model, pose (data/props.gd POSES), xf — трансформ меша позы (scripts/corpse_placer.gd: pose_mesh).
const BODIES := {
	"c:0": {"model": "old_man", "pose": "curled", "xf": Transform3D(Vector3(-0.00309, 0.00000, -1.00000), Vector3(0.00000, 1.00000, 0.00000), Vector3(1.00000, 0.00000, -0.00309), Vector3(-4.7500, -7.0990, -39.3500))},
	"c:1": {"model": "townsman", "pose": "supine", "xf": Transform3D(Vector3(-0.17052, 0.00000, 0.98535), Vector3(0.00000, 1.00000, 0.00000), Vector3(-0.98535, 0.00000, -0.17052), Vector3(-16.4000, -7.9990, -26.4500))},
	"c:10": {"model": "townsman", "pose": "sprawled", "xf": Transform3D(Vector3(0.00166, 0.00000, 1.00000), Vector3(0.00000, 1.00000, 0.00000), Vector3(-1.00000, 0.00000, 0.00166), Vector3(-21.5000, -3.1990, -180.5000))},
	"c:11": {"model": "soldier", "pose": "side", "xf": Transform3D(Vector3(-0.99995, 0.00000, -0.00997), Vector3(0.00000, 1.00000, 0.00000), Vector3(0.00997, 0.00000, -0.99995), Vector3(-15.6000, -7.0990, -67.4500))},
	"c:12": {"model": "soldier", "pose": "still", "xf": Transform3D(Vector3(-0.96824, 0.00000, 0.25002), Vector3(0.00000, 1.00000, 0.00000), Vector3(-0.25002, 0.00000, -0.96824), Vector3(-14.5000, -2.4990, -113.3800))},
	"c:2": {"model": "merchant", "pose": "doorway", "xf": Transform3D(Vector3(0.00584, 0.00000, 0.99998), Vector3(0.00000, 1.00000, 0.00000), Vector3(-0.99998, 0.00000, 0.00584), Vector3(-11.5000, -6.0990, -82.5000))},
	"c:3": {"model": "townswoman", "pose": "collapse", "xf": Transform3D(Vector3(-0.93020, 0.00000, 0.36706), Vector3(0.00000, 1.00000, 0.00000), Vector3(-0.36706, 0.00000, -0.93020), Vector3(-16.5000, -6.0990, -100.5000))},
	"c:4": {"model": "soldier", "pose": "side", "xf": Transform3D(Vector3(0.93711, 0.00000, -0.34904), Vector3(0.00000, 1.00000, 0.00000), Vector3(0.34904, 0.00000, 0.93711), Vector3(-16.6000, -4.0990, -143.5000))},
	"c:5": {"model": "soldier", "pose": "quiet", "xf": Transform3D(Vector3(-0.99998, 0.00000, -0.00676), Vector3(0.00000, 1.00000, 0.00000), Vector3(0.00676, 0.00000, -0.99998), Vector3(-6.5000, -4.0990, -162.5000))},
	"c:6": {"model": "soldier", "pose": "turned", "xf": Transform3D(Vector3(-0.00940, 0.00000, 0.99996), Vector3(0.00000, 1.00000, 0.00000), Vector3(-0.99996, 0.00000, -0.00940), Vector3(-8.4000, -3.1990, -200.5000))},
	"c:7": {"model": "matron", "pose": "quiet", "xf": Transform3D(Vector3(-1.00000, 0.00000, -0.00233), Vector3(0.00000, 1.00000, 0.00000), Vector3(0.00233, 0.00000, -1.00000), Vector3(-5.9500, -3.1990, -199.0500))},
	"c:8": {"model": "soldier", "pose": "loose", "xf": Transform3D(Vector3(0.33264, 0.00000, 0.94306), Vector3(0.00000, 1.00000, 0.00000), Vector3(-0.94306, 0.00000, 0.33264), Vector3(-11.5000, -3.1990, -193.5000))},
	"c:9": {"model": "hero", "pose": "folded", "xf": Transform3D(Vector3(-0.42298, 0.00000, -0.90614), Vector3(0.00000, 1.00000, 0.00000), Vector3(0.90614, 0.00000, -0.42298), Vector3(-2.8170, -3.1990, -194.1211))},
	"f:0": {"model": "matron", "pose": "collapse", "xf": Transform3D(Vector3(-0.95728, 0.00000, -0.28915), Vector3(0.00000, 1.00000, 0.00000), Vector3(0.28915, 0.00000, -0.95728), Vector3(-5.4000, -7.9990, 14.0800))},
	"f:1": {"model": "old_man", "pose": "supine", "xf": Transform3D(Vector3(0.75407, 0.00000, -0.65679), Vector3(0.00000, 1.00000, 0.00000), Vector3(0.65679, 0.00000, 0.75407), Vector3(-9.6000, -7.9990, 5.0000))},
}
