extends RefCounted
## Катсцена «Распятие» (CLAUDE.md §3, начало уровня 2). Проигрывает Cutscenes, хозяин — scripts/camp_opening.gd.
## Герой пришёл в себя за гребнем, подполз к краю. Внизу у костра крест уже стоит, на нём сотник; двое святых добивают
## последний гвоздь. Молоток, крик и клипы ведёт хозяин (удар — раз в 1,6 с), здесь — только камера и паузы.
## Рану не показываем: на вставке — рука и молоток.
## ctx: actors — man, hammerer, holder; points — eye (глаза лёжа), cross, feet, hammer.

const STEPS := [
	# Чернота: звон и молоток сквозь вату; веки
	{"call": "open_black"},
	{"pause": 7.0},
	{"call": "crawl"},
	{"pause": 6.1},
	# (а) Из глаз: внизу у костра крест. Приглядывается
	{"shot": "close", "of": "eye", "look": "cross", "dist": 0.0, "height": 0.0, "fov": 30, "blend": 2.6},
	{"pause": 4.6},
	# (б) Снизу: крест на фоне чёрного солнца
	{"shot": "low", "of": "man", "look": "man", "side": -25, "dist": 2.3, "height": 0.3, "fov": 78, "roll": 4,
		"shake": 0.12, "time": 4.8, "push": 0.25},
	# (в) Вставка: рука и молоток
	{"shot": "insert", "of": "insert", "look": "nail", "dist": 0.0, "height": 0.0, "fov": 46, "shake": 0.1, "time": 3.2,
		"track": false},
	# (г) Из глаз: удары кончились, лицо к холму, две секунды тишины, уходят
	{"shot": "close", "of": "eye", "look": "cross", "dist": 0.0, "height": 0.0, "fov": 24},
	{"pause": 1.4},
	{"call": "stop_hammer"},
	{"pause": 0.9},
	{"call": "look_up"},
	{"pause": 2.4},
	{"call": "leave"},
	{"pause": 5.2},
	{"camera": "eyes", "time": 1.2},
]
