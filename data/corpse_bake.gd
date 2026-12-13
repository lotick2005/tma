extends RefCounted
## Тела уровня 1, запечённые физикой (tools/models/bake_corpses.gd — не править руками, перезапустить).
## id: "c:N" — CORPSES, "f:N" — затоптанные INTRO.falls.
## model, pose (data/props.gd POSES), xf — трансформ меша позы (scripts/corpse_placer.gd: pose_mesh).
const BODIES := {
	"c:0": {"model": "old_man", "pose": "curled", "xf": Transform3D(Vector3(0.00077, 0.00000, -1.00000), Vector3(0.00000, 1.00000, 0.00000), Vector3(1.00000, 0.00000, 0.00077), Vector3(-4.7500, -7.0990, -39.3500))},
	"c:1": {"model": "townsman", "pose": "supine", "xf": Transform3D(Vector3(-0.17858, 0.00000, 0.98392), Vector3(0.00000, 1.00000, 0.00000), Vector3(-0.98392, 0.00000, -0.17858), Vector3(-16.4000, -7.9990, -26.4500))},
	"c:10": {"model": "soldier", "pose": "side", "xf": Transform3D(Vector3(-0.99997, 0.00000, -0.00798), Vector3(0.00000, 1.00000, 0.00000), Vector3(0.00798, 0.00000, -0.99997), Vector3(-15.6000, -7.0990, -67.4500))},
	"c:11": {"model": "soldier", "pose": "still", "xf": Transform3D(Vector3(-0.18150, 0.00000, 0.98339), Vector3(0.00000, 1.00000, 0.00000), Vector3(-0.98339, 0.00000, -0.18150), Vector3(-15.3500, -2.4990, -113.3000))},
	"c:2": {"model": "merchant", "pose": "doorway", "xf": Transform3D(Vector3(0.00191, 0.00000, 1.00000), Vector3(0.00000, 1.00000, 0.00000), Vector3(-1.00000, 0.00000, 0.00191), Vector3(-11.5000, -6.0990, -82.5000))},
	"c:3": {"model": "townswoman", "pose": "collapse", "xf": Transform3D(Vector3(-0.93702, 0.00000, 0.34928), Vector3(0.00000, 1.00000, 0.00000), Vector3(-0.34928, 0.00000, -0.93702), Vector3(-16.5000, -6.0990, -100.5000))},
	"c:4": {"model": "soldier", "pose": "side", "xf": Transform3D(Vector3(0.93693, 0.00000, 0.34951), Vector3(0.00000, 1.00000, 0.00000), Vector3(-0.34951, 0.00000, 0.93693), Vector3(-16.5538, -4.0990, -143.4372))},
	"c:5": {"model": "soldier", "pose": "quiet", "xf": Transform3D(Vector3(-0.99997, 0.00000, -0.00798), Vector3(0.00000, 1.00000, 0.00000), Vector3(0.00798, 0.00000, -0.99997), Vector3(-6.5000, -4.0990, -162.5000))},
	"c:6": {"model": "soldier", "pose": "turned", "xf": Transform3D(Vector3(-0.00798, 0.00000, 0.99997), Vector3(0.00000, 1.00000, 0.00000), Vector3(-0.99997, 0.00000, -0.00798), Vector3(-8.4000, -3.1990, -200.5000))},
	"c:7": {"model": "matron", "pose": "fallen", "xf": Transform3D(Vector3(1.00000, 0.00000, -0.00245), Vector3(0.00000, 1.00000, 0.00000), Vector3(0.00245, 0.00000, 1.00000), Vector3(-5.9500, -3.1990, -199.0500))},
	"c:8": {"model": "soldier", "pose": "loose", "xf": Transform3D(Vector3(0.33451, 0.00000, 0.94239), Vector3(0.00000, 1.00000, 0.00000), Vector3(-0.94239, 0.00000, 0.33451), Vector3(-11.5000, -3.1990, -193.5000))},
	"c:9": {"model": "hero", "pose": "folded", "xf": Transform3D(Vector3(-0.42142, 0.00000, -0.90687), Vector3(0.00000, 1.00000, 0.00000), Vector3(0.90687, 0.00000, -0.42142), Vector3(-2.8170, -3.1990, -194.1211))},
	"f:0": {"model": "matron", "pose": "collapse", "xf": Transform3D(Vector3(-0.97364, 0.00000, 0.22810), Vector3(0.00000, 1.00000, 0.00000), Vector3(-0.22810, 0.00000, -0.97364), Vector3(-5.4993, -7.9990, 13.8388))},
	"f:1": {"model": "old_man", "pose": "supine", "xf": Transform3D(Vector3(0.75976, 0.00000, -0.65020), Vector3(0.00000, 1.00000, 0.00000), Vector3(0.65020, 0.00000, 0.75976), Vector3(-9.6000, -7.9990, 5.0000))},
}
