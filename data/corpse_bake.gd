extends RefCounted
## Тела уровня 1, запечённые физикой (tools/models/bake_corpses.gd — не править руками, перезапустить).
## id: "c:N" — CORPSES, "f:N" — затоптанные INTRO.falls.
## model, pose (data/props.gd POSES), xf — трансформ меша позы (scripts/corpse_placer.gd: pose_mesh).
const BODIES := {
	"c:0": {"model": "old_man", "pose": "curled", "xf": Transform3D(Vector3(0.59971, -0.23891, 0.76372), Vector3(-0.03160, 0.94658, 0.32092), Vector3(-0.79959, -0.21660, 0.56012), Vector3(-4.6928, -7.1601, -39.3481))},
	"c:1": {"model": "townsman", "pose": "supine", "xf": Transform3D(Vector3(-0.15199, -0.11066, 0.98217), Vector3(0.17413, 0.97517, 0.13682), Vector3(-0.97292, 0.19182, -0.12895), Vector3(-16.3675, -8.0491, -26.4695))},
	"c:10": {"model": "soldier", "pose": "side", "xf": Transform3D(Vector3(-0.78722, -0.05151, 0.61451), Vector3(0.00315, 0.99616, 0.08754), Vector3(-0.61666, 0.07085, -0.78404), Vector3(-15.5824, -7.1160, -67.4503))},
	"c:11": {"model": "soldier", "pose": "supine", "xf": Transform3D(Vector3(-0.16980, -0.02490, 0.98516), Vector3(0.30677, 0.94868, 0.07685), Vector3(-0.93652, 0.31526, -0.15344), Vector3(-14.7780, -2.5683, -113.3442))},
	"c:2": {"model": "merchant", "pose": "doorway", "xf": Transform3D(Vector3(-0.30821, 0.18116, 0.93391), Vector3(-0.01830, 0.98039, -0.19621), Vector3(-0.95114, -0.07757, -0.29885), Vector3(-11.5224, -6.0667, -82.4670))},
	"c:3": {"model": "townswoman", "pose": "collapse", "xf": Transform3D(Vector3(-0.99518, -0.09640, 0.01816), Vector3(-0.09687, 0.99492, -0.02752), Vector3(-0.01542, -0.02915, -0.99946), Vector3(-16.5232, -6.1323, -100.5142))},
	"c:4": {"model": "soldier", "pose": "side", "xf": Transform3D(Vector3(0.66870, -0.05841, -0.74123), Vector3(-0.01420, 0.99572, -0.09127), Vector3(0.74339, 0.07156, 0.66501), Vector3(-16.8681, -4.1134, -143.3955))},
	"c:5": {"model": "soldier", "pose": "wall_sit", "xf": Transform3D(Vector3(0.07533, -0.05015, -0.99590), Vector3(0.04619, 0.99784, -0.04675), Vector3(0.99609, -0.04248, 0.07748), Vector3(-6.5523, -4.1216, -162.4947))},
	"c:6": {"model": "soldier", "pose": "wall_sit", "xf": Transform3D(Vector3(-0.99556, -0.05943, -0.07303), Vector3(-0.05614, 0.99735, -0.04632), Vector3(0.07559, -0.04201, -0.99625), Vector3(-8.3915, -3.2192, -200.9228))},
	"c:7": {"model": "matron", "pose": "collapse", "xf": Transform3D(Vector3(0.95984, -0.14209, 0.24192), Vector3(0.15747, 0.98648, -0.04540), Vector3(-0.23220, 0.08167, 0.96923), Vector3(-5.9327, -3.2760, -199.0612))},
	"c:8": {"model": "soldier", "pose": "supine", "xf": Transform3D(Vector3(0.42593, 0.45223, 0.78362), Vector3(0.03629, 0.85688, -0.51423), Vector3(-0.90403, 0.24746, 0.34857), Vector3(-11.4781, -3.2423, -193.4801))},
	"c:9": {"model": "hero", "pose": "side", "xf": Transform3D(Vector3(-0.31983, -0.01023, -0.94742), Vector3(-0.12816, 0.99122, 0.03256), Vector3(0.93877, 0.13183, -0.31833), Vector3(-3.0958, -3.1150, -194.1223))},
	"f:0": {"model": "matron", "pose": "collapse", "xf": Transform3D(Vector3(-0.81591, -0.22984, -0.53053), Vector3(-0.30292, 0.95151, 0.05363), Vector3(0.49248, 0.20447, -0.84597), Vector3(-5.3533, -8.0287, 14.0645))},
	"f:1": {"model": "old_man", "pose": "supine", "xf": Transform3D(Vector3(0.66018, -0.39491, -0.63891), Vector3(0.11948, 0.89501, -0.42974), Vector3(0.74154, 0.20737, 0.63805), Vector3(-9.6051, -8.0104, 4.9587))},
}
