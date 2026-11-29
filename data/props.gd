extends RefCounted
## Реестр предметов уровня (полировка демо 6): всё, что стоит на уровне, ставится ТОЛЬКО через этот реестр
## и расстановщик scripts/prop_placer.gd (тела — scripts/corpse_placer.gd). Координаты вручную — нельзя:
## в данных уровня — только примерное место (клетка карты и сдвиг в ней) и вид, высоту, прижим к стене и т. п.
## расстановщик находит сам (лучом по геометрии уровня).
##
## Новая модель = одна строка: "вид": {"model": "prop_имя"} — меш берётся из models/prop_имя.glb (низ — на земле,
## «лицо» — к −Z). Без "model" меш строит PropLibrary._make_<вид>() кодом (процедурный).
##
## Поля (все необязательны):
##   model    — models/<model>.glb (Meshy, CREDITS.md «Предметы»); свой материал, не атлас;
##   phys     — может быть предметом с физикой (§8, data/stealth.gd KINDS): в данных уровня такие ставятся
##              в PHYS_PROPS и становятся RigidBody3D; в обстановке комнат — статичные;
##   on       — на что можно ставить: floor (по умолчанию), wall (вешается или прислоняется к стене: задняя сторона
##              к стене, поворот по нормали), table (на стол, лоток, сундук — всё, у чего "surface"), shelf (полка),
##              niche (ниша), roof (плоская крыша), over (поверх другого предмета на той же точке — навес лотка,
##              рама над цистерной, бельё поперёк переулка: высоту задаёт меш);
##   rot      — поворот: any (любой вокруг Y; без поворота в данных — случайный), wall (только к стене), side (лежит
##              на боку — меш уже такой, поворот любой), fixed (как в данных, без случайности);
##   scale    — разброс масштаба ±доля (0,08 — ±8 %);
##   size     — габарит (x, y, z), м; по умолчанию — по мешу;
##   pivot    — точка опоры: bottom (низ, по умолчанию) или back (задняя сторона — у предметов на стене);
##   surface, top — у мебели: на неё можно ставить (surface: "table"), высота верха, м;
##   flat     — плоское на земле (кровь, пыль, следы, монеты): не мешает другим, ставится где угодно, кроме стен;
##   low      — низкое (до ~0,2 м), можно перешагнуть: не занимает место, но и в стену не лезет;
##   collide  — коробка коллизии (ноль — без неё), collide_at — её сдвиг; mm — MultiMesh;
##   glow     — огоньки (Glows): [точка, радиус м, яркость, true — виден издалека]; smoke — дым: [точка, радиус];
##   also     — что ставится вместе: [[вид, сдвиг, поворот рад], …]; mat — свой материал (кровь, следы).
## Масштаб — по человеку (герой 1,75 м): стол 0,7 м, табурет 0,45 м, большой кувшин 0,8 м, дверь 2,1 м.
const PROPS := {
	# Быт
	# Кувшины — модели Meshy: маленький (подбирают и бросают, он же в левой руке героя) и большой (у стен, на рынке)
	"jug_small": {"collide": Vector3.ZERO, "mm": true, "model": "prop_jug_small", "phys": true, "scale": 0.08, "on": ["floor", "table", "shelf"]},
	"jug_large": {"collide": Vector3(0.48, 0.8, 0.48), "model": "prop_jug_large", "phys": true, "scale": 0.06},
	"stone_vessel": {"collide": Vector3.ZERO},
	"basket": {"collide": Vector3.ZERO, "model": "prop_basket", "scale": 0.08},
	"sack": {"collide": Vector3(0.45, 0.6, 0.45), "model": "prop_sack", "phys": true, "scale": 0.06},
	"mat_rolled": {"collide": Vector3.ZERO, "low": true},
	"mat": {"collide": Vector3.ZERO, "low": true},
	"lamp_niche": {"collide": Vector3.ZERO, "on": ["wall"], "rot": "wall"},
	"lamp_niche_lit": {"collide": Vector3.ZERO, "glow": [[Vector3(0.0, 1.385, -0.15), 0.07, 1.0]], "on": ["wall"], "rot": "wall"},
	"rope_coil": {"collide": Vector3.ZERO, "low": true},
	"laundry": {"collide": Vector3.ZERO, "on": ["over"]},
	"herbs": {"collide": Vector3.ZERO, "on": ["wall"], "rot": "wall"},
	"table": {"collide": Vector3(1.1, 0.72, 0.65), "surface": "table", "top": 0.705},
	"mattress": {"collide": Vector3.ZERO},
	"pillow": {"collide": Vector3.ZERO, "low": true},
	"bed": {"collide": Vector3(1.95, 0.6, 0.9)},
	"lamp_floor": {"collide": Vector3.ZERO, "mm": true, "low": true},
	"lamp_floor_lit": {"collide": Vector3.ZERO, "glow": [[Vector3(0.0, 0.05, -0.085), 0.05, 0.9]], "low": true},
	"shutter": {"collide": Vector3.ZERO, "on": ["wall"], "rot": "wall"},
	# Рынок
	"stall": {"collide": Vector3(2.0, 1.0, 1.0), "surface": "table", "top": 0.99},
	"scales": {"collide": Vector3.ZERO, "on": ["table"]},
	"weights": {"collide": Vector3.ZERO, "on": ["table"]},
	"crate": {"collide": Vector3(0.6, 0.5, 0.5)},
	"fruit": {"collide": Vector3.ZERO, "mm": true, "low": true},
	"basket_pomegranates": {"collide": Vector3.ZERO, "also": [["basket", Vector3.ZERO, 0.0]]},
	"basket_figs": {"collide": Vector3.ZERO, "also": [["basket", Vector3.ZERO, 0.0]]},
	"coins": {"collide": Vector3.ZERO, "mm": true, "flat": true},
	"stall_overturned": {"collide": Vector3(2.0, 0.9, 1.1)},
	# Полотнища на каркасах лотков и высыпанное зерно (полировка демо 4); точка — та же, что у лотка (stall), тот же поворот
	"stall_cloth_red": {"collide": Vector3.ZERO, "on": ["over"]},
	"stall_cloth_ochre": {"collide": Vector3.ZERO, "on": ["over"]},
	"stall_cloth_white": {"collide": Vector3.ZERO, "on": ["over"]},
	"grain_spill": {"collide": Vector3.ZERO, "flat": true},
	"bread": {"collide": Vector3.ZERO, "mm": true, "on": ["table"]},
	# Пасха
	"palm_branch": {"collide": Vector3.ZERO, "mm": true, "low": true},
	"lamb_pen": {"collide": Vector3(2.2, 0.9, 1.6)},
	# Прерванная пасхальная трапеза: низкий стол, ложа, опресноки, чаши, горькие травы, кости ягнёнка
	"table_feast": {"collide": Vector3(2.0, 0.4, 0.9), "surface": "table", "top": 0.405},
	"couch": {"collide": Vector3(2.0, 0.5, 0.8)},
	"cushion": {"collide": Vector3.ZERO, "low": true},
	"matzah": {"collide": Vector3.ZERO, "mm": true, "on": ["table"]},
	"cup": {"collide": Vector3.ZERO, "mm": true, "on": ["table"]},
	"cup_spilled": {"collide": Vector3.ZERO, "on": ["table"]},
	"bitter_herbs": {"collide": Vector3.ZERO, "on": ["table"]},
	"lamb_bones": {"collide": Vector3.ZERO, "on": ["table"]},
	# Мастерская гончара
	"kiln": {"collide": Vector3(1.7, 1.7, 1.7), "glow": [[Vector3(0.0, 0.35, -0.86), 0.16, 1.1], [Vector3(0.0, 0.4, -0.95), 0.4, 0.35]],
		"smoke": [[Vector3(0.0, 1.9, 0.0), 0.7]]},
	"potters_wheel": {"collide": Vector3(0.75, 0.8, 1.25), "collide_at": Vector3(0.0, 0.0, 0.25), "also": [["water_bowl", Vector3(0.55, 0.0, -0.25), 0.0], ["clay_lump", Vector3(-0.55, 0.0, -0.2), 0.6]]},
	"water_bowl": {"collide": Vector3.ZERO, "low": true},
	"clay_lump": {"collide": Vector3.ZERO, "low": true},
	"pot_shelf": {"collide": Vector3(1.6, 1.8, 0.45), "collide_at": Vector3(0.0, 0.0, -0.23), "on": ["wall"], "rot": "wall"},
	"shard_heap": {"collide": Vector3.ZERO, "low": true},
	# Следы землетрясения (Мф 27:51)
	"crack": {"collide": Vector3.ZERO, "on": ["wall"], "rot": "wall"},
	"rubble_block": {"collide": Vector3.ZERO, "mm": true, "low": true},
	"beam": {"collide": Vector3.ZERO, "low": true},
	"beam_leaning": {"collide": Vector3.ZERO},
	"shards": {"collide": Vector3.ZERO, "mm": true, "low": true},
	# Следы людей
	"sandals": {"collide": Vector3.ZERO, "mm": true, "low": true},
	"cloak": {"collide": Vector3.ZERO, "low": true},
	"litter": {"collide": Vector3(1.9, 0.5, 0.7), "low": true},
	# Полотно, которым накрыли убитого: кладётся поверх тела-модели (Corpses: corpse_laid) в ту же точку
	"cover_cloth": {"collide": Vector3.ZERO, "flat": true},
	# Ужас: кровь (тёмно-бордовая, не красная), святые прошли — пелены и пыль
	"blood_pool": {"collide": Vector3.ZERO, "mat": "blood", "flat": true},
	"blood_drag": {"collide": Vector3.ZERO, "mat": "blood", "flat": true},
	"blood_steps": {"collide": Vector3.ZERO, "mat": "blood", "flat": true},
	"blood_splatter": {"collide": Vector3.ZERO, "mat": "blood", "on": ["wall"], "rot": "wall"},
	# Тела унесли: куски следа волочения 0,6 × 2,4 м (кладутся цепочкой, DRAG_TRAILS). Четыре рисунка на своей
	# текстуре с прозрачностью (trail_material): 1 — ровный след, 2 — с разрывом и отпечатком ладони, 3 — смаз,
	# 4 — борозды от пяток и отпечатки ступней
	"blood_trail_1": {"collide": Vector3.ZERO, "mm": true, "mat": "trail", "flat": true},
	"blood_trail_2": {"collide": Vector3.ZERO, "mm": true, "mat": "trail", "flat": true},
	"blood_trail_3": {"collide": Vector3.ZERO, "mm": true, "mat": "trail", "flat": true},
	"blood_trail_4": {"collide": Vector3.ZERO, "mm": true, "mat": "trail", "flat": true},
	# Забиты святыми: окровавленный камень и кирпич рядом с телом
	"stone_bloody": {"collide": Vector3.ZERO, "low": true},
	"brick_bloody": {"collide": Vector3.ZERO, "low": true},
	# Сожжены ангелом: кучка пепла с вещью внутри (пряжка римского пояса), выжженный силуэт на стене
	"ash_pile": {"collide": Vector3.ZERO, "low": true},
	"scorch_silhouette": {"collide": Vector3.ZERO, "on": ["wall"], "rot": "wall"},
	# Рука свисает с края крыши (одноэтажный дом, парапет на 4,5 м); растоптанная корзина
	"hand_hanging": {"collide": Vector3.ZERO, "on": ["wall"], "rot": "wall"},
	"basket_crushed": {"collide": Vector3.ZERO, "mm": true, "model": "prop_basket", "low": true},
	"shroud_strip": {"collide": Vector3.ZERO, "flat": true},
	"burial_dust": {"collide": Vector3.ZERO, "mat": "dust", "flat": true},
	"table_overturned": {"collide": Vector3(1.1, 0.75, 0.65)},
	# Маленькие истории
	"shroud_pile": {"collide": Vector3.ZERO, "low": true},
	"graffiti_greek": {"collide": Vector3.ZERO, "on": ["wall"], "rot": "wall"},
	"rope_cut": {"collide": Vector3.ZERO, "on": ["over"]},
	"bucket": {"collide": Vector3.ZERO, "low": true},
	"toy_bird": {"collide": Vector3.ZERO, "low": true},
	"toy_cart": {"collide": Vector3.ZERO, "low": true},
	"hearth_embers": {"low": true, "collide": Vector3.ZERO,
		"glow": [[Vector3(0.05, 0.08, 0.0), 0.1, 0.8], [Vector3(-0.1, 0.07, 0.08), 0.07, 0.6], [Vector3(0.0, 0.1, -0.1), 0.06, 0.5]]},
	"bowl_food": {"collide": Vector3.ZERO, "low": true},
	"ladder_fallen": {"collide": Vector3.ZERO, "low": true},
	# Зелень в щелях и на крышах
	"grass_tuft": {"collide": Vector3.ZERO, "mm": true, "low": true},
	"bush_small": {"collide": Vector3.ZERO},
	"herb_pot": {"collide": Vector3.ZERO, "on": ["roof"]},
	# Зелень
	"olive_tree": {"collide": Vector3(0.5, 2.0, 0.5), "size": Vector3(0.25, 2.0, 0.25)},
	"fig_tree": {"collide": Vector3(0.5, 2.0, 0.5), "size": Vector3(0.7, 2.0, 0.7)},
	"pergola": {"collide": Vector3.ZERO},
	# Римское
	"shield": {"collide": Vector3.ZERO, "model": "prop_shield", "low": true},
	"shield_leaning": {"collide": Vector3.ZERO, "model": "prop_shield", "on": ["wall"], "rot": "wall"},
	"spear_broken": {"collide": Vector3.ZERO, "model": "prop_spear", "low": true},
	"helmet": {"collide": Vector3.ZERO, "low": true},
	"spear": {"collide": Vector3.ZERO, "model": "prop_spear"},
	"spear_fallen": {"collide": Vector3.ZERO, "model": "prop_spear", "low": true},
	"caliga": {"collide": Vector3.ZERO, "mm": true, "low": true},
	"brazier_overturned": {"collide": Vector3.ZERO,
		"glow": [[Vector3(0.5, 0.05, 0.2), 0.08, 0.7], [Vector3(0.8, 0.04, -0.1), 0.06, 0.5], [Vector3(0.35, 0.05, -0.25), 0.07, 0.6]]},
	"brazier_smoldering": {"collide": Vector3(0.6, 1.0, 0.6),
		"glow": [[Vector3(0.0, 1.03, 0.0), 0.22, 0.7, true], [Vector3(0.0, 1.15, 0.0), 0.6, 0.25, true]]},
	"brazier": {"collide": Vector3(0.6, 1.0, 0.6),
		"glow": [[Vector3(0.0, 1.05, 0.0), 0.3, 1.2, true], [Vector3(0.0, 1.3, 0.0), 0.9, 0.45, true]]},
	# Двери: кровавые отпечатки ладоней и царапины (на створке), мебель, которой заваливают дверь изнутри
	"blood_hands": {"collide": Vector3.ZERO, "on": ["wall"], "rot": "wall"},
	"curtain": {"collide": Vector3.ZERO},
	# Фасады: деревянная горница-балкон, навесы трёх цветов, решётка на окне, наружная лестница к горнице
	"balcony": {"collide": Vector3.ZERO, "on": ["wall"], "rot": "wall"},
	"awning_ochre": {"collide": Vector3.ZERO, "on": ["wall"], "rot": "wall"},
	"awning_blue": {"collide": Vector3.ZERO, "on": ["wall"], "rot": "wall"},
	"awning_red": {"collide": Vector3.ZERO, "on": ["wall"], "rot": "wall"},
	"window_grille": {"collide": Vector3.ZERO, "on": ["wall"], "rot": "wall"},
	"stair_ext": {"collide": Vector3(3.9, 3.3, 0.9), "collide_at": Vector3(0.3, 0.0, -0.45), "on": ["wall"], "rot": "wall"},
	"table_tipped": {"collide": Vector3.ZERO},
	"chest": {"collide": Vector3(0.9, 0.55, 0.5), "surface": "table", "top": 0.55},
	# Интерьер
	"table_low": {"collide": Vector3(1.0, 0.4, 0.6), "surface": "table", "top": 0.405},
	"stool": {"collide": Vector3.ZERO, "model": "prop_stool", "phys": true},
	"loom": {"collide": Vector3(1.4, 1.8, 0.5)},
	"oven": {"collide": Vector3(0.8, 0.6, 0.8)},
	"quern": {"collide": Vector3.ZERO},
	"cistern": {"collide": Vector3(1.1, 0.5, 1.1)},
	# Предметы с физикой (этап 5, scripts/phys_prop.gd): один черепок, камень для броска, камень в руке святого
	"shard_piece": {"collide": Vector3.ZERO, "phys": true, "low": true},
	"stone_throw": {"collide": Vector3.ZERO, "phys": true, "low": true},
	"stone_held": {"collide": Vector3.ZERO, "low": true},
	# Открытый оссуарий (маленькая история, CLAUDE.md §6): каменный ящик для костей, крышка сдвинута и лежит рядом,
	# внутри кости и череп (череп — модель, отдельным видом). Точка — у стены (задняя сторона ящика к +Z).
	"ossuary": {"collide": Vector3(0.62, 0.32, 0.32), "also": [["skull", Vector3(0.14, 0.13, 0.0), 2.6]]},
	"skull": {"collide": Vector3.ZERO, "model": "prop_skull"},
}


## ─── Наборы (в данных уровня — "set:имя" вместо вида) ───────────────────────────
## Предметы относительно точки и поворота набора: [вид, сдвиг x, сдвиг z (в осях набора: −Z — «вперёд»),
## поворот ° относительно набора (null — по правилу реестра), {опции расстановщика}]. Расстановщик ставит каждый сам:
## опускает на землю, сдвигает от стен и друг от друга.
const SETS := {
	# Брошенный римский пост: тлеющая жаровня, щит на земле, плащ (солдаты отступали к Антонии)
	"post": [["brazier_smoldering", 0.0, 0.0, 0.0], ["shield", 1.1, 0.9, 60.0], ["cloak", -1.0, 0.8, 30.0]],
	# Тот же пост, но жаровня опрокинута
	"post_overturned": [["brazier_overturned", 0.0, 0.0, 120.0], ["cloak", -1.0, 0.9, 70.0]],
	# Лоток рынка: каркас, полотнище, светильник на прилавке, большой кувшин и корзины рядом
	"stall_ochre": [["stall", 0.0, 0.0, 0.0], ["stall_cloth_ochre", 0.0, 0.0, 0.0], ["lamp_floor_lit", 0.3, 0.0, 0.0, {"on": "table"}],
		["jug_large", -0.6, -0.3, 20.0], ["grain_spill", 0.55, 0.25, 0.0], ["sandals", 0.3, 1.2, 130.0]],
	"stall_red": [["stall", 0.0, 0.0, 0.0], ["stall_cloth_red", 0.0, 0.0, 0.0], ["lamp_floor_lit", -0.3, 0.0, 0.0, {"on": "table"}],
		["jug_large", 0.55, 0.35, 200.0], ["basket_crushed", -0.55, -0.25, 60.0]],
	"stall_white": [["stall", 0.0, 0.0, 0.0], ["stall_cloth_white", 0.0, 0.0, 0.0], ["lamp_floor_lit", -0.3, 0.0, 0.0, {"on": "table"}],
		["table_overturned", 0.45, 1.4, 40.0], ["grain_spill", -0.45, -0.2, 80.0], ["sandals", -1.0, 0.9, 20.0]],
	# Стол менялы: весы, гири, светильник; монеты рассыпаны вокруг
	"money_changer": [["table", 0.0, 0.0, 0.0], ["scales", 0.0, 0.0, 0.0, {"on": "table"}], ["weights", 0.35, 0.1, 0.0, {"on": "table"}],
		["lamp_floor_lit", -0.35, -0.1, 30.0, {"on": "table"}], ["coins", 0.0, 1.0, 0.0], ["coins", 1.2, 0.3, 40.0], ["coins", -1.0, -0.6, 0.0]],
	# Пасхальный стол прерванной трапезы (на низком столе)
	"seder_table": [["table_feast", 0.0, 0.0, 0.0],
		["matzah", -0.1, -0.2, 0.0, {"on": "table"}], ["matzah", 1.2, 0.2, 0.0, {"on": "table"}], ["matzah", 0.3, 0.25, 0.0, {"on": "table"}],
		["cup", -0.4, 0.15, 0.0, {"on": "table"}], ["cup", 1.35, -0.15, 0.0, {"on": "table"}], ["cup_spilled", 0.8, 0.05, 60.0, {"on": "table"}],
		["jug_small", 0.9, -0.25, 0.0, {"on": "table"}], ["bitter_herbs", 0.4, -0.1, 0.0, {"on": "table"}], ["lamb_bones", 1.0, 0.0, 0.0, {"on": "table"}],
		["lamp_floor_lit", -0.35, -0.3, 90.0, {"on": "table"}], ["lamp_floor_lit", 1.35, 0.0, 270.0, {"on": "table"}]],
	# Завал изнутри у заколоченной двери (видно в щель): опрокинутый столик, сундук, большой кувшин, табурет на боку
	"barricade": [["table_tipped", 0.0, 0.25, 0.0], ["chest", 0.3, -0.4, 17.0], ["jug_large", -0.55, -0.3, 0.0]],
}


## ─── Тела (scripts/corpse_placer.gd) ─────────────────────────────────────────────
## Позы: как лежит тело. anims — анимации гибели по порядку (кого пробовать): "имя" — разовая анимация, берётся кадр,
## где тело уже легло (скорость таза ≈ 0); "имя@t" — кадр t, с (позы-циклы: dying, lying_idle, crawl_back).
## anchor — место по умолчанию: floor (у стены: «посреди» сдвигается к стене до 2 м), wall_sit (спиной к стене,
## ноги вперёд), doorway (поперёк порога, голова на улице), stairs (ноги на ступени выше, голова ниже),
## under_stairs, corner. Точки опоры у каждой позы одни и те же: голова, таз, кисти, ступни (BONES в corpse_placer.gd).
const POSES := {
	"prone": {"anims": ["fall_flat", "lying_idle@1.9"], "anchor": "floor", "desc": "ничком"},
	"supine": {"anims": ["death01", "lying_pose", "fall_back"], "anchor": "floor", "desc": "навзничь"},
	"side": {"anims": ["dying@3.3", "dying@4.6"], "anchor": "floor", "desc": "на боку"},
	"curled": {"anims": ["dying@2.2", "dying@3.3"], "anchor": "floor", "desc": "свернувшись"},
	"wall_sit": {"anims": ["crawl_back@0.0", "crawl_back@0.3"], "anchor": "wall_sit", "desc": "сидя у стены"},
	"doorway": {"anims": ["fall_flat"], "anchor": "doorway", "desc": "наполовину в дверном проёме"},
	"stairs": {"anims": ["fall_back", "hit_fall"], "anchor": "stairs", "desc": "свисает со ступени"},
	"laid": {"anims": ["lying_idle@0.0", "lying_pose", "lying_idle@1.6"], "anchor": "floor", "desc": "уложен на спину"},
}

## Как погиб → позы (по порядку). Расстановщик берёт первую, что встала без пересечений со стенами и мебелью,
## потом следующую, потом поворот ±30°.
const DEATHS := {
	"trampled": ["prone"],
	"beaten": ["supine", "side"],
	"wall": ["wall_sit"],
	"doorway": ["doorway"],
	"curled": ["curled", "side"],
	"fled": ["prone", "side"],
	"laid": ["laid"],
	"stairs": ["stairs", "supine"],
	# В груде («места, куда сложили мёртвых»): тела свалены как дрова — все позы вперемешку
	"heap": ["laid", "prone", "side", "supine", "curled"],
}

## Что лежит вокруг тела (story у тела в данных уровня): pool — лужа под головой ("head") или телом ("body");
## splash — брызги на ближайшей стене (до SPLASH_REACH м); drag — полоса волочения [направление °, длина м];
## item — предмет рядом (камень, щит, корзина) — через расстановщик предметов.
const SPLASH_REACH := 1.6
