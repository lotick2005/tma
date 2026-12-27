extends RefCounted
## Реестр звуков (CLAUDE.md §5) — все звуки игры по именам, в одном месте. Читает AudioManager.
##
## Каждая строка — один звук. У звука ЛИБО файл ("file"), ЛИБО процедурная заглушка ("synth" —
## имя функции в scripts/sound_synth.gd, генерируется при старте).
## Заменить заглушку записью — одна строка: вместо "synth": "birds" пишешь "file": "res://audio/birds.ogg"
## (несколько вариантов — массив: "file": ["res://audio/step_stone_1.ogg", "res://audio/step_stone_2.ogg"]).
## Для браузера — только .ogg; всё, что звучит из точки в мире, — моно. Автора и лицензию — в audio/CREDITS.md.
##
## Поля:
##   bus      — шина: Ambience, SFX, Voices, Angel, Music;
##   db       — громкость, дБ;
##   loop     — зациклен (у файлов включается при загрузке; длинный фон зацикливает слой с кроссфейдом);
##   variants — сколько вариантов сгенерировать заглушкой (при каждом проигрывании берётся случайный);
##   unit     — расстояние, м, на котором 3D-звук звучит в полную силу (дальше тише);
##   range    — дальше этого, м, 3D-звук не слышен;
##   pitch    — случайный разброс высоты при проигрывании (0,05 = ±5 %);
##   db_rand  — случайный разброс громкости, ±дБ;
##   reverb_gain — доля звука в эхо зон (1 по умолчанию; ровный фон вроде огня — меньше, чтобы эхо не гудело);
##   occl_db  — насколько тише за стеной, дБ (по умолчанию SoundEmitter.OCCLUDED_DB, −6).
##   new      — новая запись вместо прежней: словарь полей, которые ложатся поверх («file» и, если надо, «db», «pitch»…);
##   was      — у звука, которого раньше не было: что игра играла на этом месте, [имя, opts], или [] — тишина.
## new и was нужны кнопке «Звуки: новые / старые» (панель 0, «Звук»; AudioManager.new_sounds): выключен — всё как до 24.12.
## Варианты берутся случайно, но один и тот же не звучит дважды подряд.
##
## Баланс (доделка 5-5) — по замерам, а не на слух: docs/audio_levels.md (громкость файлов) и
## tools/audio/mix_table.py (что получается у слушателя: файл + db + затухание по расстоянию).
## Лестница от тихого к громкому, дБFS у слушателя: ветер −43 · фон тьмы −38 (волны до −22) · дыхание −36…−34 ·
## свои шаги −33 (ходьба) / −32 (бег): не выше фона больше чем на 6 дБ (доделка 6, пункт 7) · напев святого (фраза) вплотную −16, 2,5 м −20, 6 м −28, 12–15 м −35…−38 (полировка демо 3) · шарканье святого с 8 м −42 · базар днём −37 · паника −27 ·
## удары, кувшин, крик вблизи −21…−17 · удар по голове −12. Меняешь файл — пересчитай db на ту же разницу.

const _STEPS_STONE := [
	"res://audio/steps_stone_01.ogg", "res://audio/steps_stone_02.ogg", "res://audio/steps_stone_03.ogg",
	"res://audio/steps_stone_04.ogg", "res://audio/steps_stone_05.ogg", "res://audio/steps_stone_06.ogg",
	"res://audio/steps_stone_07.ogg", "res://audio/steps_stone_08.ogg", "res://audio/steps_stone_09.ogg",
	"res://audio/steps_stone_10.ogg", "res://audio/steps_stone_11.ogg", "res://audio/steps_stone_12.ogg",
]
const _STEPS_STONE_RUN := [
	"res://audio/steps_stone_run_01.ogg", "res://audio/steps_stone_run_02.ogg", "res://audio/steps_stone_run_03.ogg",
	"res://audio/steps_stone_run_04.ogg", "res://audio/steps_stone_run_05.ogg", "res://audio/steps_stone_run_06.ogg",
]
const _STEPS_STAIRS := [
	"res://audio/steps_stairs_01.ogg", "res://audio/steps_stairs_02.ogg", "res://audio/steps_stairs_03.ogg",
	"res://audio/steps_stairs_04.ogg", "res://audio/steps_stairs_05.ogg", "res://audio/steps_stairs_06.ogg",
	"res://audio/steps_stairs_07.ogg", "res://audio/steps_stairs_08.ogg", "res://audio/steps_stairs_09.ogg",
	"res://audio/steps_stairs_10.ogg",
]
const _BREATH_RUN := [
	"res://audio/breath_run_01.ogg", "res://audio/breath_run_02.ogg", "res://audio/breath_run_03.ogg",
	"res://audio/breath_run_04.ogg", "res://audio/breath_run_05.ogg",
]
const _BREATH_TIRED := [
	"res://audio/breath_tired_01.ogg", "res://audio/breath_tired_02.ogg", "res://audio/breath_tired_03.ogg",
	"res://audio/breath_tired_04.ogg", "res://audio/breath_tired_05.ogg", "res://audio/breath_tired_06.ogg",
	"res://audio/breath_tired_07.ogg",
]
const _BREATH_CALM := ["res://audio/breath_calm_01.ogg", "res://audio/breath_calm_02.ogg"]

## Второй набор записей (доработка 4в): варианты одного звука, имя_01…NN.ogg.
const _SCREAM_MAN := [
	"res://audio/scream_man_01.ogg", "res://audio/scream_man_02.ogg", "res://audio/scream_man_03.ogg",
	"res://audio/scream_man_04.ogg", "res://audio/scream_man_05.ogg", "res://audio/scream_man_06.ogg",
]
const _GRAB := [
	"res://audio/grab_01.ogg", "res://audio/grab_02.ogg",
]
const _BODY_FALL := [
	"res://audio/body_fall_01.ogg", "res://audio/body_fall_02.ogg", "res://audio/body_fall_03.ogg",
]
const _THUD_FAR := [
	"res://audio/thud_far_01.ogg", "res://audio/thud_far_02.ogg",
]
const _GASP_WAKE := [
	"res://audio/gasp_wake_01.ogg", "res://audio/gasp_wake_02.ogg", "res://audio/gasp_wake_03.ogg",
	"res://audio/gasp_wake_04.ogg",
]
const _WAKE_GROAN := [
	"res://audio/wake_groan_01.ogg", "res://audio/wake_groan_02.ogg", "res://audio/wake_groan_03.ogg",
	"res://audio/wake_groan_04.ogg", "res://audio/wake_groan_05.ogg", "res://audio/wake_groan_06.ogg",
]
const _POT_BREAK := [
	"res://audio/pot_break_01.ogg", "res://audio/pot_break_02.ogg", "res://audio/pot_break_03.ogg",
	"res://audio/pot_break_04.ogg", "res://audio/pot_break_05.ogg", "res://audio/pot_break_06.ogg",
]
const _WOOD_FALL := [
	"res://audio/wood_fall_01.ogg", "res://audio/wood_fall_02.ogg", "res://audio/wood_fall_03.ogg",
]

## Этап 5: святые, схватка, предметы с физикой.
const _SAINT_GROWL := [
	"res://audio/saint_growl_01.ogg", "res://audio/saint_growl_02.ogg", "res://audio/saint_growl_03.ogg", "res://audio/saint_growl_04.ogg", "res://audio/saint_growl_05.ogg", "res://audio/saint_growl_06.ogg", "res://audio/saint_growl_07.ogg", "res://audio/saint_growl_08.ogg",
]
const _SAINT_SNIFF := [
	"res://audio/saint_sniff_01.ogg", "res://audio/saint_sniff_02.ogg",
]
const _STEPS_BAREFOOT := [
	"res://audio/steps_barefoot_01.ogg", "res://audio/steps_barefoot_02.ogg", "res://audio/steps_barefoot_03.ogg", "res://audio/steps_barefoot_04.ogg", "res://audio/steps_barefoot_05.ogg", "res://audio/steps_barefoot_06.ogg", "res://audio/steps_barefoot_07.ogg", "res://audio/steps_barefoot_08.ogg", "res://audio/steps_barefoot_09.ogg", "res://audio/steps_barefoot_10.ogg",
]
const _CLOTH_RUSTLE := [
	"res://audio/cloth_rustle_01.ogg", "res://audio/cloth_rustle_02.ogg", "res://audio/cloth_rustle_03.ogg", "res://audio/cloth_rustle_04.ogg", "res://audio/cloth_rustle_05.ogg", "res://audio/cloth_rustle_06.ogg", "res://audio/cloth_rustle_07.ogg", "res://audio/cloth_rustle_08.ogg", "res://audio/cloth_rustle_09.ogg", "res://audio/cloth_rustle_10.ogg", "res://audio/cloth_rustle_11.ogg", "res://audio/cloth_rustle_12.ogg", "res://audio/cloth_rustle_13.ogg", "res://audio/cloth_rustle_14.ogg",
]
const _HIT_WET := [
	"res://audio/hit_wet_01.ogg", "res://audio/hit_wet_02.ogg", "res://audio/hit_wet_03.ogg", "res://audio/hit_wet_04.ogg",
]
const _CHOKE := [
	"res://audio/choke_01.ogg", "res://audio/choke_02.ogg", "res://audio/choke_03.ogg", "res://audio/choke_04.ogg", "res://audio/choke_05.ogg", "res://audio/choke_06.ogg", "res://audio/choke_07.ogg", "res://audio/choke_08.ogg",
]
const _POT_WOBBLE := [
	"res://audio/pot_wobble_01.ogg", "res://audio/pot_wobble_02.ogg", "res://audio/pot_wobble_03.ogg",
]
const _STONE_DROP := [
	"res://audio/stone_drop_01.ogg", "res://audio/stone_drop_02.ogg", "res://audio/stone_drop_03.ogg", "res://audio/stone_drop_04.ogg", "res://audio/stone_drop_05.ogg",
]
const _HAMMER_NAIL := [
	"res://audio/hammer_nail_01.ogg", "res://audio/hammer_nail_02.ogg", "res://audio/hammer_nail_03.ogg",
	"res://audio/hammer_nail_04.ogg", "res://audio/hammer_nail_05.ogg", "res://audio/hammer_nail_06.ogg",
]
const _HAMMER_FAR := [
	"res://audio/hammer_nail_07.ogg", "res://audio/hammer_nail_08.ogg", "res://audio/hammer_nail_09.ogg",
]
const _SCREAM_PAIN := ["res://audio/scream_pain_01.ogg", "res://audio/scream_pain_02.ogg"]
const _GROAN_PAIN := ["res://audio/groan_pain_01.ogg", "res://audio/groan_pain_02.ogg"]
const _GATE_RATTLE := [
	"res://audio/gate_rattle_01.ogg", "res://audio/gate_rattle_02.ogg", "res://audio/gate_rattle_03.ogg", "res://audio/gate_rattle_04.ogg",
]
## Четвёртый набор (27.11): засов бьёт в скобу, балка скрипит под нагрузкой (крест поднимают).
const _BOLT_CLANK := [
	"res://audio/bolt_clank_01.ogg", "res://audio/bolt_clank_02.ogg", "res://audio/bolt_clank_03.ogg", "res://audio/bolt_clank_04.ogg",
]
const _WOOD_STRAIN := [
	"res://audio/wood_strain_01.ogg", "res://audio/wood_strain_02.ogg", "res://audio/wood_strain_03.ogg",
	"res://audio/wood_strain_04.ogg", "res://audio/wood_strain_05.ogg",
]
const _PARCHMENT := [
	"res://audio/parchment_01.ogg", "res://audio/parchment_02.ogg", "res://audio/parchment_03.ogg", "res://audio/parchment_04.ogg",
]
const _WOOD_CLACK := [
	"res://audio/wood_clack_01.ogg", "res://audio/wood_clack_02.ogg", "res://audio/wood_clack_03.ogg", "res://audio/wood_clack_04.ogg", "res://audio/wood_clack_05.ogg",
]
const _HEARTBEAT := ["res://audio/heartbeat_01.ogg", "res://audio/heartbeat_02.ogg", "res://audio/heartbeat_03.ogg"]
const _SHARD_BREAK := ["res://audio/shard_break_01.ogg", "res://audio/shard_break_02.ogg", "res://audio/shard_break_03.ogg", "res://audio/shard_break_04.ogg", "res://audio/shard_break_05.ogg", "res://audio/shard_break_06.ogg", "res://audio/shard_break_07.ogg", "res://audio/shard_break_08.ogg", "res://audio/shard_break_09.ogg"]
const _RUBBLE_FALL := [
	"res://audio/rubble_fall_01.ogg", "res://audio/rubble_fall_02.ogg", "res://audio/rubble_fall_03.ogg",
	"res://audio/rubble_fall_04.ogg", "res://audio/rubble_fall_05.ogg", "res://audio/rubble_fall_06.ogg",
	"res://audio/rubble_fall_07.ogg",
]
const _STONE_FALL := ["res://audio/stone_fall_01.ogg", "res://audio/rubble_fall_01.ogg", "res://audio/rubble_fall_03.ogg"]
const _DOOR_CREAK := ["res://audio/door_creak_01.ogg", "res://audio/door_creak_02.ogg", "res://audio/door_creak_03.ogg", "res://audio/door_creak_04.ogg", "res://audio/door_slam_01.ogg"]
const _SHUFFLE := ["res://audio/shuffle_01.ogg", "res://audio/shuffle_02.ogg", "res://audio/shuffle_03.ogg"]
const _KEY_PICKUP := ["res://audio/key_pickup_01.ogg", "res://audio/key_pickup_02.ogg"]
const _BEAM_CREAK := ["res://audio/beam_creak_01.ogg", "res://audio/beam_creak_02.ogg", "res://audio/beam_creak_03.ogg", "res://audio/beam_creak_04.ogg", "res://audio/beam_creak_05.ogg"]
const _GRILLE_OPEN := ["res://audio/grille_open_01.ogg", "res://audio/grille_open_02.ogg"]
const _BOOTS_FAR := ["res://audio/boots_stairs_far_01.ogg", "res://audio/boots_stairs_far_02.ogg"]

const _ANGEL_BEAT := ["res://audio/angel_beat_01.ogg", "res://audio/angel_beat_02.ogg", "res://audio/angel_beat_03.ogg"]
const _ANGEL_BEAT_CHASE := ["res://audio/angel_beat_chase_01.ogg", "res://audio/angel_beat_chase_02.ogg",
	"res://audio/angel_beat_chase_03.ogg"]
const _ANGEL_CLAP := ["res://audio/angel_clap_01.ogg", "res://audio/angel_clap_02.ogg"]
const _ANGEL_FEAR_NOT := ["res://audio/angel_fear_not_01.ogg", "res://audio/angel_fear_not_02.ogg",
	"res://audio/angel_fear_not_03.ogg", "res://audio/angel_fear_not_04.ogg"]

## Шестой набор (24.12.2026): ChatGPT Sound, раскладка — tools/audio/pack6_gpt.py.
const _NEW_THUD_FAR := [
	"res://audio/thud_far_new_01.ogg", "res://audio/thud_far_new_02.ogg", "res://audio/thud_far_new_03.ogg",
	"res://audio/thud_far_new_04.ogg",
]
const _NEW_BODY_FALL := [
	"res://audio/body_fall_new_01.ogg", "res://audio/body_fall_new_02.ogg", "res://audio/body_fall_new_03.ogg",
	"res://audio/body_fall_new_04.ogg",
]
const _NEW_GRAB := [
	"res://audio/grab_new_01.ogg", "res://audio/grab_new_02.ogg", "res://audio/grab_new_03.ogg",
]
const _NEW_HIT_WET := [
	"res://audio/hit_wet_new_01.ogg", "res://audio/hit_wet_new_02.ogg", "res://audio/hit_wet_new_03.ogg",
	"res://audio/hit_wet_new_04.ogg", "res://audio/hit_wet_new_05.ogg",
]
const _NEW_HEARTBEAT := [
	"res://audio/heartbeat_new_01.ogg", "res://audio/heartbeat_new_02.ogg", "res://audio/heartbeat_new_03.ogg",
]
const _NEW_POT_WOBBLE := [
	"res://audio/pot_wobble_new_01.ogg", "res://audio/pot_wobble_new_02.ogg", "res://audio/pot_wobble_new_03.ogg",
	"res://audio/pot_wobble_new_04.ogg",
]
const _NEW_WOOD_FALL := [
	"res://audio/wood_fall_new_01.ogg", "res://audio/wood_fall_new_02.ogg", "res://audio/wood_fall_new_03.ogg",
	"res://audio/wood_fall_new_04.ogg",
]
const _NEW_WOOD_CLACK := [
	"res://audio/wood_clack_new_01.ogg", "res://audio/wood_clack_new_02.ogg", "res://audio/wood_clack_new_03.ogg",
	"res://audio/wood_clack_new_04.ogg", "res://audio/wood_clack_new_05.ogg",
]
const _NEW_BREATH_TIRED := [
	"res://audio/breath_tired_new_01.ogg", "res://audio/breath_tired_new_02.ogg",
	"res://audio/breath_tired_new_03.ogg", "res://audio/breath_tired_new_04.ogg",
	"res://audio/breath_tired_new_05.ogg", "res://audio/breath_tired_new_06.ogg",
	"res://audio/breath_tired_new_07.ogg",
]
const _NEW_BREATH_CALM := [
	"res://audio/breath_calm_new_01.ogg", "res://audio/breath_calm_new_02.ogg",
	"res://audio/breath_calm_new_03.ogg",
]
const _WHISPER := [
	"res://audio/whisper_01.ogg", "res://audio/whisper_02.ogg", "res://audio/whisper_03.ogg",
]
const _ANGEL_OPEN := [
	"res://audio/angel_open_01.ogg", "res://audio/angel_open_02.ogg",
]
const _ANGEL_SCRAPE := [
	"res://audio/angel_scrape_01.ogg", "res://audio/angel_scrape_02.ogg", "res://audio/angel_scrape_03.ogg",
	"res://audio/angel_scrape_04.ogg", "res://audio/angel_scrape_05.ogg",
]
const _ANGEL_WINGS_NEAR := [
	"res://audio/angel_wings_near_01.ogg", "res://audio/angel_wings_near_02.ogg",
]
const _ANGEL_LID := [
	"res://audio/angel_lid_01.ogg", "res://audio/angel_lid_02.ogg", "res://audio/angel_lid_03.ogg",
	"res://audio/angel_lid_04.ogg",
]
const _LAMP_ON := [
	"res://audio/lamp_on_01.ogg", "res://audio/lamp_on_02.ogg",
]
const _LAMP_OFF := [
	"res://audio/lamp_off_01.ogg", "res://audio/lamp_off_02.ogg",
]
const _THROW_SWING := [
	"res://audio/throw_swing_01.ogg", "res://audio/throw_swing_02.ogg", "res://audio/throw_swing_03.ogg",
]
const _HIDE_IN := [
	"res://audio/hide_in_01.ogg", "res://audio/hide_in_02.ogg",
]
const _HIDE_OUT := [
	"res://audio/hide_out_01.ogg", "res://audio/hide_out_02.ogg",
]
const _BOARDS_BREAK := [
	"res://audio/boards_break_01.ogg", "res://audio/boards_break_02.ogg",
]
const _BRONZE_PAN := [
	"res://audio/bronze_pan_01.ogg", "res://audio/bronze_pan_02.ogg",
]
const _DOOR_PALM := [
	"res://audio/door_palm_01.ogg", "res://audio/door_palm_02.ogg", "res://audio/door_palm_03.ogg",
	"res://audio/door_palm_04.ogg",
]
const _KEY_IN_JAR := [
	"res://audio/key_in_jar_01.ogg", "res://audio/key_in_jar_02.ogg",
]

const SOUNDS := {
	# ─── Фон (не 3D, слой с плавным фейдом) ───────────────────────────────────────
	## Фон тьмы: 10 мин, стерео. Паузы почти тишины — фича, не трогать.
	"ambient_drone": {"file": "res://audio/ambient_drone.ogg", "bus": "Ambience", "db": -8.0},
	## Ветер во тьме: 24 с, стерео, бесшовная петля — второй, тихий слой под ambient_drone (слой "wind").
	## Гаснет вместе с фоном перед ангелом (шина Ambience). Тише гула: ровная подложка под его волнами.
	"wind_drone": {"file": "res://audio/wind_drone.ogg", "bus": "Ambience", "db": -12.0, "loop": true},
	## Дневной фон площади: гомон базара (вступление; «день» в панели 0). 74 с, бесшовная петля.
	## Не громче пения святого с 6 м. Заглушка (synth "day_crowd") оставлена в sound_synth.gd.
	"ambience_day_crowd": {"file": "res://audio/market_crowd.ogg", "bus": "Ambience", "db": -10.0, "loop": true},
	## Тёмный гул с тихим пульсом (54,5 с, петля): только закрытые страшные места — подвал с мёртвыми, канал.
	## Включается зоной поверх фона тьмы: уровень 1 — подвал, куда сложили мёртвых (DEAD_CELLAR, слой "cellar").
	"dark_ambience": {"file": "res://audio/dark_ambience.ogg", "bus": "Ambience", "db": -8.0, "loop": true},

	# ─── Музыка ──────────────────────────────────────────────────────────────────
	## Индастриал-петля 107 уд/мин (17,9 с = 32 доли). ПОКА НЕ ИСПОЛЬЗУЕТСЯ (кандидат — погоня ангела или меню).
	"industrial_loop": {"file": "res://audio/industrial_loop.ogg", "bus": "Music", "db": -10.0, "loop": true},

	# ─── Дневные 3D-источники на площади (вступление, этап 4) ─────────────────────
	## Птицы утром: 100 с, моно, петля; у каждого источника — свой случайный старт (SoundEmitter.resume).
	"birds": {"file": "res://audio/birds_morning_mono.ogg", "bus": "Ambience", "db": -6.0, "loop": true, "unit": 6.0, "range": 60.0},
	"dogs": {"file": "res://audio/dogs_far_loop.ogg", "bus": "Ambience", "db": -4.0, "loop": true, "unit": 8.0, "range": 70.0},
	"distant_singing": {"file": "res://audio/distant_choir_loop.ogg", "bus": "Ambience", "db": -4.0, "loop": true, "unit": 10.0, "range": 90.0},

	# ─── Вступление (этап 4) ──────────────────────────────────────────────────────
	## Паника (доработка 4в): записи второго набора (audio/CREDITS.md). Обе петли — стерео, поэтому не из точки:
	## слои фона на шине Ambience (AudioManager.set_layer), в черноте глохнут через ФНЧ шины (set_bus_muffled).
	## Паника на 10 дБ громче базара; топот — под ней. Перегруз ловит лимитер на Master.
	"crowd_panic": {"file": "res://audio/crowd_panic.ogg", "bus": "Ambience", "db": -4.0, "loop": true, "new": {"file": "res://audio/crowd_panic_new.ogg", "db": -6.0}},
	"crowd_stampede": {"file": "res://audio/crowd_stampede.ogg", "bus": "Ambience", "db": -7.0, "loop": true, "new": {"file": "res://audio/crowd_stampede_new.ogg", "db": -11.5}},
	## Отдельные крики, моно: ближние — у бегущих людей во время паники (3D), далёкие — в черноте (глухо, за стеной).
	"scream_man": {"file": _SCREAM_MAN, "bus": "Voices", "db": -6.0, "db_rand": 2.0, "unit": 3.0,
		"range": 60.0, "pitch": 0.06},
	## Героя толкнули (захват, ткань) — потом он падает (body_fall).
	"shove": {"file": _GRAB, "bus": "SFX", "db": -5.0, "pitch": 0.04},
	## Удар перед чернотой — и сразу звон в ушах (7 с, затихает в черноте: Intro.head_blow).
	"hit_head": {"file": "res://audio/hit_head.ogg", "bus": "SFX", "db": -3.0, "new": {"file": "res://audio/hit_head_new_01.ogg"}},
	"ring_ears": {"file": "res://audio/ring_ears_01.ogg", "bus": "SFX", "db": -6.0},
	## Тело падает на камень (герой; затоптанные в панике — 3D).
	"body_fall": {"file": _BODY_FALL, "bus": "SFX", "db": -6.0, "db_rand": 1.0, "unit": 2.5,
		"range": 35.0, "pitch": 0.05, "new": {"file": _NEW_BODY_FALL}},
	## Глухой удар вдалеке (двери) — в черноте вступления; потом — ложные тревоги.
	"thud_far": {"file": _THUD_FAR, "bus": "SFX", "db": -4.0, "unit": 6.0, "range": 60.0, "pitch": 0.05, "new": {"file": _NEW_THUD_FAR}},
	## Очнулся: судорожный вдох, потом кряхтит и встаёт (wake_groan 07–08 — зевки, не берём).
	"gasp_wake": {"file": _GASP_WAKE, "bus": "SFX", "db": -8.0},
	"wake_groan": {"file": _WAKE_GROAN, "bus": "SFX", "db": -10.0, "pitch": 0.03},
	## Вестник во вступлении — пять реплик по-арамейски (§5 «Языки голосов»), русский — субтитрами.
	## Запись: ElevenLabs Eleven v4, голос «Вестник» (Voice Design, тариф Starter — audio/CREDITS.md). Звучит из его головы.
	"voice_messenger_1": {"file": "res://audio/voice_messenger_01.ogg", "bus": "Voices", "db": -7.0, "unit": 2.0, "range": 25.0},
	"voice_messenger_2": {"file": "res://audio/voice_messenger_02.ogg", "bus": "Voices", "db": -4.0, "unit": 2.0, "range": 25.0},
	"voice_messenger_3": {"file": "res://audio/voice_messenger_03.ogg", "bus": "Voices", "db": -7.0, "unit": 2.0, "range": 25.0},
	"voice_messenger_4": {"file": "res://audio/voice_messenger_04.ogg", "bus": "Voices", "db": -8.0, "unit": 2.0, "range": 25.0},
	"voice_messenger_5": {"file": "res://audio/voice_messenger_05.ogg", "bus": "Voices", "db": -7.0, "unit": 2.0, "range": 25.0},

	# ─── Хор (только главное меню и молельная комната уровня 1) ──────────────────
	## Стерео — для главного меню (этап 10).
	"prayer_choir": {"file": "res://audio/prayer_choir.ogg", "bus": "Music", "db": -6.0, "loop": true},
	## Моно-копия того же хора — 3D-источник в молельной комнате.
	"prayer_choir_3d": {"file": "res://audio/prayer_choir_mono.ogg", "bus": "Voices", "db": -2.0, "loop": true,
		"unit": 2.5, "range": 32.0},

	# ─── Ангел (этап 6) ───────────────────────────────────────────────────────────
	## Чистый мажорный аккорд, который по мере звучания расстраивается.
	"angel_chord": {"synth": "angel_chord", "bus": "Angel", "db": -6.0, "unit": 4.0, "range": 60.0, "new": {"file": "res://audio/angel_chord_01.ogg", "db": -1.2}},
	## Крылья: медленные волны шума, как огромный парус на ветру.
	## «Не бойся» шёпотом на четырёх языках сразу (иврит, греческий, арамейский, латынь), §4 «Ангел»: 4 варианта
	## слоями из четырёх голосов ElevenLabs v4. Подключить на этапе 6.
	"angel_fear_not": {"file": _ANGEL_FEAR_NOT, "bus": "Angel", "db": -7.0, "unit": 3.0, "range": 20.0},
	"angel_wings": {"file": "res://audio/angel_wings_loop.ogg", "bus": "Angel", "db": -6.0, "loop": true, "unit": 5.0, "range": 50.0},
	## Мах крыла: звук набирает силу к самому быстрому месту маха (scripts/angel_rig.gd, сигнал beat).
	"angel_beat": {"file": _ANGEL_BEAT, "bus": "Angel", "db": -5.0, "unit": 5.0, "range": 40.0, "pitch": 0.05},
	"angel_beat_chase": {"file": _ANGEL_BEAT_CHASE, "bus": "Angel", "db": 0.0, "unit": 6.0, "range": 50.0, "pitch": 0.06},
	## Малые крылья захлопнулись на глазу; тише и выше — рывок одного крыла.
	"angel_clap": {"file": _ANGEL_CLAP, "bus": "Angel", "db": 0.0, "unit": 5.0, "range": 40.0, "pitch": 0.05},
	## Глаз открылся / сорвался в погоню: низкий удар колокола (pitch выше — короче и злее).
	"angel_strike": {"file": "res://audio/toll_low_01.ogg", "bus": "Angel", "db": 0.0, "unit": 8.0, "range": 60.0},
	## Испепелил: тот же удар не из точки, во весь экран.
	"angel_burn": {"file": "res://audio/toll_low_01.ogg", "bus": "Angel", "db": 2.0, "new": {"file": "res://audio/angel_burn_01.ogg", "db": 4.0}},
	## Крылья сомкнулись вокруг героя.
	"angel_wings_near": {"file": _CLOTH_RUSTLE, "bus": "Angel", "db": 0.0, "unit": 4.0, "range": 20.0, "pitch": 0.1, "new": {"file": _ANGEL_WINGS_NEAR, "db": -2.0}},
	## Перья скребут по камню (погоня, поворот).
	"angel_scrape": {"file": _SHUFFLE, "bus": "Angel", "db": -4.0, "db_rand": 2.0, "unit": 3.5, "range": 35.0, "pitch": 0.25, "new": {"file": _ANGEL_SCRAPE, "pitch": 0.1}},
	## Звон в ушах: высокий синус с биением.
	"tinnitus": {"synth": "tinnitus", "bus": "Angel", "db": -18.0, "loop": true},

	# ─── Святые (этап 5) ──────────────────────────────────────────────────────────
	"saint_chant": {"synth": "saint_chant", "bus": "Voices", "db": -20.0, "loop": true, "unit": 6.0, "range": 40.0, "occl_db": -3.5},
	## Напев — Пс 113 (115) на иврите, голос Нестора (декабрь 2026) поверх тихого хора Low chant, моно-петли: у каждого святого свой — 01 (низкий, 52 с),
## 02 (глухой, ниже, 46 с) или 03 (41 с),
	## свой случайный старт и своя высота (Saint). Позиционный 3D: по нему игрок понимает, где святой.
	## Полировка демо 3: плавная кривая по расстоянию — unit 2,5 м (обратное расстояние, −6 дБ на удвоение),
	## range 50 м (уход в ноль далеко, без отсечки на 12–15 м). Фраза у слушателя: 15 м −38, 12 м −35 (тихо, на фоне тьмы),
	## 6 м −28 (ясно), 2,5 м −20, вплотную −16 (громко; в погоне +2; пик −3 дБFS — ниже лимитера).
	## За одним углом напев и шаги теряют 3,5 дБ, звуки мира — 6 дБ.
	"saint_chant_01": {"file": "res://audio/saint_chant_01.ogg", "bus": "Voices", "db": 3.0, "loop": true,
		"unit": 2.5, "range": 50.0, "occl_db": -3.5},
	"saint_chant_02": {"file": "res://audio/saint_chant_02.ogg", "bus": "Voices", "db": 3.0, "loop": true,
		"unit": 2.5, "range": 50.0, "occl_db": -3.5},
	"saint_chant_03": {"file": "res://audio/saint_chant_03.ogg", "bus": "Voices", "db": 3.0, "loop": true,
		"unit": 2.5, "range": 50.0, "occl_db": -3.5},
	## Ищет: быстрый монотонный речитатив обрывками; принюхивается.
	"saint_mumble": {"file": "res://audio/saint_mumble_01.ogg", "bus": "Voices", "db": 1.0, "loop": true,
		"unit": 2.5, "range": 40.0, "occl_db": -3.5},
	"saint_sniff": {"file": _SAINT_SNIFF, "bus": "Voices", "db": -10.0, "unit": 2.5, "range": 24.0, "pitch": 0.05,
		"occl_db": -3.5},
	## Погоня: низкая ровная нота под напевом; хрип-рык раз в 3–6 с (и когда схватил).
	"saint_drone": {"file": "res://audio/saint_drone_01.ogg", "bus": "Voices", "db": -8.0, "loop": true,
		"unit": 2.5, "range": 40.0, "occl_db": -7.0},
	"saint_growl": {"file": _SAINT_GROWL, "bus": "Voices", "db": -7.0, "db_rand": 2.0, "unit": 2.0, "range": 30.0,
		"pitch": 0.05, "occl_db": -3.5},
	## Шаги босиком и шорох погребальной ткани (на каждом 2–3-м шаге, тихо). Шарканье слышно с 8 м (−42),
	## на 3 м −31, вплотную −27 (полировка демо 3; было: с 6 м уже −47 — не слышно).
	"steps_barefoot": {"file": _STEPS_BAREFOOT, "bus": "SFX", "db": 2.5, "db_rand": 2.0, "unit": 3.0, "range": 24.0,
		"pitch": 0.05, "occl_db": -3.5},
	"cloth_rustle": {"file": _CLOTH_RUSTLE, "bus": "SFX", "db": -11.0, "db_rand": 2.0, "unit": 2.0, "range": 12.0,
		"pitch": 0.05, "occl_db": -3.5},
	## Первый святой бьёт камнем мёртвого: мокрые тупые удары (слышно издалека — ведёт к переулку).
	"hit_wet": {"file": _HIT_WET, "bus": "SFX", "db": -2.0, "db_rand": 1.5, "unit": 3.0, "range": 40.0, "pitch": 0.06, "new": {"file": _NEW_HIT_WET}},
	## Схватил: захват, борьба, дыхание героя, удушье (не из точки — это сам герой).
	"grab": {"file": _GRAB, "bus": "SFX", "db": -6.0, "unit": 2.0, "range": 20.0, "pitch": 0.04, "new": {"file": _NEW_GRAB}},
	"struggle": {"file": "res://audio/struggle_01.ogg", "bus": "SFX", "db": -6.0},
	"breath_struggle": {"file": "res://audio/breath_struggle_01.ogg", "bus": "SFX", "db": -6.0},
	"choke": {"file": _CHOKE, "bus": "SFX", "db": -5.0, "pitch": 0.04},
	"whisper": {"synth": "whisper", "bus": "Voices", "db": -4.0, "variants": 3, "unit": 2.0, "range": 25.0, "pitch": 0.05, "new": {"file": _WHISPER, "db": 6.0}},

	# ─── Герой ────────────────────────────────────────────────────────────────────
	## Шаги (записи, авторы — audio/CREDITS.md). Пока только камень: ходьба и присед, бег, ступени и лестницы.
	## Свои шаги почти сухие (доля эха — HeroAudio.step_reverb) и чуть выше фона тьмы; дыхание — тише шагов.
	"step_stone": {"file": _STEPS_STONE, "bus": "SFX", "db": -12.0, "db_rand": 2.0, "unit": 1.5, "range": 18.0, "pitch": 0.04},
	"step_stone_run": {"file": _STEPS_STONE_RUN, "bus": "SFX", "db": -11.5, "db_rand": 2.0, "unit": 1.5, "range": 18.0, "pitch": 0.04},
	"step_stairs": {"file": _STEPS_STAIRS, "bus": "SFX", "db": -8.5, "db_rand": 2.0, "unit": 1.5, "range": 18.0, "pitch": 0.04},
	## Заглушки других поверхностей — на потом (AudioManager.surfaces_enabled).
	"step_earth": {"synth": "step_earth", "bus": "SFX", "db": -16.0, "variants": 5, "unit": 1.5, "range": 18.0, "pitch": 0.06},
	"step_wood": {"synth": "step_wood", "bus": "SFX", "db": -17.0, "variants": 4, "unit": 1.5, "range": 18.0, "pitch": 0.05},
	## Дыхание — отдельные циклы, HeroAudio ставит их подряд (не петли): бег и угроза, одышка после бега,
	## «затаился» (присел, стоит, угроза > 0,3).
	"breath_run": {"file": _BREATH_RUN, "bus": "SFX", "db": -19.0},
	"breath_tired": {"file": _BREATH_TIRED, "bus": "SFX", "db": -18.0, "new": {"file": _NEW_BREATH_TIRED}},
	"breath_calm": {"file": _BREATH_CALM, "bus": "SFX", "db": -22.0, "new": {"file": _NEW_BREATH_CALM}},
	## Один удар сердца («тук-тук»); частоту задаёт HeroAudio.
	"heartbeat": {"file": _HEARTBEAT, "bus": "SFX", "db": -4.0, "new": {"file": _NEW_HEARTBEAT}},

	# ─── Предметы ─────────────────────────────────────────────────────────────────
	"shard_break": {"file": _SHARD_BREAK, "bus": "SFX", "db": -3.0, "db_rand": 1.5, "unit": 3.0, "range": 40.0, "pitch": 0.08},
	## Глина бьётся (кувшин, горшок), дерево падает (табурет, лоток) — записи второго набора.
	"pot_break": {"file": _POT_BREAK, "bus": "SFX", "db": -1.0, "db_rand": 1.5, "unit": 3.0, "range": 40.0,
		"pitch": 0.06},
	"wood_fall": {"file": _WOOD_FALL, "bus": "SFX", "db": -3.0, "db_rand": 1.5, "unit": 3.0, "range": 40.0,
		"pitch": 0.06, "new": {"file": _NEW_WOOD_FALL, "db": -1.5}},
	## Предметы с физикой (этап 5): глина качнулась / покатилась, камень упал, стук дерева.
	## Громкость по силе удара и высоту ±5 % задаёт PhysProp.
	"pot_wobble": {"file": _POT_WOBBLE, "bus": "SFX", "db": -3.0, "unit": 2.5, "range": 30.0, "new": {"file": _NEW_POT_WOBBLE}},
	"stone_drop": {"file": _STONE_DROP, "bus": "SFX", "db": -1.0, "unit": 2.5, "range": 35.0},
	"wood_clack": {"file": _WOOD_CLACK, "bus": "SFX", "db": -4.0, "unit": 2.5, "range": 30.0, "new": {"file": _NEW_WOOD_CLACK}},
	## Цепочка ключей: лестница на плече скребёт и стукает при ходьбе (шум 6 м — data/level_1 KEY_CHAIN.carry_noise)
	# Запись моно .ogg вместо synth. Один и тот же дубль у двери и за спиной.
	# Έι… Είσαι εκεί; Βοήθησέ με… / Άνοιξε… Σε παρακαλώ…
	"mimic_call": {"file": "res://audio/mimic_call.ogg", "bus": "Voices", "db": 2.0, "unit": 3.0, "range": 12.0, "occl_db": -4.0},
	"centurion_last_words": {"file": "res://audio/centurion_last_words.ogg", "bus": "Voices", "db": -6.0, "unit": 2.0, "range": 12.0},
	"mimic_open": {"file": "res://audio/mimic_open.ogg", "bus": "Voices", "db": 2.0, "unit": 3.0, "range": 12.0, "occl_db": -4.0},
	"door_prayer": {"file":"res://audio/door_prayer.ogg", "bus":"Voices", "db":-13.0, "unit":1.8, "range":7.0},
	"door_sob": {"file":"res://audio/door_sob.ogg", "bus":"Voices", "db":-9.0, "unit":1.8, "range":7.0},
	"wood_drag": {"file": "res://audio/wood_drag_01.ogg", "bus": "SFX", "db": -4.0, "db_rand": 2.0, "unit": 2.5, "range": 25.0, "pitch": 0.06},
	## Записки (этап 5б): шорох свитка при чтении — не из точки (экран записки, play_2d); табличка — wood_clack.
	"parchment": {"file": _PARCHMENT, "bus": "SFX", "db": -4.0},

	# ─── Конец демо (этап 5б): ворота Антонии заперты, за скалой распинают ─────────
	## Створку дёргают (герой, вплотную). Из-за скалы (≈15 м, за камнем — окклюзия −12 дБ): далёкие удары молотка
	## по одному (07–09 — уличные, далёкие), крик и стон, обряд (пение и стук, петля 30 с) + напевы святых.
	## Цель у слушателя за скалой: молоток ≈ −36, крик ≈ −32, обряд ≈ −40 дБFS — тише фона, но различимо.
	"gate_rattle": {"file": _GATE_RATTLE, "bus": "SFX", "db": -6.0, "unit": 3.0, "range": 30.0, "pitch": 0.04},
	## Засов бьёт в скобу после каждого рывка — слышно, что заперто (запись четвёртого набора; заглушка synth "bolt_clank"
	## осталась в sound_synth.gd). Чуть тише створки: створка гремит, засов отвечает.
	"bolt_clank": {"file": _BOLT_CLANK, "bus": "SFX", "db": -5.0, "db_rand": 1.0, "unit": 3.0, "range": 30.0, "pitch": 0.03},
	## Крест поднимают за скалой: балка скрипит под нагрузкой (по одному, с паузами; DemoEnd).
	"wood_strain": {"file": _WOOD_STRAIN, "bus": "SFX", "db": 0.0, "db_rand": 1.0, "unit": 8.0, "range": 70.0, "pitch": 0.04},
	## Треск огня — петля 24 с (у каждой жаровни свой случайный старт): жаровни у ворот Антонии (SOUND_SOURCES).
	## Треск — щелчки с паузами (фон тьмы ниже 1,5 кГц, треск — выше: слышно поверх). Полировка демо 6: раньше было
	## слышно только вплотную (+2 дБ, unit 2) — теперь +10 дБ, unit 3: в 3 м ясно (≈ −27, щелчки до −13 дБFS),
	## в 8–10 м тихо (≈ −37 / −23), дальше 24 м не слышно.
	## Полировка демо 7: у каждой жаровни (реестр data/props.gd: fire), unit 4 — ясно слышно с 8–10 м.
	## Полировка демо 11: слишком громко у жаровен — −5 дБ (+10 → +5; замер — docs/audio_levels.md, «у слушателя»).
	## Микс (21.12): огонь на шине World — её приглушает компрессор, когда звучат голоса святых (Voices);
	## тише и ближе (слышно у самого огня, с 10 м — фон), в эхо — треть.
	"fire_crackle": {"file": "res://audio/fire_crackle_loop.ogg", "bus": "World", "db": -1.0, "loop": true,
		"unit": 2.5, "range": 18.0, "reverb_gain": 0.3},
	## Тот же огонь за скалой в конце демо (≈15 м, DemoEnd прибавляет ROCK_DB): обычно ≈ −44, щелчки до −30 дБFS.
	"fire_crackle_far": {"file": "res://audio/fire_crackle_loop.ogg", "bus": "SFX", "db": 0.0, "loop": true,
		"unit": 8.0, "range": 70.0},
	## Молоток вблизи (уровень 2, крест): удары те же, без «улицы».
	"hammer_nail": {"file": _HAMMER_NAIL, "bus": "SFX", "db": 0.0, "db_rand": 1.0, "unit": 4.0, "range": 60.0, "pitch": 0.04},
	"hammer_far": {"file": _HAMMER_FAR, "bus": "SFX", "db": 2.0, "unit": 8.0, "range": 70.0, "pitch": 0.04},
	"scream_pain": {"file": _SCREAM_PAIN, "bus": "Voices", "db": -2.0, "unit": 6.0, "range": 70.0, "pitch": 0.03},
	"groan_pain": {"file": _GROAN_PAIN, "bus": "Voices", "db": 0.0, "unit": 6.0, "range": 60.0, "pitch": 0.03},
	"ritual_far": {"file": "res://audio/ritual_far_01.ogg", "bus": "Voices", "db": 0.0, "loop": true,
		"unit": 8.0, "range": 70.0},

	# ─── Ложные тревоги ───────────────────────────────────────────────────────────
	## Прорыв (этап 8): осыпь; толчок и обвал — гул с ударами глыб (заглушка); топот босых ног вдалеке за спиной.
	"rubble_fall": {"file": _RUBBLE_FALL, "bus": "SFX", "db": 6.0, "db_rand": 1.5, "unit": 5.0, "range": 60.0, "pitch": 0.08},
	"quake": {"synth": "quake", "bus": "SFX", "db": -4.0, "variants": 2, "unit": 9.0, "range": 80.0, "pitch": 0.05},
	"chase_steps": {"file": _STEPS_BAREFOOT, "bus": "SFX", "db": 6.0, "db_rand": 2.5, "unit": 9.0, "range": 70.0, "pitch": 0.08,
		"occl_db": -3.0},
	"alarm_stone_fall": {"file": _STONE_FALL, "bus": "SFX", "db": 2.0, "unit": 3.0, "range": 40.0, "pitch": 0.1},
	"door_slam": {"file": "res://audio/door_slam_01.ogg", "bus": "SFX", "db": -2.0, "unit": 3.0, "range": 35.0, "pitch": 0.05},
	"alarm_door_creak": {"file": _DOOR_CREAK, "bus": "SFX", "db": -2.0, "unit": 3.0, "range": 40.0, "pitch": 0.08},
	"alarm_distant_thud": {"synth": "distant_thud", "bus": "SFX", "db": -18.0, "variants": 2, "unit": 6.0, "range": 60.0, "pitch": 0.1, "new": {"file": _NEW_THUD_FAR, "db": -7.5}},
	"alarm_shuffle": {"file": _SHUFFLE, "bus": "SFX", "db": 0.0, "unit": 2.5, "range": 30.0, "pitch": 0.06},
	# Пятый набор (декабрь, freesound — audio/CREDITS.md): замок заставы, ключ, лестница на плече, балки сгоревшего дома, угли
	"grille_open": {"file": _GRILLE_OPEN, "bus": "SFX", "db": -2.0, "unit": 4.0, "range": 45.0, "pitch": 0.03},
	"padlock_open": {"file": "res://audio/padlock_open_01.ogg", "bus": "SFX", "db": -2.0, "unit": 3.0, "range": 30.0, "pitch": 0.03},
	"key_pickup": {"file": _KEY_PICKUP, "bus": "SFX", "db": -4.0, "unit": 2.0, "range": 15.0, "pitch": 0.05},
	"ladder_drag": {"file": "res://audio/ladder_drag_01.ogg", "bus": "SFX", "db": -2.0, "db_rand": 2.0, "unit": 2.5, "range": 25.0, "pitch": 0.08},
	"beam_creak": {"file": _BEAM_CREAK, "bus": "SFX", "db": 0.0, "db_rand": 2.0, "unit": 2.0, "range": 15.0, "pitch": 0.06},
	"embers": {"file": "res://audio/embers_loop.ogg", "bus": "World", "db": -3.0, "loop": true, "unit": 1.5, "range": 10.0,
		"reverb_gain": 0.3},
	"alarm_boots": {"file": _BOOTS_FAR, "bus": "SFX", "db": -2.0, "unit": 4.0, "range": 50.0, "pitch": 0.04},
	# ─── Шестой набор (ChatGPT Sound, 24.12.2026): раньше тут была тишина или чужой звук ("was") ──
	## У тихих db = 0, а тише сам файл (pack6_gpt.py LEVEL): при низком db фильтр затухания 3D-плеера глушит верх.
	## Светильник: огонёк занялся / накрыли ладонью (F); снял с камня у места пробуждения.
	"lamp_on": {"file": _LAMP_ON, "bus": "SFX", "db": 0.0, "unit": 0.6, "range": 8.0, "pitch": 0.05, "reverb_gain": 0.12, "was": []},
	"lamp_off": {"file": _LAMP_OFF, "bus": "SFX", "db": 0.0, "unit": 0.6, "range": 8.0, "pitch": 0.05, "reverb_gain": 0.12, "was": []},
	"lamp_take": {"file": "res://audio/lamp_take_01.ogg", "bus": "SFX", "db": 0.0, "unit": 1.5, "range": 12.0,
		"was": ["stone_drop", {"db": -14.0, "pitch": 1.1}]},
	## Взмах руки в броске.
	"throw_swing": {"file": _THROW_SWING, "bus": "SFX", "db": 0.0, "unit": 0.6, "range": 8.0, "pitch": 0.06, "reverb_gain": 0.12, "was": []},
	## Залез под стол, под ложе, в сундук — и вылез; крышка сундука.
	"hide_in": {"file": _HIDE_IN, "bus": "SFX", "db": 0.0, "unit": 1.0, "range": 12.0, "pitch": 0.05, "reverb_gain": 0.4, "was": []},
	"hide_out": {"file": _HIDE_OUT, "bus": "SFX", "db": 0.0, "unit": 1.0, "range": 12.0, "pitch": 0.05, "reverb_gain": 0.4, "was": []},
	"chest_lid_open": {"file": "res://audio/chest_lid_open_01.ogg", "bus": "SFX", "db": 0.0, "unit": 1.5, "range": 15.0, "was": []},
	"chest_lid_close": {"file": "res://audio/chest_lid_close_01.ogg", "bus": "SFX", "db": 0.0, "unit": 1.5, "range": 18.0, "was": []},
	## Двор гончара: доски, ворот колодца (2,4 с — столько поднимается ведро), ведро у края.
	"boards_break": {"file": _BOARDS_BREAK, "bus": "SFX", "db": 0.0, "unit": 3.0, "range": 40.0, "pitch": 0.05, "was": ["wood_fall", {}]},
	"well_winch": {"file": "res://audio/well_winch_01.ogg", "bus": "SFX", "db": 3.0, "unit": 3.0, "range": 30.0, "was": ["wood_strain", {}]},
	"well_bucket": {"file": "res://audio/well_bucket_01.ogg", "bus": "SFX", "db": 0.0, "unit": 2.5, "range": 25.0, "was": ["bolt_clank", {}]},
	## Бронзовая чаша у рынка (refuge.gd): приманка, слышно далеко.
	# Рог на плацу лагеря (уровень 2): слышен всему лагерю
	"cornu_call": {"file": "res://audio/cornu_call_01.ogg", "bus": "SFX", "db": 2.0, "unit": 14.0, "range": 120.0, "was": []},
	"bronze_pan": {"file": _BRONZE_PAN, "bus": "SFX", "db": 0.0, "unit": 5.0, "range": 50.0, "pitch": 0.03, "was": ["bolt_clank", {"pitch": 0.74}]},
	## Ладонью в дверь (гость у пасхального дома, голос за дверью).
	"door_palm": {"file": _DOOR_PALM, "bus": "SFX", "db": 1.5, "db_rand": 1.0, "unit": 4.0, "range": 45.0, "pitch": 0.04,
		"was": ["thud_far", {}]},
	## Ключ звякнул в закрытом кувшине.
	"key_in_jar": {"file": _KEY_IN_JAR, "bus": "SFX", "db": 0.0, "unit": 2.0, "range": 12.0, "pitch": 0.04,
		"was": ["bolt_clank", {"db": -16.0, "pitch": 1.9}]},
	## Ангел: глаз открылся (angel_strike остался началу погони); малое крыло на глазу отошло (раньше — cloth_rustle со своей
	## высотой у каждого крыла, поэтому выбор — в angel.gd).
	"angel_open": {"file": _ANGEL_OPEN, "bus": "Angel", "db": 2.0, "unit": 8.0, "range": 60.0, "was": ["angel_strike", {}]},
	"angel_lid": {"file": _ANGEL_LID, "bus": "Angel", "db": 1.0, "unit": 3.0, "range": 20.0},
	## Меню: выбор двинулся / пункт выбран (не из точки).
	"menu_move": {"file": "res://audio/menu_move_01.ogg", "bus": "SFX", "db": -11.0, "was": []},
	"menu_select": {"file": "res://audio/menu_select_01.ogg", "bus": "SFX", "db": -7.0, "was": []},
}

## «Очнулся» (вступление и Awaken): три звука не разом, а по очереди; отсчёт — от момента, когда чернота уходит.
## 1) вдох gasp_wake — сразу (резкий, как удар), на gasp_db дБ тише, чем в реестре;
## 2) дыхание wake_groan — через groan_delay с, нарастает groan_rise с (groan_db — добавка к реестру: рост съедает начало);
## 3) фон: гул ambient_drone и ветер wind_drone возвращаются через drone_delay с, нарастают drone_rise с;
## хор молельни (3D, «dark») — ещё позже, через choir_delay с.
## Числа подобраны по замерам (tools/audio/wake_levels.py): общий пик на 8 дБ ниже прежнего «всё разом»,
## ни один из трёх не громче двух других вместе.
const WAKE := {
	"gasp_db": -9.0,
	"groan_delay": 1.25,
	"groan_rise": 1.0,
	"groan_db": 3.0,
	"drone_delay": 2.5,
	"drone_rise": 2.0,
	"choir_delay": 4.0,
}

## Ложные тревоги: где-то в переулке вне поля зрения что-то звучит. Звуки — из SOUNDS.
const FALSE_ALARMS := {
	## Пауза между тревогами, с (случайно в этих пределах).
	"interval_min": 40.0,
	"interval_max": 120.0,
	## Не ближе и не дальше от героя, м.
	"distance_min": 8.0,
	"distance_max": 24.0,
	## При угрозе выше этой — не играть.
	"max_threat": 0.3,
	## [звук, где: "alley" — переулок / двор / площадка, "door" — у закрытой двери, вес].
	"sounds": [
		["alarm_stone_fall", "alley", 3.0],
		["alarm_door_creak", "door", 2.0],
		["alarm_distant_thud", "alley", 1.5],
		["whisper", "alley", 1.0],
		["alarm_shuffle", "alley", 2.0],
		["alarm_boots", "alley", 1.0],
	],
}
