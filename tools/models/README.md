# Конвейер моделей и анимаций (Meshy → Mixamo → Godot)

Скрипты, которыми собраны `models/*.glb` и `animations/*.glb`. Нужны, когда появятся новые персонажи (сотник, центурион, Безумец…) или новые анимации. Godot эту папку не видит (`tools/.gdignore`).

Нужно: Blender 4.x (`apt install blender python3-numpy`; скрипты запускаются в его Python), для `lowpoly.py` — обычный Python с `trimesh`, `pymeshlab`, `Pillow`. Исходники (GLB из Meshy, FBX из Mixamo) в репозиторий не кладём — они большие; храним у себя.

## Шаги

1. **Упростить модель из Meshy:** `python3 lowpoly.py <папка> <имя> <рост_м> 1800` — берёт `<папка>/src/<имя>.glb`, ставит на землю, масштабирует до роста, упрощает до заданного числа треугольников с сохранением UV, текстура 128×128. Люди с декабря 2026 — 5000 треугольников и `TEX=256` для `export_model.py`; всех (и героя) ригует `rig_glb.py` от прежнего `townsman.glb` (кости Mixamo). Для Mixamo выгрузить OBJ + текстуру 512×512 в zip.
2. **Mixamo:** загрузить zip, авториг, скачать анимации **FBX Binary, With Skin, 30 fps** (In Place не обязателен — скрипт сам уберёт дрейф). Длинные одежды Mixamo не риггает → шаг 3.
3. **Риг одежды без Mixamo:** `blender -b -P rig_saint.py -- <любая анимация героя With Skin>.fbx <модель>.obj <out>.blend <report>.json` — скелет героя двигается под суставы модели (по росту, кистям, стопам, голове), ориентации костей не меняются; веса — «тепловые» в Blender на копии сетки со слитыми швами UV.
3б. **Риг без FBX из Mixamo:** `blender -b -P rig_glb.py -- models/townsman.glb <модель>.obj <out>.blend <report>.json` — то же, что `rig_saint.py`, но скелет берётся из готовой модели игры (кости Mixamo); текстура упаковывается в `.blend`. Так сделаны `soldier`, `old_man`, `matron`, `merchant`. Blender 4.0 из apt + `python3-numpy`.
3в. **Длинное покрывало и широкая юбка** (так сделана `saint_c`): `python3 clean_robe.py <meshy>.glb <out>.glb <рост>` — вырезать невидимое нутро до `lowpoly.py`; `lowpoly.py` — и для вырезанной, и для целой; `PROXY_OBJ=<целая lp.obj> rig_glb.py …` (на вырезанной «тепловые» веса не считаются); затем `blender -b -P robe_weights.py -- <in>.blend <out>.blend`.
4. **Модель → GLB:** `blender -b -P export_model.py -- <src.fbx|src.blend> models/<имя>.glb <имя> <рабочая_папка>` — сбрасывает позу, запекает поворот Mixamo, добавляет кость `Root`, текстура 128×128 nearest, ≤ 4 кости на вершину.
5. **Анимации → GLB:** список — `anims.json` (`[папка, файл FBX, имя, loop|once|pose, описание]`), затем `blender -b -P export_anims.py -- <папка с FBX> anims.json animations/ manifest.json` (переменная `ONLY=имя1,имя2` — только эти). Циклы — на месте, без повтора последнего кадра; разовые — перемещение в `Root`.
   Шестое поле `"ground"` в строке `anims.json` — запись сделана на возвышении: опустить так, чтобы в первом кадре стопы стояли на земле. Зеркальная копия (бросок левой вместо правой): `blender -b -P mirror_anim.py -- <in.glb> <out.glb> <имя>`.
5б. **Анимация из Quaternius UAL1** (свой скелет, CC0): `python3 tools/models/extract_quaternius.py <имя> animations/<имя>.glb` — без Blender; в `.import` — `retarget/bone_map` = `res://models/quaternius_bone_map.tres` (образец — `animations/kneel_fix.glb.import`).
6. **Проверка:** `verify_glb.py` (суставы GLB совпадают с FBX), `render_anim.py` (кадры анимации на модели в Blender). Таблицу `animations/README.md` пересобрать из `manifest.json`.

## Подводные камни (уже учтены)

- Mixamo отдаёт персонажа в сантиметрах при росте в метрах: FBX импортировать с `global_scale=100`.
- В Godot `:` в именах костей превращается в `_` (`mixamorig_Hips`) — в `mixamo_bone_map.tres` имена уже с `_`.
- glTF без skin Godot импортирует просто узлами (без Skeleton3D) — поэтому в каждом файле анимации есть 1 треугольник `anim_skin`.
- «Тепловые» веса Blender не считаются на сетке, порезанной по швам UV (каждый кусок — отдельный остров), — веса считаем на копии со слитыми вершинами и переносим обратно.
- `lowpoly.py`: pymeshlab пишет в `work_<имя>/lp.obj.mtl` строку `map_Kd dummy.png` — перед `rig_saint.py` заменить на `map_Kd tex.png`, иначе модель выйдет белой.
- Godot не переимпортирует файл, если поменялся только `mixamo_bone_map.tres`: удалить `.godot/imported` или поменять `.import`.
- `paint_face.gd` — рисует глаза и рот на текстуре лица модели Meshy (у `townsman` лицо без глаз, в крупном плане вестника это видно): находит текселы по точкам лица в позе покоя и красит их тёмным. Запуск и параметры — в шапке скрипта. Текселы лица грубые (~1,5–2 см), поэтому глаз — один-два тёмных текселя. Горожанку не рисовали: лицо под покрывалом, на текстуре не нашлось соответствия глазам.
- **Ангел** — свой скелет, без Blender: `python3 tools/models/rig_angel.py` дописывает кости и веса в `models/angel_*.glb` (можно запускать повторно), `--check <папка>` — проверка сгибов.
