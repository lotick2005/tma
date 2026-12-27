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
##   model    — models/<model>.glb (Meshy или Blender, CREDITS.md «Предметы»); свой материал, не атлас (у модели из
##              нескольких материалов — по материалу на поверхность); model_scale — модель крупнее или мельче во столько
##              раз (печь), model_yaw — развернуть модель на столько градусов («лицо» — к −Z), model_at — сдвинуть
##              (полка у стены — задней стороной на z = 0);
##   phys     — может быть предметом с физикой (§8, data/stealth.gd KINDS): в данных уровня такие ставятся
##              в PHYS_PROPS и становятся RigidBody3D; в обстановке комнат — статичные;
##   on       — на что можно ставить: floor (по умолчанию), wall (вешается или прислоняется к стене: задняя сторона
##              к стене, поворот по нормали), prop (прислоняется к крупному предмету с коробкой — сундуку, столу),
##              stack (стопкой на такой же — клетки; surface: stack), table (на стол, лоток, сундук — всё, у чего "surface"), shelf (полка),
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
##   flame    — огонь глиняного светильника: точка кончика носика (в координатах меша); расстановщик ставит над ней
##              одинаковый у всех огонь FLAME (ядро + ореол) и тёплое пятно запечённого света;
##   also     — что ставится вместе: [[вид, сдвиг, поворот рад], …]; mat — свой материал (кровь, следы);
##   parts    — коробки коллизии частями [[размер, центр низа], …] (будка: стены, крыша, столбы — внутрь можно войти);
##   shell    — внутри его габарита можно ставить другое (мешают только parts: мебель в караулке);
##   lean     — прислонён к стене (on: wall): меш касается стены (z = 0 сзади) и пола (MeshRest.lean);
##   contents — лежит внутри другого предмета из also (плоды в корзине): на пол не «садится», опору не проверяют;
##   rest     — false: меш не «садить» на пол (MeshRest.rest: низ на 0 и ровный);
##   settle   — лежит на боку: меш поворачивается в устойчивое положение рядом с авторским (MeshRest);
##   upright_only — всегда стоит как задумано (полировка демо 11: лоток, ящик с плодами, клетка, стойка амфор, мешки-
##              группа, ковры, стол с хлебом, печь, сундук, носилки): без опрокидывания, наклона и «на боку» (settle с ним
##              нельзя — PropPlacer пишет ошибку), предмет с физикой не опрокидывается (оси наклона заперты). Опрокидывать
##              можно только то, что с любой стороны выглядит нормально: кувшины, табурет, корзина, мешок, черепки;
##   stable   — стоит сам (кувшины, табурет, мешок, сундук, жаровня). Плоское или высокое (толщина < 20 % высоты) без
##              stable стоит только с опорой сбоку: прислонено (lean) — иначе tools/tests/place_check.gd — нарушение;
##   drape    — ткань: каждая вершина ложится на видимую поверхность (PropPlacer.drape), {rigid: м} — выше жёстко;
##   hold     — как держать в левой руке (вид из data/stealth.gd KINDS): точка хвата в координатах меша и поворот.
## Огонь светильника (полировка демо 8): у всех горящих светильников одинаковый — ядро над кончиком носика и мягкий
## ореол вокруг (виден издалека как тёплая точка; раньше было одно ядро 2 см — в 320×240 меньше пикселя, лампа
## читалась потухшей). lift — над кончиком, м; core / halo — [радиус м, яркость]. Тёплое пятно — только от ядра.
const FLAME := {"lift": 0.022, "core": [0.085, 1.3], "halo": [0.36, 0.34]}
## Огонь углей и дров (полировка демо 11: одна система у жаровен и печи гончара): у вида поле
## "fire": {"at": точка огня (координаты меша), "size": во сколько раз крупнее/мельче, "dim": яркость (1 — жаровня),
## "light": [высота света над точкой предмета, яркость, радиус м], "sound": треск}. Огоньки — FAR (видны издалека):
## ядро и ореол [подъём над точкой огня м, радиус м, яркость]. Полировка 11: вблизи было слишком ярко — ядро
## 1,2 → 0,8, ореол 0,45 → 0,28 (издалека огонёк виден по-прежнему: Glows растит его по углу).
const FIRE := {"core": [0.0, 0.28, 0.8], "halo": [0.22, 0.8, 0.28]}

## Масштаб — по человеку (герой 1,75 м): стол 0,7 м, табурет 0,45 м, большой кувшин 0,8 м, дверь 2,1 м.
const PROPS := {
	# Быт
	# Кувшины — модели Meshy: маленький (подбирают и бросают, он же в левой руке героя) и большой (у стен, на рынке)
	"jug_small": {"stable": true, "collide": Vector3.ZERO, "mm": true, "model": "prop_jug_small", "phys": true, "scale": 0.08, "on": ["floor", "table", "shelf"],
		# В левой руке — кулак на горле (0,15 м над дном, радиус 4 см), ручка (у модели — к +X) к ладони
		"hold": {"grip": "neck", "at": Vector3(0.0, 0.15, 0.0), "radius": 0.042, "yaw": 180.0}},
	"jug_large": {"stable": true, "collide": Vector3(0.48, 0.8, 0.48), "model": "prop_jug_large", "phys": true, "scale": 0.06},
	# Опрокинутые кувшины (полировка демо 11: рынок после паники) — на боку
	"jug_small_tipped": {"collide": Vector3.ZERO, "model": "prop_jug_small", "settle": true, "low": true, "scale": 0.08},
	"jug_large_tipped": {"collide": Vector3.ZERO, "model": "prop_jug_large", "settle": true, "low": true, "scale": 0.06},
	# Глиняная посуда — модели из Blender (CREDITS.md): кухонный горшок с двумя ручками (Ø 0,23), миска (Ø 0,24, стопками
	# до 4 — on: stack), кувшинчик (Ø 0,12, выс. 0,17) — кухни, трапеза, гончарня; с физикой бьются, как кувшины
	# (data/stealth.gd KINDS); кувшин-хранилище (Ø 0,40, выс. 0,64) — кладовые, у стен
	"cooking_pot": {"stable": true, "collide": Vector3.ZERO, "model": "prop_cooking_pot", "mm": true, "phys": true, "scale": 0.06,
		"on": ["floor", "table", "shelf"]},
	"bowl_clay": {"stable": true, "collide": Vector3.ZERO, "model": "prop_bowl", "mm": true, "phys": true,
		"on": ["floor", "table", "stack"], "surface": "stack", "top": 0.07},
	"juglet": {"stable": true, "collide": Vector3.ZERO, "model": "prop_juglet", "mm": true, "phys": true, "scale": 0.06,
		"on": ["floor", "table", "shelf"]},
	"storage_jar": {"stable": true, "collide": Vector3(0.42, 0.64, 0.42), "model": "prop_storage_jar", "mm": true, "scale": 0.06,
		"upright_only": true},
	# Кувшин-хранилище с физикой (кладовая торговца горшками, цепочка ключей): тот же, но бьётся; с охряным крестом на
	# боку (jar_marked: модель + знак) — внутри ключ 2
	"jar_storage": {"stable": true, "collide": Vector3.ZERO, "model": "prop_storage_jar", "phys": true},
	"jar_marked": {"stable": true, "collide": Vector3.ZERO, "phys": true, "rest": false},
	"stone_vessel": {"model": "prop_stone_vessel", "collide": Vector3.ZERO},
	"basket": {"collide": Vector3.ZERO, "model": "prop_basket", "scale": 0.08},
	"sack": {"stable": true, "collide": Vector3(0.4, 0.57, 0.32), "model": "prop_sack", "phys": true, "scale": 0.06},
	"mat_rolled": {"collide": Vector3.ZERO, "low": true},
	"mat": {"collide": Vector3.ZERO, "low": true},
	"lamp_niche": {"collide": Vector3.ZERO, "on": ["wall"], "rot": "wall"},
	"lamp_niche_lit": {"collide": Vector3.ZERO, "flame": Vector3(0.0, 1.374, -0.16), "on": ["wall"], "rot": "wall"},
	"rope_coil": {"collide": Vector3.ZERO, "low": true},
	"laundry": {"collide": Vector3.ZERO, "on": ["over"]},
	"herbs": {"collide": Vector3.ZERO, "on": ["wall"], "rot": "wall"},
	"table": {"model": "prop_table", "collide": Vector3(1.1, 0.72, 0.65), "surface": "table", "top": 0.705},
	"mattress": {"collide": Vector3.ZERO},
	"pillow": {"collide": Vector3.ZERO, "low": true},
	# Деревянное ложе (модель prop_bed): верёвочная сетка, тюфяк, сбитое одеяло — богатый дом и разорённый, не больше 2
	"bed": {"collide": Vector3(1.95, 0.55, 0.93), "model": "prop_bed", "stable": true, "upright_only": true},
	# Глиняный светильник — модель prop_oil_lamp (носик — к +X). Горящий: огонь на кончике носика; погасший опрокинут
	# (вверх дном); oil_lamp — погасший, стоит (кухня, полка)
	"lamp_floor": {"collide": Vector3.ZERO, "model": "prop_oil_lamp", "mm": true, "low": true, "settle": true},
	"lamp_floor_lit": {"collide": Vector3.ZERO, "model": "prop_oil_lamp", "mm": true, "flame": Vector3(0.068, 0.018, 0.0), "low": true},
	"oil_lamp": {"collide": Vector3.ZERO, "model": "prop_oil_lamp", "mm": true, "low": true, "on": ["floor", "table", "shelf"]},
	"shutter": {"collide": Vector3.ZERO, "on": ["wall"], "rot": "wall"},
	# Рынок
	# Лоток — модель prop_market_stall (полировка демо 9): каркас, полосатый навес, прилавок на козлах (верх ~0,67 м —
	# по модели), под ним корзины и кувшины. Полотнища stall_cloth_* поверх не кладутся (свой навес)
	"stall": {"collide": Vector3(2.3, 0.68, 1.05), "model": "prop_market_stall", "surface": "table", "top": 0.67, "stable": true,
		"upright_only": true},
	# Ящик с гранатами и смоквами; клетка с белыми голубями (на продажу для жертвы в Храме) — на прилавок и у его ног.
	# Полировка демо 11: клетки — по одной, не больше двух друг на друге (stack); ящики — рядом (плоды горкой выше края)
	"fruit_crate": {"collide": Vector3.ZERO, "model": "prop_fruit_crate", "mm": true, "on": ["floor", "table"], "stable": true,
		"upright_only": true},
	# Модель из Blender (заменила Meshy): плетёный купол Ø 0,59 × 0,40 м, три голубя
	"dove_cage": {"collide": Vector3.ZERO, "model": "prop_dove_cage", "mm": true, "on": ["floor", "table", "stack"],
		"surface": "stack", "top": 0.395, "stable": true, "upright_only": true},
	# После паники (полировка демо 11 — ничего уродливого не переворачиваем): клетка пустая, голуби улетели (та же
	# модель без поверхности голубей)
	"dove_cage_open": {"collide": Vector3.ZERO, "model": "prop_dove_cage", "mm": true, "on": ["floor", "table"], "stable": true,
		"upright_only": true},
	# Сорванные полотнища на земле (по поверхности — drape)
	"stall_cloth_red_torn": {"collide": Vector3.ZERO, "low": true, "drape": true},
	"stall_cloth_ochre_torn": {"collide": Vector3.ZERO, "low": true, "drape": true},
	"stall_cloth_white_torn": {"collide": Vector3.ZERO, "low": true, "drape": true},
	# Полировка демо 10 — модели Meshy (CREDITS.md «Предметы»), ряды по товару — наборы SETS (wine_row, grain_row, cloth_stall,
	# bread_row …). Стойка с пятью амфорами (вино, масло), три открытых мешка (пшеница, чечевица, нут), свёрнутые ковры
	# на помосте, низкий стол с лепёшками и маслинами
	"amphora_rack": {"collide": Vector3(1.5, 0.95, 0.58), "model": "prop_amphora_rack", "mm": true, "scale": 0.1, "stable": true,
		"upright_only": true},
	"grain_sacks": {"collide": Vector3(1.25, 0.6, 1.1), "model": "prop_grain_sacks", "mm": true, "scale": 0.04, "stable": true,
		"upright_only": true},
	"rug_stack": {"collide": Vector3(1.5, 0.8, 1.0), "model": "prop_rug_stack", "mm": true, "scale": 0.1, "stable": true,
		"upright_only": true},
	"bread_table": {"collide": Vector3(1.1, 0.6, 0.82), "model": "prop_bread_table", "mm": true, "scale": 0.1, "stable": true,
		"upright_only": true},
	# Рыбный ряд: широкая корзина вяленой рыбы и жердь с подвешенной рыбой (0,70 × 0,42 м) — на прилавок и у ног
	"fish_basket": {"collide": Vector3.ZERO, "model": "prop_fish_basket", "mm": true, "on": ["floor", "table"], "stable": true,
		"upright_only": true},
	# Двухколёсная ручная повозка с мешками, корзиной и кувшинами (2,2 × 1,2 м, выс. 0,94): рынок и у ворот Антонии
	"cart": {"collide": Vector3(2.2, 0.94, 1.2), "model": "prop_cart", "stable": true, "upright_only": true},
	# Телега на боку (завал в щели у скалы Антонии — CLAUDE.md §3): та же модель, повёрнута на бок (меш — PropLibrary)
	"cart_side": {"collide": Vector3(2.2, 1.2, 0.94), "model": "prop_cart", "stable": true, "upright_only": true, "rot": "fixed"},
	# Брусья того же завала: место по высоте — в меше (упёрты в стену и в скалу), каждый — отдельно
	"gap_beam_a": {"collide": Vector3.ZERO, "on": ["over"], "rot": "fixed", "rest": false},
	"gap_beam_b": {"collide": Vector3.ZERO, "on": ["over"], "rot": "fixed", "rest": false},
	"gap_beam_c": {"collide": Vector3.ZERO, "on": ["over"], "rot": "fixed", "rest": false},
	# Плита облицовки скалы Антонии, выбитая землетрясением: лежит у подножия (крупная — с коллизией)
	"cladding_slab": {"collide": Vector3(1.5, 0.32, 0.95), "stable": true, "upright_only": true},
	# Мёртвый осёл на боку с вьючным седлом и корзинами (1,6 × 0,8 м): у повозки у ворот — «бежали и бросили»
	"donkey_dead": {"collide": Vector3(1.55, 0.6, 0.78), "model": "prop_donkey_dead", "stable": true, "upright_only": true},
	# Во тьме — брошено в панике (полировка демо 11: стойки и столы стоят, товар рассыпан рядом): мешок повален, ковёр
	# раскатан по плитам (ткань — drape; свёрнутый конец жёсткий), хлеб на земле
	"sack_fallen": {"collide": Vector3(0.58, 0.42, 0.34), "collide_at": Vector3(0.25, 0.0, -0.03), "model": "prop_sack", "settle": true,
		"scale": 0.06, "stable": true},
	"wine_pool": {"collide": Vector3.ZERO, "mat": "wine", "flat": true},
	"rug_unrolled_red": {"collide": Vector3.ZERO, "low": true, "drape": {"rigid": 0.03}},
	"rug_unrolled_blue": {"collide": Vector3.ZERO, "low": true, "drape": {"rigid": 0.03}},
	"bread_ground": {"collide": Vector3.ZERO, "mm": true, "low": true},
	# Деревянный совок для зерна
	"scoop": {"collide": Vector3.ZERO, "low": true, "on": ["floor", "table"]},
	"scales": {"model": "prop_scales", "collide": Vector3.ZERO, "on": ["table"]},
	"weights": {"collide": Vector3.ZERO, "on": ["table"]},
	# Надписи, которые можно прочитать (полировка демо 11): ПКМ — тот же экран, что у записок, но не в журнал и без
	# подсветки. "sign": [id текста в data/notes/notes.gd SIGNS, точка в координатах предмета — у надписи]
	# Водоём для омовения на площади A — модель prop_public_basin (5,9 × 4,3 м): восьмигранная чаша на ступени (центр
	# чаши — точка предмета), плита с надписью — к +Z (середина ~0,52 м над землёй, 1,64 м от центра), желоб со стоком
	# — к +X, колодец с воротом и ведром — к −X (колодцем к стене). Коллизия по частям: ступень (collide, низкая —
	# можно встать), чаша, желоб, колодец (parts)
	"public_basin": {"collide": Vector3(3.9, 0.16, 3.9), "model": "prop_public_basin", "stable": true, "upright_only": true,
		"parts": [[Vector3(3.5, 0.95, 3.5), Vector3.ZERO], [Vector3(0.85, 0.62, 1.3), Vector3(1.88, 0.0, 0.0)],
			[Vector3(1.5, 0.87, 1.2), Vector3(-2.75, 0.0, -1.25)]],
		"sign": ["s_basin", Vector3(0.0, 0.52, 1.67)]},
	"weight_inscribed": {"collide": Vector3.ZERO, "on": ["table"], "stable": true, "sign": ["s_weight", Vector3(0.0, 0.055, 0.1)]},
	"notice_board": {"collide": Vector3(1.1, 1.8, 0.2), "stable": true, "upright_only": true, "sign": ["s_edict", Vector3(0.0, 1.3, 0.1)]},
	# Простой ящик: ставится и стопкой (ящик на ящик, корзина или ящик с плодами сверху — on: stack)
	"crate": {"collide": Vector3(0.6, 0.5, 0.5), "on": ["floor", "stack"], "surface": "stack", "top": 0.5, "stable": true},
	"fruit": {"collide": Vector3.ZERO, "mm": true, "low": true},
	"basket_pomegranates": {"collide": Vector3.ZERO, "contents": true, "also": [["basket", Vector3.ZERO, 0.0]]},
	"basket_figs": {"collide": Vector3.ZERO, "contents": true, "also": [["basket", Vector3.ZERO, 0.0]]},
	"coins": {"collide": Vector3.ZERO, "mm": true, "flat": true},
	# Высыпанное зерно (полировка демо 4)
	"grain_spill": {"collide": Vector3.ZERO, "flat": true},
	"bread": {"collide": Vector3.ZERO, "mm": true, "on": ["table"]},
	# Пасха
	"palm_branch": {"collide": Vector3.ZERO, "mm": true, "low": true},
	"lamb_pen": {"collide": Vector3(2.2, 0.9, 1.6)},
	# Прерванная пасхальная трапеза: низкий стол, ложа, опресноки, чаши, горькие травы, кости ягнёнка
	"table_feast": {"collide": Vector3(1.2, 0.38, 0.77), "surface": "table", "top": 0.37, "model": "prop_low_table"},
	"couch": {"model": "prop_couch", "model_yaw": 90.0, "collide": Vector3(1.9, 0.83, 0.88)},
	"cushion": {"collide": Vector3.ZERO, "low": true, "settle": true},
	"matzah": {"collide": Vector3.ZERO, "mm": true, "on": ["table"]},
	"cup": {"collide": Vector3.ZERO, "mm": true, "on": ["table"]},
	"cup_spilled": {"collide": Vector3.ZERO, "on": ["table"]},
	"bitter_herbs": {"collide": Vector3.ZERO, "on": ["table"]},
	"lamb_bones": {"collide": Vector3.ZERO, "on": ["table"]},
	# Мастерская гончара
	# Печь для обжига — модель prop_kiln (полировка демо 10): купол ~1 м, увеличен до ~1,4 м (model_scale); топка у модели
	# смотрит в +Z — развёрнута к −Z (model_yaw). В топке — угли (glow), из отверстия сверху — дым
	# Полировка демо 11: огонь в устье топки — тот же, что у жаровен (FIRE), меньше; дым — частицами (Smoke)
	"kiln": {"collide": Vector3(2.1, 1.3, 1.9), "model": "prop_kiln", "model_scale": 1.45, "model_yaw": 180.0, "stable": true,
		"upright_only": true,
		"fire": {"at": Vector3(0.0, 0.26, -0.9), "size": 0.6, "dim": 0.85, "light": [0.35, 0.5, 5.0], "sound": "fire_crackle"},
		"smoke": [[Vector3(0.0, 1.45, 0.0), 0.6]]},
	# Гончарный круг — модель prop_potters_wheel: каменный маховик, голова с недотянутым горшком, рама, скамья гончара
	# (к +Z), миска с водой — в модели; рядом ком глины
	"potters_wheel": {"collide": Vector3(0.76, 0.94, 1.14), "collide_at": Vector3(0.0, 0.0, 0.19), "model": "prop_potters_wheel",
		"stable": true, "upright_only": true, "surface": "table", "top": 0.68, "also": [["clay_lump", Vector3(-0.6, 0.0, -0.2), 0.6]]},
	"clay_lump": {"collide": Vector3.ZERO, "low": true},
	# Полка гончара у стены — модель prop_pot_shelf (1,32 × 1,30 × 0,44 м): три яруса с горшками, кувшинчиками, мисками
	"pot_shelf": {"collide": Vector3(1.32, 1.3, 0.44), "collide_at": Vector3(0.0, 0.0, -0.225), "model": "prop_pot_shelf",
		"model_at": Vector3(0.0, 0.0, -0.246), "on": ["wall"], "rot": "wall", "stable": true, "upright_only": true},
	"shard_heap": {"collide": Vector3.ZERO, "low": true},
	# Полировка демо 12, гончарня: глиняные фигурки людей с чёрной полосой на глазах (как повязка у святых) — на стеллаже
	# у стены (figurine_shelf, фигурки в меше), на полу у круга и на столе; на круге — недоделанная
	"figurine_blind": {"model": "prop_figurine_blind", "collide": Vector3.ZERO, "low": true, "stable": true, "scale": 0.12, "on": ["floor", "table"]},
	"figurine_unfinished": {"model": "prop_figurine_unfinished", "collide": Vector3.ZERO, "low": true, "stable": true, "on": ["table"]},
	"figurine_shelf": {"collide": Vector3(1.0, 1.5, 0.24), "collide_at": Vector3(0.0, 0.0, -0.12), "on": ["wall"], "rot": "wall",
		"stable": true, "upright_only": true},
	# Следы землетрясения (Мф 27:51)
	"mortar": {"model": "prop_mortar", "collide": Vector3.ZERO, "stable": true},
	"spice_jar": {"model": "prop_spice_jar", "collide": Vector3.ZERO, "stable": true},
	"unguent": {"model": "prop_unguent", "collide": Vector3.ZERO, "stable": true},
	"plaster_chips": {"collide": Vector3.ZERO, "low": true},
	"smoke_streak": {"collide": Vector3.ZERO, "on": ["wall"], "rot": "wall"},
	"crack": {"collide": Vector3.ZERO, "on": ["wall"], "rot": "wall"},
	"rubble_block": {"collide": Vector3.ZERO, "mm": true, "low": true},
	"beam": {"collide": Vector3.ZERO, "low": true},
	"beam_leaning": {"collide": Vector3.ZERO},
	"shards": {"collide": Vector3.ZERO, "mm": true, "low": true},
	# Следы людей
	"sandals": {"collide": Vector3.ZERO, "mm": true, "low": true},
	# Плащ (полировка демо 8, п. 3): вариант — PropLibrary.CLOAK_VARIANT; оба на своей текстуре (mat: cloak)
	# Ткань ложится по видимой поверхности (полировка демо 9, п. 2: drape — PropPlacer.drape): пол, ступени, предметы
	# под ней; rigid — выше этого (м, в осях меша) жёстко (ком, полоса с гвоздя)
	"cloak": {"collide": Vector3.ZERO, "mat": "cloak", "low": true, "drape": true},
	"cloak_model": {"collide": Vector3.ZERO, "mat": "cloak", "low": true, "drape": true},
	"cloak_cloth": {"collide": Vector3.ZERO, "mat": "cloak", "low": true, "drape": true},
	# Брошенные носилки (полировка демо 9): две жерди и провисшая холстина, 2 × 0,6 м, низкие — перешагнуть
	"stretcher": {"collide": Vector3.ZERO, "model": "prop_stretcher", "low": true, "upright_only": true},
	# Груда тел в погребальных пеленах (подвал, куда сложили мёртвых; полировка демо 9 — одна модель вместо 12 тел)
	"corpse_pile": {"collide": Vector3(1.9, 0.8, 1.8), "model": "prop_corpse_pile", "stable": true},
	# Полотно, которым накрыли убитого: кладётся поверх тела-модели (Corpses: corpse_laid) в ту же точку
	"cover_cloth": {"collide": Vector3.ZERO, "flat": true, "drape": {"rigid": 0.03}},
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
	"ash_pile": {"collide": Vector3.ZERO, "low": true, "flat": true},
	"scorch_silhouette": {"collide": Vector3.ZERO, "on": ["wall"], "rot": "wall"},
	# Рука свисает с края крыши (одноэтажный дом, парапет на 4,5 м); растоптанная корзина
	"hand_hanging": {"collide": Vector3.ZERO, "on": ["wall"], "rot": "wall"},
	# Брошенная корзина — на боку (полировка демо 11: раньше сплющена неравномерным масштабом)
	"basket_crushed": {"collide": Vector3.ZERO, "model": "prop_basket", "low": true, "settle": true},
	"shroud_strip": {"collide": Vector3.ZERO, "flat": true, "drape": {"rigid": 0.03}},
	"burial_dust": {"collide": Vector3.ZERO, "mat": "dust", "flat": true},
	"table_overturned": {"collide": Vector3(1.1, 0.75, 0.65)},
	# Маленькие истории
	"shroud_pile": {"collide": Vector3.ZERO, "low": true, "drape": {"rigid": 0.03}},
	"graffiti_greek": {"collide": Vector3.ZERO, "on": ["wall"], "rot": "wall"},
	"rope_cut": {"collide": Vector3.ZERO, "on": ["over"]},
	"bucket": {"collide": Vector3.ZERO, "low": true},
	"toy_bird": {"model": "prop_toy_bird", "collide": Vector3.ZERO, "low": true},
	"toy_cart": {"model": "prop_toy_cart", "collide": Vector3.ZERO, "low": true},
	"hearth_embers": {"low": true, "collide": Vector3.ZERO,
		"smoke": [[Vector3(0, 0.13, 0), 0.23]],
		"glow": [[Vector3(0.05, 0.08, 0.0), 0.1, 0.8], [Vector3(-0.1, 0.07, 0.08), 0.07, 0.6], [Vector3(0.0, 0.1, -0.1), 0.06, 0.5]]},
	# Миска с недоеденным — модель prop_bowl, внутри похлёбка (bowl_stew)
	"bowl_food": {"collide": Vector3.ZERO, "model": "prop_bowl", "mm": true, "low": true, "also": [["bowl_stew", Vector3.ZERO, 0.0]]},
	"bowl_stew": {"collide": Vector3.ZERO, "contents": true, "mm": true},
	"ladder_fallen": {"collide": Vector3.ZERO, "low": true},
	# Цепочка ключей (scripts/key_chain.gd): лестница во дворе торговца — лежит (ladder_carry, её берут и несут на плече),
	# поставленная у обвала — прислонена к стене (ladder_leaning: низ в 1,2 м от стены, верх — над краем крыши)
	"ladder_carry": {"collide": Vector3.ZERO, "low": true, "rot": "fixed"},
	"ladder_leaning": {"collide": Vector3.ZERO, "on": ["wall"], "rot": "wall", "rest": false},
	# Бронзовый ключ от замка заставы (у мёртвого стражника, в кувшине, на крыше) и навесной замок на решётке
	"key": {"collide": Vector3.ZERO, "low": true},
	"padlock": {"collide": Vector3.ZERO, "on": ["over"], "rot": "fixed", "rest": false},
	# Зелень в щелях и на крышах
	"grass_tuft": {"collide": Vector3.ZERO, "mm": true, "low": true},
	"bush_small": {"collide": Vector3.ZERO},
	"herb_pot": {"collide": Vector3.ZERO, "on": ["roof"]},
	# Зелень
	"olive_tree": {"model": "prop_olive_tree", "collide": Vector3(0.845, 0.45, 0.845), "parts": [[Vector3(0.42, 2.0, 0.42), Vector3.ZERO]], "size": Vector3(0.845, 3.0, 0.845)},
	"fig_tree": {"collide": Vector3(0.5, 2.0, 0.5), "size": Vector3(0.7, 2.0, 0.7)},
	"pergola": {"collide": Vector3.ZERO},
	# Римское
	"shield": {"collide": Vector3.ZERO, "model": "prop_shield", "low": true, "settle": true},
	# Прислонён к стене или к крупному предмету (on: prop — к сундуку баррикады, полировка демо 9, п. 4)
	"shield_leaning": {"collide": Vector3.ZERO, "model": "prop_shield", "on": ["wall", "prop"], "rot": "wall", "lean": true},
	"spear_broken": {"collide": Vector3.ZERO, "model": "prop_spear", "low": true, "settle": true},
	"helmet": {"collide": Vector3.ZERO, "model": "prop_helmet", "low": true, "settle": true},
	"spear": {"collide": Vector3.ZERO, "model": "prop_spear", "on": ["wall"], "rot": "wall", "lean": true},
	"spear_fallen": {"collide": Vector3.ZERO, "model": "prop_spear", "low": true, "settle": true},
	"caliga": {"collide": Vector3.ZERO, "mm": true, "low": true},
		# Жаровни — модель prop_brazier (0,8 м). С огнём каждая одной записью несёт всё: огоньки (glow), настоящий тёплый
	# свет и треск огня (fire: свет [высота, яркость, радиус м], звук) и тень-пятно (blob). Опрокинутая — та же модель
	# на боку, без огня, с рассыпанными углями.
	"brazier_overturned": {"collide": Vector3.ZERO, "model": "prop_brazier", "blob": 0.6, "settle": true,
		"also": [["coals_scattered", Vector3(0.0, 0.012, 0.55), 0.0]]},
	"coals_scattered": {"collide": Vector3.ZERO, "low": true, "flat": true},
	"brazier_smoldering": {"stable": true, "collide": Vector3(0.6, 0.8, 0.6), "model": "prop_brazier", "blob": 0.7,
		"fire": {"at": Vector3(0.0, 0.79, 0.0), "size": 0.75, "dim": 0.6, "light": [1.6, 0.5, 6.5], "sound": "fire_crackle"}},
	"brazier": {"stable": true, "collide": Vector3(0.6, 0.8, 0.6), "model": "prop_brazier", "blob": 0.7,
		"fire": {"at": Vector3(0.0, 0.8, 0.0), "size": 1.0, "dim": 1.0, "light": [1.8, 1.0, 11.0], "sound": "fire_crackle"}},
	# Пост стражи у ворот Антонии (полировка демо 8, п. 7): караулка у стены крепости, скамья, стойка копий, кости на
	# столе; рогатки (стоят и опрокинуты), коновязь и корыто; щиты стоят стеной. parts — коробки коллизии частями
	# [размер, центр низа]; shell — внутрь ставят мебель (своя коробка мешает только частями)
	"guardhouse": {"collide": Vector3.ZERO, "on": ["wall"], "rot": "wall", "shell": true,
		"parts": [[Vector3(2.6, 2.3, 0.2), Vector3(0.0, 0.0, -0.1)], [Vector3(0.3, 2.2, 1.8), Vector3(-1.15, 0.0, -1.0)],
			[Vector3(0.3, 2.2, 1.8), Vector3(1.15, 0.0, -1.0)], [Vector3(2.8, 0.16, 2.06), Vector3(0.0, 2.22, -0.98)],
			[Vector3(0.14, 2.16, 0.14), Vector3(-1.2, 0.0, -3.0)], [Vector3(0.14, 2.16, 0.14), Vector3(1.2, 0.0, -3.0)]]},
	"bench": {"collide": Vector3(1.3, 0.45, 0.32)},
	"spear_rack": {"collide": Vector3.ZERO, "on": ["wall"], "rot": "wall"},
	"dice": {"collide": Vector3.ZERO, "on": ["table"]},
	"stakes": {"collide": Vector3(2.0, 0.9, 1.0)},
	"stakes_fallen": {"collide": Vector3(2.0, 0.6, 1.1), "settle": true},
	"hitching_rail": {"collide": Vector3(2.6, 1.1, 0.2), "collide_at": Vector3(0.0, 0.0, -0.35), "on": ["wall"], "rot": "wall"},
	"water_trough": {"collide": Vector3(1.4, 0.45, 0.5)},
	# Двери: кровавые отпечатки ладоней и царапины (на створке), мебель, которой заваливают дверь изнутри
	"blood_hands": {"collide": Vector3.ZERO, "on": ["wall"], "rot": "wall"},
	"curtain": {"collide": Vector3.ZERO, "mat": "wind"},
	"hide_screen": {"collide": Vector3.ZERO, "mat": "wind", "upright_only": true},
	"bronze_pan": {"collide": Vector3.ZERO, "on": ["wall"], "rot": "wall"},
	"latch_pin": {"collide": Vector3.ZERO, "on": ["wall"], "rot": "wall"},
	# Фасады: деревянная горница-балкон, навесы трёх цветов, решётка на окне, наружная лестница к горнице
	"balcony": {"collide": Vector3.ZERO, "on": ["wall"], "rot": "wall"},
	"awning_ochre": {"collide": Vector3.ZERO, "on": ["wall"], "rot": "wall"},
	"awning_blue": {"collide": Vector3.ZERO, "on": ["wall"], "rot": "wall"},
	"awning_red": {"collide": Vector3.ZERO, "on": ["wall"], "rot": "wall"},
	"window_grille": {"collide": Vector3.ZERO, "on": ["wall"], "rot": "wall"},
	"stair_ext": {"collide": Vector3(3.9, 3.3, 0.9), "collide_at": Vector3(0.3, 0.0, -0.45), "on": ["wall"], "rot": "wall"},
	"table_tipped": {"collide": Vector3.ZERO},
	"trunk": {"stable": true, "collide": Vector3(0.9, 0.41, 0.54), "surface": "table", "top": 0.41, "model": "prop_trunk",
		"upright_only": true},
	# Интерьер
	"stool": {"stable": true, "collide": Vector3.ZERO, "model": "prop_stool", "phys": true},
	"loom": {"model": "prop_loom", "model_yaw": 180.0, "model_at": Vector3(0, 0, -0.22), "collide": Vector3(1.41, 1.75, 0.44), "collide_at": Vector3(0, 0, -0.22), "on": ["wall"], "rot": "wall"},
	"oven": {"model": "prop_oven", "collide": Vector3(0.8, 0.6, 0.8)},
	"quern": {"model": "prop_quern", "collide": Vector3.ZERO},
	"draw_well": {"model":"prop_draw_well", "stable":true, "collide":Vector3(1.16,0.68,1.16)},
	"cedar_chest": {"model":"prop_cedar_chest", "stable":true, "collide":Vector3(1.46,0.91,0.92)},
	"reed_hamper": {"model":"prop_reed_hamper", "collide":Vector3.ZERO},
	"potter_cup": {"model":"prop_potter_cup", "collide":Vector3.ZERO, "low":true},
	"rotting_slats": {"collide":Vector3.ZERO, "on":["wall"], "rot":"wall"},
	"winch": {"model":"prop_winch", "collide":Vector3.ZERO, "on":["over"]},
	"handle": {"model":"prop_handle", "collide":Vector3.ZERO, "on":["over"]},
	"pail": {"model":"prop_pail", "collide":Vector3.ZERO, "on":["over"]},
	"cedar_lid": {"model":"prop_cedar_lid", "collide":Vector3.ZERO, "on":["over"]},
	"cedar_lining": {"collide":Vector3.ZERO, "on":["over"]},
	"well_dark": {"collide":Vector3.ZERO, "on":["over"]},
	"well_line": {"collide":Vector3.ZERO, "on":["over"]},
	"cistern": {"collide": Vector3(1.1, 0.5, 1.1), "stable": true},
	# Предметы с физикой (этап 5, scripts/phys_prop.gd): один черепок, камень для броска, камень в руке святого
	"shard_piece": {"collide": Vector3.ZERO, "phys": true, "low": true, "hold": {"grip": "palm", "at": Vector3.ZERO, "yaw": 0.0}},
	"stone_throw": {"collide": Vector3.ZERO, "phys": true, "low": true, "hold": {"grip": "palm", "at": Vector3.ZERO, "yaw": 0.0}},
	"stone_held": {"collide": Vector3.ZERO, "low": true},
	# Камень под светильником героя у места пробуждения (ставит уровень отдельным узлом, коллизия — его)
	"lamp_stone": {"collide": Vector3.ZERO},
	# Открытый оссуарий (маленькая история, CLAUDE.md §6): каменный ящик для костей, крышка сдвинута и лежит рядом,
	# внутри кости и череп (череп — модель, отдельным видом). Точка — у стены (задняя сторона ящика к +Z).
	# Череп лежит на костях: сдвиг, высота и поворот подобраны перебором по видимым мешам (касается костей в 12 точках,
	# ни во что не входит глубже 9 мм) — при правке меша оссуария или черепа подобрать заново
	"ossuary": {"model": "prop_ossuary", "collide": Vector3(0.62, 0.32, 0.32), "also": [["skull", Vector3(0.06, 0.1542, 0.0), 3.316]]},
	"skull": {"collide": Vector3.ZERO, "model": "prop_skull"},
	# Лагерь когорты (уровень 2). Моделей пока нет — простые формы scripts/camp_stubs.gd; файл data/props_camp.gd
	# (модели) дополняет эти строки сам (PropLibrary.registry). Палатка — вход к −Z; коллизию палаткам даёт уровень
	"tent": {"collide": Vector3.ZERO, "stable": true, "upright_only": true, "rot": "fixed"},
	"tent_closed": {"collide": Vector3.ZERO, "stable": true, "upright_only": true, "rot": "fixed"},
	"tent_fallen": {"collide": Vector3.ZERO, "stable": true, "upright_only": true, "rot": "fixed"},
	"tent_command": {"collide": Vector3.ZERO, "stable": true, "upright_only": true, "rot": "fixed"},
	# Столб — 3,1 м над землёй, перекладина 1,9 м на 2,45 м; начало координат — земля у столба
	"cross": {"collide": Vector3(0.17, 3.1, 0.17), "stable": true, "rot": "fixed", "rest": false},
	"hammer": {"collide": Vector3.ZERO, "low": true, "rest": false},
	"nail": {"collide": Vector3.ZERO, "low": true, "rest": false},
	"signum": {"collide": Vector3.ZERO, "low": true, "fell": true, "settle": true},
	"camp_altar": {"collide": Vector3(0.5, 1.0, 0.5), "stable": true, "upright_only": true},
	"anvil": {"collide": Vector3(0.44, 0.78, 0.44), "stable": true, "upright_only": true},
	# Костёр из поленьев в кругу камней: огонь и треск — как у жаровни
	"campfire": {"collide": Vector3(0.9, 0.35, 0.9), "stable": true, "upright_only": true,
		"smoke": [[Vector3(0.0, 0.7, 0.0), 0.35]],
		"fire": {"at": Vector3(0.0, 0.42, 0.0), "size": 1.5, "dim": 1.0, "light": [1.3, 1.25, 13.0], "sound": "fire_crackle"}},
}


## ─── Наборы (в данных уровня — "set:имя" вместо вида) ───────────────────────────
## Предметы относительно точки и поворота набора: [вид, сдвиг x, сдвиг z (в осях набора: −Z — «вперёд»),
## поворот ° относительно набора (null — по правилу реестра), {опции расстановщика}]. Расстановщик ставит каждый сам:
## опускает на землю, сдвигает от стен и друг от друга.
const SETS := {
	# Лагерь когорты (уровень 2): кузница, склад зерна, стена щитов у хозяйственных ворот, ужин у костра
	"camp_smithy": [["anvil", 0.0, 0.0, 10.0], ["brazier", -1.5, -0.3, 0.0], ["table", 1.7, 0.3, 90.0], ["bucket", 0.75, -0.75, null],
		["spear_fallen", 0.3, 1.2, 80.0], ["helmet", 1.7, 0.1, 120.0, {"on": "table"}], ["shield", -1.0, 1.3, 25.0]],
	"camp_granary": [["grain_sacks", 0.0, 0.0, 0.0], ["storage_jar", 1.35, 0.1, null], ["storage_jar", 1.9, 0.15, null], ["sack", -1.2, 0.2, null],
		["sack_fallen", -0.9, 1.25, 30.0], ["grain_spill", -0.2, 1.4, 20.0], ["basket_crushed", 1.2, 1.1, 70.0]],
	"camp_shields": [["stakes_fallen", -1.9, 0.2, 12.0], ["shield", -0.9, 0.9, 15.0], ["shield", 0.1, 1.2, 100.0], ["shield", 1.3, 0.7, 170.0],
		["stakes_fallen", 2.6, -0.3, -30.0], ["spear_broken", 0.6, 2.0, 35.0], ["helmet", -0.4, 2.1, 60.0], ["helmet", 1.9, 1.9, 200.0],
		["cloak", -3.0, 1.6, 40.0], ["blood_pool", 0.3, 0.3, 0.0]],
	"camp_hitching": [["hitching_rail", 0.0, 0.0, 0.0, {"on": "over"}], ["water_trough", 0.3, 1.0, 0.0], ["rope_coil", 2.0, 0.6, 0.0]],
	"camp_supper": [["cooking_pot", 0.95, 0.25, null], ["bowl_food", -0.9, 0.55, null], ["bowl_food", 0.35, 1.15, null], ["cup", -0.4, 1.0, null, {"on": "floor"}],
		["stool", 1.35, -0.75, null], ["mat", -1.35, -0.5, 60.0]],
	# Брошенный римский пост: тлеющая жаровня, щит на земле, шлем на боку, плащ (солдаты отступали к Антонии)
	"post": [["brazier_smoldering", 0.0, 0.0, 0.0], ["shield", 1.1, 0.9, 60.0], ["helmet", 0.9, -0.7, 140.0], ["cloak", -1.0, 0.8, 30.0]],
	# Тот же пост, но жаровня опрокинута
	"post_overturned": [["brazier_overturned", 0.0, 0.0, 120.0], ["cloak", -1.0, 0.9, 70.0]],
	# Стол менялы: весы, гири, светильник; монеты рассыпаны вокруг
	"money_changer": [["table", 0.0, 0.0, 0.0], ["scales", 0.0, 0.0, 0.0, {"on": "table"}], ["weights", 0.35, 0.1, 0.0, {"on": "table"}],
		["lamp_floor_lit", -0.35, -0.1, 30.0, {"on": "table"}], ["coins", 0.0, 1.0, 0.0], ["coins", 1.2, 0.3, 40.0], ["coins", -1.0, -0.6, 0.0]],
	# Пасхальный стол прерванной трапезы (на низком столе)
	# Низкий стол — модель prop_low_table 1,2 × 0,77 м; на нём всё через расстановщик (on: table, верх — по мешу)
	"seder_table": [["table_feast", 0.0, 0.0, 0.0],
		["matzah", -0.3, -0.14, 0.0, {"on": "table"}], ["matzah", 0.06, 0.2, 0.0, {"on": "table"}], ["matzah", 0.2, -0.12, 0.0, {"on": "table"}],
		["cup", -0.46, 0.2, 0.0, {"on": "table"}], ["cup", 0.46, 0.2, 0.0, {"on": "table"}], ["cup_spilled", 0.08, -0.2, 60.0, {"on": "table"}],
		["juglet", -0.2, 0.22, 0.0, {"on": "table"}], ["bitter_herbs", -0.04, -0.03, 0.0, {"on": "table"}], ["lamb_bones", 0.24, -0.02, 0.0, {"on": "table"}],
		["lamp_floor_lit", -0.45, -0.22, 90.0, {"on": "table"}], ["lamp_floor_lit", 0.44, -0.22, 270.0, {"on": "table"}]],
	# ─── Площадь у ворот Антонии (полировка демо 8, п. 7): пост римской стражи и «опоздавшие» (записка «Ворота») ───
	# Караулка у стены крепости (точка — у стены, «вперёд» — к стене): будка, скамья вдоль западной стенки, стол с
	# костями, кружками и опрокинутым светильником (застали врасплох), стойка копий на задней стене — два копья на месте,
	# остальные гнёзда пусты.
	"guard_post": [["guardhouse", 0.0, 0.0, 0.0, {"on": "wall", "side": Vector3(0, 0, -1)}],
		["bench", -0.78, 1.0, 90.0], ["table", 0.58, 1.15, 90.0],
		["dice", 0.55, 1.1, 0.0, {"on": "table"}], ["cup", 0.65, 1.45, 0.0, {"on": "table"}], ["cup", 0.5, 1.6, 0.0, {"on": "table"}],
		["cup_spilled", 0.5, 1.35, 70.0, {"on": "table"}], ["lamp_floor", 0.6, 0.8, 30.0, {"on": "table"}],
		["spear_rack", 0.45, 0.3, 0.0, {"on": "wall", "side": Vector3(0, 0, -1), "extra_wall": true}],
		["spear", 0.18, 0.3, 0.0, {"on": "wall", "side": Vector3(0, 0, -1), "extra_wall": true}],
		["spear", 0.54, 0.3, 0.0, {"on": "wall", "side": Vector3(0, 0, -1), "extra_wall": true}]],
	# Баррикада полукругом перед воротами (точка — середина створок у стены): перевёрнутые столы, сундуки, мешки — посередине
	# прорвана; щиты: один прислонён к западному сундуку, три лежат плашмя (полировка демо 9: щит сам не стоит —
	# «стена щитов» стоймя убрана), сломанные копья, шлемы, плащ — у её южного края
	"gate_barricade": [["trunk", -5.31, 1.42, -75.0], ["table_overturned", -4.21, 3.54, -50.0], ["sack", -2.75, 4.76, 20.0], ["sack", -2.06, 5.1, 70.0], ["sack", 2.32, 4.98, null], ["table_overturned", 4.21, 3.54, 50.0], ["trunk", 5.31, 1.42, 75.0],
		["shield_leaning", -4.5, 1.6, null, {"on": "prop"}], ["shield", -3.2, 6.7, 15.0], ["shield", -2.1, 7.1, 70.0], ["shield", -4.5, 7.2, 160.0],
		["spear_broken", -1.6, 6.2, 30.0], ["spear_broken", 3.6, 6.6, 110.0], ["helmet", -1.2, 7.4, 40.0], ["helmet", 4.4, 5.6, 200.0],
		["cloak", 2.5, 6.9, 20.0]],
	# Завал в щели между стеной у ворот Антонии и скалой (землетрясение): во всю ширину щели и в рост — телега на боку
	# поперёк, над ней брусья крест-накрест (упёрты в стену и в скалу), перед ней ящики, щиты прислонены к ящикам.
	# Точка — южное устье щели, −Z — на север. В концовке уровня 1 герой разбирает его сам (scripts/breakout.gd).
	"gap_barricade": [["cart_side", 0.0, -0.66, 0.0, {"no_shift": true, "scale": 0.8}],
		["gap_beam_a", 0.0, 0.2, 0.0, {"solo": true}], ["gap_beam_b", 0.0, 0.08, 0.0, {"solo": true}], ["gap_beam_c", 0.0, -0.06, 0.0, {"solo": true}],
		["crate", -0.57, 0.56, 4.0, {"no_shift": true}], ["crate", -0.57, 0.56, -7.0, {"on": "stack"}],
		["crate", 0.5, 0.55, -5.0, {"no_shift": true}],
		["sack", -0.03, 0.5, 0.0, {"no_shift": true}],
		["shield_leaning", -0.5, 1.0, null, {"on": "prop"}], ["shield_leaning", 0.5, 1.05, null, {"on": "prop"}],
		["spear_broken", -0.9, 1.9, 70.0]],
	# Жаровни у ворот: по две с каждой стороны створок, одна опрокинута
	"gate_braziers": [["brazier", -2.9, 1.5, 0.0], ["brazier", -3.3, 2.7, 0.0], ["brazier", 2.9, 1.5, 0.0], ["brazier_overturned", 3.4, 2.8, 120.0]],
	# Рогатки поперёк подхода от N4 (точка — середина подхода): две стоят по краям, две опрокинуты и сдвинуты в проход
	"gate_stakes": [["stakes", -3.6, 0.2, 0.0], ["stakes", 3.8, 0.0, 0.0], ["stakes_fallen", -1.2, -0.9, 30.0], ["stakes_fallen", 1.9, 1.0, -40.0]],
	# Коновязь у стены дома (точка — у стены, «вперёд» — к стене): брус с обрывками верёвок, корыто с водой, лошадей нет
	"hitching": [["hitching_rail", 0.0, 0.0, 0.0], ["water_trough", 0.0, 1.0, 0.0], ["rope_coil", 1.6, 0.7, 0.0]],

	# ─── Наполненность (полировка демо 8, п. 6) ───
	# ─── Рынок (полировка демо 9, п. 6): лоток-модель (stall) и товар по рядам. Точка — середина лотка; «вперёд» (−Z)
	# — к проходу. Прилавок 2,4 × 1,15 м, верх ~0,67 м; стопки — у концов лотка (x ±1,55)
	# Фруктовый ряд: ящики на прилавке и рядком у ног, корзины гранатов и смокв
	"fruit_stall": [["stall", 0.0, 0.0, 0.0], ["fruit_crate", -0.75, 0.05, 0.0, {"on": "table"}], ["basket_pomegranates", -0.05, 0.1, 0.0, {"on": "table"}], ["fruit_crate", 1.6, 0.1, 90.0], ["fruit_crate", 1.6, 0.75, 92.0],
		["basket_figs", -1.6, 0.15, 0.0], ["fruit_crate", -1.65, -0.45, 80.0]],
	# Голубиный ряд (у загона ягнят): клетки по одной — две на прилавке и по одной у ног на концах (полировка демо 11: без
	# стопок)
	"dove_stall": [["stall", 0.0, 0.0, 0.0], ["dove_cage", -0.55, 0.05, 0.0, {"on": "table"}], ["dove_cage", 0.4, 0.05, 6.0, {"on": "table"}],
		["dove_cage", 1.6, 0.1, 90.0], ["dove_cage", -1.6, 0.1, 86.0]],
	# Рыбный ряд: две корзины вяленой рыбы на прилавке, третья у ног
	"fish_stall_b": [["stall", 0.0, 0.0, 0.0], ["fish_basket", -0.55, 0.05, 0.0, {"on": "table"}], ["fish_basket", 0.45, 0.05, 8.0, {"on": "table"}],
		["fish_basket", 1.6, 0.05, 90.0], ["basket", -1.6, 0.1, null]],
	# Днём на площади вступления: ящик с плодами и корзина рыбы на прилавке (товар без лотка — Intro)
	"fish_day_stall": [["stall", 0.0, 0.0, 0.0], ["fruit_crate", -0.75, 0.05, 0.0, {"on": "table"}], ["fish_basket", 0.3, 0.05, 0.0, {"on": "table"}],
		["fruit_crate", 1.6, 0.1, 90.0], ["basket_figs", -1.6, 0.15, 0.0]],
	# Ряд с зерном и кувшинами (кувшинов немного): мешки у концов, корзина и кувшинчик на прилавке, зерно просыпано
	"grain_stall": [["stall", 0.0, 0.0, 0.0], ["basket", 0.5, 0.05, 0.0, {"on": "table"}], ["jug_small", -0.35, 0.1, null, {"on": "table"}],
		["sack", 1.55, -0.05, null], ["sack", 1.62, 0.5, 30.0], ["sack", -1.55, 0.1, null], ["jug_large", -1.62, -0.45, null],
		["grain_spill", 1.1, -0.85, 0.0]],
	# После паники (полировка демо 11: лотки не опрокидываются — стоят брошенные, товар рассыпан рядом). Точка и поворот —
	# те же, что у дневного лотка. Фруктовый: ящик и корзина остались на прилавке, второй ящик у ног, плоды по плитам,
	# кувшинчик опрокинут, корзина на боку
	"fruit_abandoned": [["stall", 0.0, 0.0, 0.0], ["fruit_crate", -0.75, 0.05, 0.0, {"on": "table"}], ["basket_pomegranates", 0.1, 0.1, 0.0, {"on": "table"}],
		["fruit_crate", 1.6, 0.1, 90.0], ["basket_crushed", -1.6, 0.0, 30.0], ["fruit", 0.2, -0.95, 0.0], ["fruit", 0.95, -1.25, 0.0],
		["fruit", -0.45, -1.1, 0.0], ["jug_small_tipped", -0.9, -0.85, 60.0]],
	# Зерновой: корзина и совок на прилавке, мешок повален, зерно по плитам, кувшин разбит (черепки и тёмное пятно)
	"grain_abandoned": [["stall", 0.0, 0.0, 0.0], ["basket", 0.5, 0.05, 0.0, {"on": "table"}], ["scoop", -0.2, 0.0, 40.0, {"on": "table"}],
		["sack", -1.55, 0.0, null], ["sack_fallen", 1.6, -0.5, 20.0], ["grain_spill", 0.7, -0.95, 0.0], ["grain_spill", -0.6, -1.0, 70.0],
		["shards", -0.1, -0.9, 30.0], ["wine_pool", 0.15, -1.2, 10.0]],
	# Голубиный: одна клетка на прилавке, вторая раскрыта (пустая), у ног — клетка и раскрытая, корзина на боку
	"dove_abandoned": [["stall", 0.0, 0.0, 0.0], ["dove_cage", -0.55, 0.05, 0.0, {"on": "table"}], ["dove_cage_open", 0.4, 0.05, 6.0, {"on": "table"}],
		["dove_cage", 1.6, 0.1, 90.0], ["dove_cage_open", -1.6, 0.0, 70.0], ["basket_crushed", 0.6, -0.9, 30.0]],
	# ─── Рынок плотнее (полировка демо 10): ряды по товару. Точка — середина ряда у стены или опоры («вперёд», −Z, —
	# к проходу), ряд тянется вдоль оси x набора. Всё, что ниже, — не глубже ~1,3 м (между опорами ряды по 1,1–1,4 м)
	# Ящики стопками: два ящика друг на друге, рядом ящик с плодами на ящике
	"crate_stacks": [["crate", -0.34, 0.0, 0.0], ["crate", -0.34, 0.0, 4.0, {"on": "stack"}], ["crate", -0.34, 0.0, -2.0, {"on": "stack"}],
		["crate", 0.34, 0.02, -3.0], ["fruit_crate", 0.34, 0.02, 0.0, {"on": "stack"}]],
	# Товар у ног перед лотком (полоса ~0,45 м между прилавком и проходом): корзины с плодами, кувшинчик
	"front_goods": [["basket_figs", -0.7, 0.0, 0.0], ["jug_small", 0.05, 0.05, null], ["basket_pomegranates", 0.75, 0.0, 0.0]],
	# Кучка товара между рядами: большой кувшин, мешок, корзина
	"goods_cluster": [["jug_large", 0.0, 0.0, null], ["basket", 0.55, 0.05, null], ["sack", -0.5, 0.0, null]],
	# Узкий ряд у опоры (между опорой и проходом ~0,8 м, 5,4 м вдоль): ящики, корзины, мешки, кувшин — не глубже 0,55 м
	"narrow_row": [["crate", -2.35, 0.0, 90.0], ["crate", -2.35, 0.0, 93.0, {"on": "stack"}], ["basket", -1.6, 0.05, null],
		["basket_pomegranates", -0.85, 0.05, 0.0],
		["sack", -0.25, 0.05, 0.0], ["sack", 0.2, 0.08, 20.0], ["fruit_crate", 0.95, 0.02, 0.0], ["jug_large", 1.7, 0.05, null],
		["basket_figs", 2.35, 0.05, 0.0]],
	# Лотки между опорами (ряд 1,15–1,3 м): то же, но у концов только рядом, без вещей позади и впереди
	"fruit_stall_b": [["stall", 0.0, 0.0, 0.0], ["fruit_crate", -0.75, 0.05, 0.0, {"on": "table"}], ["basket_pomegranates", -0.05, 0.1, 0.0, {"on": "table"}],
		["fruit_crate", 1.6, 0.05, 90.0], ["basket_figs", -1.6, 0.1, 0.0], ["fruit", 0.6, -0.75, 0.0]],
	"grain_stall_b": [["stall", 0.0, 0.0, 0.0], ["basket", 0.5, 0.05, 0.0, {"on": "table"}], ["scoop", -0.1, 0.0, 40.0, {"on": "table"}],
		["jug_small", -0.45, 0.1, null, {"on": "table"}], ["sack", 1.55, 0.0, null], ["sack", -1.55, 0.05, null], ["grain_spill", 0.9, -0.85, 0.0]],
	# Плоды россыпью у ног: ящики и корзины низким рядом (2,6 м)
	"fruit_heap": [["fruit_crate", -0.95, 0.0, 0.0], ["basket_pomegranates", -0.25, 0.05, 0.0], ["basket_figs", 0.35, 0.0, 0.0],
		["fruit_crate", 1.12, 0.02, 3.0], ["fruit", 0.05, -0.5, 0.0], ["fruit", -0.6, -0.45, 0.0]],
	# Винно-масляный ряд: стойка амфор, большие кувшины по краям, кувшинчики впереди
	"wine_row": [["amphora_rack", 0.0, 0.0, 0.0], ["jug_large", 1.15, 0.0, null], ["jug_large", -1.12, 0.02, null],
		["jug_small", -1.2, -0.42, null], ["jug_small", 1.18, -0.45, null]],
	# Лоток вина и масла: кувшинчики на прилавке, большие кувшины у концов
	"wine_stall": [["stall", 0.0, 0.0, 0.0], ["jug_small", -0.6, 0.1, null, {"on": "table"}], ["jug_small", -0.2, 0.15, null, {"on": "table"}],
		["jug_small", 0.55, 0.05, null, {"on": "table"}], ["jug_large", 1.55, 0.0, null], ["jug_large", -1.55, 0.05, null]],
	# Брошено (полировка демо 11: стойка стоит): две амфоры разбиты — черепки и пятно вина впереди, кувшин опрокинут
	"wine_fallen": [["amphora_rack", 0.0, 0.0, 0.0], ["shards", 0.35, -0.55, 0.0], ["shards", -0.45, -0.7, 70.0],
		["wine_pool", 0.1, -0.95, 8.0], ["jug_large_tipped", 1.2, -0.3, 100.0], ["jug_small", -1.2, -0.42, null]],
	# То же у стены площади (кувшины по краям, один опрокинут)
	"wine_fallen_fwd": [["amphora_rack", 0.0, 0.0, 0.0], ["shards", 0.35, -0.6, 0.0], ["shards", -0.5, -0.75, 70.0],
		["wine_pool", 0.1, -1.0, 8.0], ["jug_large", 1.15, 0.0, null], ["jug_large_tipped", -1.25, -0.4, 250.0], ["jug_small_tipped", 0.9, -0.8, 30.0]],
	# Зерновой ряд: три открытых мешка (пшеница, чечевица, нут), по бокам мешки и корзина, совок, просыпанное зерно
	"grain_row": [["grain_sacks", 0.0, 0.0, 0.0], ["sack", 0.98, 0.15, null], ["sack", 0.95, -0.3, 40.0], ["basket", -1.0, 0.05, null],
		["scoop", -0.95, -0.45, 30.0], ["grain_spill", 0.2, -0.85, 0.0]],
	# Брошено: мешки повалены, зерно рассыпано по плитам
	"grain_fallen": [["grain_sacks", 0.0, 0.0, 0.0], ["sack_fallen", 1.05, -0.1, 20.0], ["sack_fallen", -1.05, 0.0, 200.0],
		["grain_spill", 1.3, -0.75, 0.0], ["grain_spill", 0.2, -1.0, 70.0], ["grain_spill", -1.0, -0.7, 140.0], ["scoop", 0.6, -1.1, 110.0]],
	# То же у стены площади (перед нишей в стене — её не закрывать): мешки повалены по сторонам, зерно по плитам
	"grain_fallen_wall": [["grain_spill", 0.0, -0.25, 0.0], ["sack_fallen", 1.6, -0.9, 20.0], ["sack_fallen", -1.6, -0.85, 200.0],
		["grain_spill", 1.5, -1.4, 0.0], ["grain_spill", 0.3, -1.05, 70.0], ["grain_spill", -1.4, -1.3, 140.0], ["scoop", 0.5, -1.35, 110.0]],
	# Тканевый ряд: две стопки ковров на помостах, один ковёр развёрнут перед ними — показать узор
	"cloth_row": [["rug_stack", -0.85, 0.0, 0.0], ["rug_stack", 0.85, 0.05, 180.0], ["rug_unrolled_red", 0.0, -1.1, 92.0]],
	# Брошено: одна стопка, остальные ковры раскатаны по плитам
	"cloth_fallen": [["rug_stack", -0.85, 0.0, 0.0], ["rug_unrolled_blue", 0.75, -0.55, 80.0], ["rug_unrolled_red", -0.55, -1.15, 100.0]],
	# Хлебный ряд: два низких стола с лепёшками и маслинами, мешок муки и корзина
	"bread_row": [["bread_table", -0.65, 0.0, 0.0], ["bread_table", 0.65, 0.02, 180.0], ["sack", -1.55, 0.05, null], ["basket", 1.6, 0.05, null]],
	# Брошено: столы стоят, хлеб на земле, корзина на боку (полировка демо 11: без опрокинутого стола)
	"bread_fallen": [["bread_table", 0.8, 0.0, 0.0], ["bread_table", -0.65, 0.02, 180.0], ["bread_ground", -0.6, -0.75, 0.0],
		["bread_ground", 0.35, -0.85, 130.0], ["bread_ground", -1.5, -0.35, 60.0], ["basket_crushed", 1.75, -0.2, 30.0]],
	# Товар у лотка: мешки с зерном, корзина с плодами, кувшин
	"market_goods": [["sack", 0.0, 0.0, null], ["sack", 0.5, 0.15, null], ["basket_figs", -0.6, 0.1, 0.0], ["jug_large", 0.25, 0.7, null]],
	"market_goods_small": [["sack", 0.0, 0.0, null], ["basket_pomegranates", 0.6, 0.0, 0.0], ["jug_small", -0.45, 0.2, null]],
	# Кладовая: большие кувшины, мешки, корзины, кувшинчик (полировка демо 9: каменный сосуд убран — «непонятная штука»
	# у прохода к лестнице в подвал) — вдоль стены (точка — у стены, «вперёд» — к стене)
	"storeroom": [["storage_jar", -0.9, 0.35, null], ["storage_jar", -0.35, 0.3, null], ["sack", 0.25, 0.3, null], ["sack", 0.75, 0.35, null],
		["basket", 1.25, 0.4, null], ["jug_large", -0.6, 0.95, null], ["juglet", 0.5, 0.95, null], ["basket", 0.0, 1.1, null]],
	# Угол бедной жилой комнаты: тюфяк, свёрнутая циновка, подушка, корзина, кувшинчик, миска
	"living_corner": [["mattress", 0.0, 0.5, 90.0], ["mat_rolled", -1.0, 0.3, null], ["pillow", 0.1, 0.0, null],
		["basket", 1.0, 0.3, null], ["juglet", 1.0, 0.85, null], ["bowl_food", -0.6, 1.2, null]],
	# Посуда гончара сохнет на циновке: горшки, кувшинчики, стопки мисок (до 4)
	"pottery_drying": [["mat", 0.0, 0.0, 90.0], ["cooking_pot", -0.55, -0.15, null], ["cooking_pot", -0.2, 0.2, null], ["juglet", 0.15, -0.2, null],
		["juglet", 0.35, 0.15, null], ["bowl_clay", 0.65, -0.15, null], ["bowl_clay", 0.65, -0.15, null, {"on": "stack"}],
		["bowl_clay", 0.65, -0.15, null, {"on": "stack"}], ["bowl_clay", -0.6, 0.3, null]],
	# Очаг во дворе: горшок у углей, стопка мисок, кувшинчик
	"hearth_ware": [["cooking_pot", 0.0, 0.0, null], ["bowl_clay", 0.45, 0.1, null], ["bowl_clay", 0.45, 0.1, null, {"on": "stack"}],
		["juglet", -0.35, 0.2, null]],
	# Кухонная утварь на столе: горшок, миски стопкой, кувшинчик, погасший светильник
	"table_ware": [["cooking_pot", -0.3, 0.0, null, {"on": "table"}], ["bowl_clay", 0.1, 0.1, null, {"on": "table"}],
		["bowl_clay", 0.1, 0.1, null, {"on": "stack"}], ["juglet", 0.35, -0.12, null, {"on": "table"}],
		["oil_lamp", 0.3, 0.18, null, {"on": "table"}]],
	# Брошенная повозка и мёртвый осёл у ворот Антонии (точка — повозка): поклажа рассыпана — мешок повален, корзина
	# на боку, зерно, кувшинчик опрокинут
	"cart_abandoned": [["cart", 0.0, 0.0, 0.0], ["donkey_dead", 0.4, -2.0, 15.0], ["sack_fallen", -1.5, -0.9, 40.0],
		["basket_crushed", 1.6, -1.0, 120.0], ["grain_spill", -1.0, -1.5, 30.0], ["jug_small_tipped", 1.2, 1.0, 70.0]],
	# Завал изнутри у заколоченной двери (видно в щель): опрокинутый столик, сундук, большой кувшин, табурет на боку
	"barricade": [["table_tipped", 0.0, 0.25, 0.0], ["trunk", 0.3, -0.4, 17.0], ["jug_large", -0.55, -0.3, 0.0]],
}


## ─── Тела (scripts/corpse_placer.gd, запекание — tools/models/bake_corpses.gd) ────
## variant — индекс набора углов в CorpsePlacer.LIMBS, anchor — ориентир у порога.
const POSES := {
	"quiet": {"variant": 1, "desc": "рука вдоль тела"},
	"turned": {"variant": 2, "desc": "голова к плечу"},
	"fallen": {"variant": 3, "desc": "ничком"},
	"loose": {"variant": 4, "desc": "рука в сторону"},
	"folded": {"variant": 5, "desc": "нога согнута"},
	"still": {"variant": 6, "desc": "на спине"},
	"supine": {"variant": 13, "desc": "навзничь"},
	"side": {"variant": 14, "desc": "голова набок"},
	"curled": {"variant": 15, "desc": "руки у бёдер"},
	"sprawled": {"variant": 7, "desc": "раскинувшись на спине"},
	"dying_end": {"variant": 8, "desc": "вытянувшись"},
	"laid": {"variant": 9, "desc": "уложен на спину"},
	"collapse": {"variant": 10, "desc": "ничком, руки в стороны"},
	"hit_collapse": {"variant": 11, "desc": "ничком"},
	"doorway": {"variant": 12, "anchor": "doorway", "desc": "в проёме"},
	# Волокут за щиколотки (лагерь): ноги на весу, руки тянутся за головой. Лежать в этой позе нельзя
	"dragged": {"variant": 16, "desc": "волокут за ноги"},
}

## Как погиб → позы (по порядку; берётся первая).
const DEATHS := {
	"trampled": ["collapse"],
	"beaten": ["supine", "side"],
	"wall": ["quiet"],
	"doorway": ["doorway"],
	"curled": ["curled", "side"],
	"fled": ["collapse", "side"],
	"laid": ["laid"],
	"stairs": ["supine"],
}

## Что лежит вокруг тела (story у тела в данных уровня): pool — лужа под головой ("head") или телом ("body");
## splash — брызги на ближайшей стене (до SPLASH_REACH м); drag — полоса волочения [направление °, длина м];
## item — предмет рядом (камень, щит, корзина) — через расстановщик предметов.
const SPLASH_REACH := 1.6
