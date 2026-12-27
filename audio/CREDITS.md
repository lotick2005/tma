# Авторы звуков

Все сторонние звуки в игре и их лицензии. При добавлении нового файла — допиши строку сюда и в титры игры.

| Файл | Источник | Автор | Лицензия | Что изменено |
|---|---|---|---|---|
| `prayer_choir.ogg` | [Horror Prayer Roman Catholic 02](https://freesound.org/people/klankbeeld/sounds/234122/) (freesound.org) | klankbeeld (по идее toiletrolltube) | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) | Срезаны низкие частоты ниже ~140 Гц (убрано сердцебиение), перекодировано в OGG Vorbis |
| `prayer_choir_mono.ogg` | то же, что `prayer_choir.ogg` | klankbeeld (по идее toiletrolltube) | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) | Моно-копия `prayer_choir.ogg` для 3D-источника (32 кГц, OGG Vorbis q3) |
| `ambient_drone.ogg` | [HORROR Cetti's Warbler -4 -2 oct -170x speed](https://freesound.org/people/klankbeeld/sounds/795877/) (freesound.org) | klankbeeld | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) | Пересэмплировано в 22 кГц (в записи нет ничего выше ~1,5 кГц), перекодировано в OGG Vorbis |
| `steps_stone_01…12.ogg` | [footsteps](https://freesound.org/s/651516/) (freesound.org) | 1bob | [CC0](https://creativecommons.org/publicdomain/zero/1.0/) | Нарезано на 12 отдельных шагов (сухие, по камню), моно 44,1 кГц, срез ниже 60 Гц, выровнена громкость |
| `steps_stone_run_01…06.ogg` | [Footsteps stone floor](https://freesound.org/s/757207/) (freesound.org) | HenKonen | [CC0](https://creativecommons.org/publicdomain/zero/1.0/) | Нарезано на 6 тяжёлых шагов (для бега), хвост эха комнаты срезан на 0,22 с, моно, выровнена громкость |
| `steps_stairs_01…10.ogg` | [250607_06h43 Albi - Walking up stone staircase](https://freesound.org/s/811375/) (freesound.org) | Sadiquecat | [CC0](https://creativecommons.org/publicdomain/zero/1.0/) | Нарезано на 10 шагов по каменной лестнице, моно 44,1 кГц (было 192 кГц), выровнена громкость |
| `breath_run_01…05.ogg` | [Male_Breath_Fast_Loop_Stereo](https://freesound.org/s/554907/) (freesound.org) | Nox_Sound | [CC0](https://creativecommons.org/publicdomain/zero/1.0/) | Нарезано на 5 циклов «выдох + вдох» (~1 с), моно, срез ниже 80 Гц, выровнена громкость |
| `breath_tired_01…07.ogg` | [Male Heavy Breathing](https://freesound.org/s/410969/) (freesound.org) | MihirFreeSound | [CC BY-NC 3.0](https://creativecommons.org/licenses/by-nc/3.0/) ⚠️ | Нарезано на 7 циклов одышки (~1,1–1,3 с), моно, срез ниже 80 Гц, выровнена громкость |
| `breath_calm_01…02.ogg` | [male breathing](https://freesound.org/s/408735/) (freesound.org) | FALCONS_SHADOW | [CC BY-NC 3.0](https://creativecommons.org/licenses/by-nc/3.0/) ⚠️ | Два отдельных спокойных вдоха-выдоха; взят только правый канал (левый в противофазе), моно, плавные края |

| `market_crowd.ogg` | [Ukrainian city farmers market1](https://freesound.org/s/592433/) (freesound.org) | Vital_Sounds | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) | Срезано ниже 70 Гц, приглушены приметные всплески (лязг, выкрики), три копии со сдвигом по времени и сменой высоты (0,955 / 1 / 1,045) сведены в 74-секундную бесшовную петлю, 32 кГц |
| `birds_morning_mono.ogg` | [Morning Birds](https://freesound.org/s/876938/) (freesound.org) | solarpsychedelic | [CC0](https://creativecommons.org/publicdomain/zero/1.0/) | Взят кусок 78–180 с, моно, срезано всё ниже 1,6 кГц (машины, самолёт) и выше 11 кГц, бесшовная петля 100 с, 32 кГц |
| `wind_drone.ogg` | [Drone-Horror Wind](https://freesound.org/s/876947/) (freesound.org) | cat-fox_alex | [CC0](https://creativecommons.org/publicdomain/zero/1.0/) | Обрезаны фейды, бесшовная петля 24 с, 22 кГц |
| `dark_ambience.ogg` | [Dark horror ambience](https://freesound.org/s/876811/) (freesound.org) | Daniel_Brooks | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) | Обрезаны фейды (взято 5–62,5 с), бесшовная петля 54,5 с, 22 кГц |
| `industrial_loop.ogg` | [107 BPM Industrial Ambient Loop](https://freesound.org/s/877426/) (freesound.org) | looplicator | [CC0](https://creativecommons.org/publicdomain/zero/1.0/) | Ровно 32 доли, стык сглажен (12 мс), 22 кГц |

Громкость всех фонов выровнена по LUFS (базар −24, тёмный гул −25, птицы −26, ветер −27, индастриал −24). Скрипт — `tools/audio/ambience_loops.py`.

## Второй набор (ноябрь): разовые звуки, напевы святых, паника

Нарезка и сведение — `tools/audio/pack2_sfx.py`. Все файлы — моно 44,1 кГц (петли толпы — стерео 32 кГц, напевы — моно 22 кГц), OGG Vorbis q4.

| Файл | Источник (freesound.org) | Автор | Лицензия | Что изменено |
|---|---|---|---|---|
| `pot_break_01…06.ogg` | [clay jar break](https://freesound.org/s/540336/); [clay jar break](https://freesound.org/s/540337/); [pot smash](https://freesound.org/s/540339/); [breaking pot short](https://freesound.org/s/810043/); [breaking pot long](https://freesound.org/s/810041/); [breaking pot low](https://freesound.org/s/810042/) | clearwavsound, anna_bliss | ⏳ уточняется; [CC0](https://creativecommons.org/publicdomain/zero/1.0/) | Обрезана тишина, длинные укорочены до ~2,5 с, срез ниже 90 Гц, выровнена громкость, моно |
| `pot_wobble_01…03.ogg` | [PLASTIC WOBBLING 004](https://freesound.org/s/101549/); [boardgame piece wobble 5](https://freesound.org/s/732124/) | sandyrb, aidan_walker | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/); ⏳ уточняется | Вырезано качание; пластик опущен на 4–5 полутонов и приглушён сверху (ближе к глине), моно |
| `stone_drop_01…05.ogg` | [brick being dropped](https://freesound.org/s/655350/); [stone throwing pebbles](https://freesound.org/s/734669/) | jadevelloza, vrymaa | ⏳ уточняется | Нарезано на отдельные удары камня, срез ниже 70 Гц, моно |
| `rubble_fall_01…07.ogg` | [brick debris fall 06](https://freesound.org/s/437602/); [Foley_Impact_Stones_Strong_Debris](https://freesound.org/s/554148/); [Foley_Stones_Falls_Debris](https://freesound.org/s/550342/) | debsound, nox_sound | ⏳ уточняется | Нарезано на отдельные осыпи 1,2–2,5 с, моно |
| `wood_clack_01…05.ogg` | [woodblock 3](https://freesound.org/s/870350/); [wood block clacking](https://freesound.org/s/543705/) | geoff-bremner-audio, 200221-weanbekker | ⏳ уточняется | Отдельные стуки дерева, моно |
| `wood_fall_01…03.ogg` | [woodblock 3](https://freesound.org/s/870350/); [wood block clacking](https://freesound.org/s/543705/) | geoff-bremner-audio, 200221-weanbekker | ⏳ уточняется | Собрано из трёх стуков, опущенных на 6–11 полутонов (упал, подпрыгнул, лёг) |
| `wood_drag_01.ogg` | [chair stool wooden dragged 13](https://freesound.org/s/147009/) | dwoboyle | ⏳ уточняется | Вырезано 1,1 с, выровнена громкость |
| `hammer_nail_01…06.ogg` | [nailing](https://freesound.org/s/850175/) | mihacappy | ⏳ уточняется | Нарезано на 6 ударов, опущено на 3 полутона (тяжелее), срез ниже 70 Гц, моно |
| `scream_man_01…06.ogg` | [man screaming](https://freesound.org/s/325548/) | archeos | ⏳ уточняется | Нарезано на 6 криков, срез ниже 90 Гц |
| `scream_pain_01…02.ogg`, `groan_pain_01…02.ogg` | [man in excruciating pain](https://freesound.org/s/876075/); [Man screams in pain - in a big hall](https://freesound.org/s/401211/) | sebasteks, stuxer | ⏳ уточняется; [CC0](https://creativecommons.org/publicdomain/zero/1.0/) | Нарезано: долгий крик, крик в гулком зале (моно), два коротких стона |
| `gate_rattle_01…04.ogg` | [metal gate rattle handle swing clang](https://freesound.org/s/330522/) | widds | ⏳ уточняется | Нарезано на 4 куска, срез выше 7,5 кГц (меньше звона), моно |
| `parchment_01…04.ogg` | [Paper_Parchment_Rustling](https://freesound.org/s/204046/) | duckduckpony | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) | Нарезано на 4 шороха 1–2 с, срез ниже 150 Гц, моно |
| `cloth_rustle_01…06.ogg` | [fabric movement in a fight](https://freesound.org/s/852785/) | wigglesworth | ⏳ уточняется | Нарезано на 6 коротких шорохов, срез ниже 120 Гц |
| `steps_barefoot_01…10.ogg` | [01969 walking barefoot stone](https://freesound.org/s/101755/) | robinhood76 | ⏳ уточняется | Нарезано на 10 босых шагов, срез ниже 80 Гц, моно |
| `hit_wet_01…04.ogg` | [wet_plastic_hit](https://freesound.org/s/532139/); [wet_plastic_slap](https://freesound.org/s/532140/); [punches](https://freesound.org/s/96486/) | j1987, velvorn | ⏳ уточняется; [CC0](https://creativecommons.org/publicdomain/zero/1.0/) | Мокрый шлепок + приглушённый удар кулаком, опущенный на 3–6 полутонов |
| `hit_head.ogg`, `body_fall_01…03.ogg` | [punches](https://freesound.org/s/96486/); [fabric movement in a fight](https://freesound.org/s/852785/) | velvorn, wigglesworth | ⏳ уточняется | Удар кулаком, опущенный и приглушённый, + синтезированный низкий толчок; для падения тела — ещё шорох ткани |
| `choke_01…04.ogg`, `struggle_01.ogg` | [chokingthingmix](https://freesound.org/s/573900/); [choking](https://freesound.org/s/869797/); [real choking cough](https://freesound.org/s/252242/); [man struggle](https://freesound.org/s/682137/) | mcbyname, daniel8766, reitanna, henkonen | ⏳ уточняется | Нарезано на отдельные хрипы и рывок, срез ниже 90 Гц, моно |
| `gasp_wake_01…04.ogg` | [wake up scared](https://freesound.org/s/588666/); [gasp01](https://freesound.org/s/218410/) | thepig01, kokopetiyot | ⏳ уточняется | Нарезано на отдельные судорожные вдохи, моно |
| `saint_chant_phrase_01.ogg` | [Low chant](https://freesound.org/s/319253/) | adharca | [CC0](https://creativecommons.org/publicdomain/zero/1.0/) | Одна фраза без слов (10 с); 22 кГц, моно |
| `saint_chant_01.ogg`, `saint_chant_02.ogg`, `saint_chant_03.ogg`, `saint_mumble_01.ogg` | собственная запись + [Low chant](https://freesound.org/s/319253/) | Нестор Штепа; adharca | собственная работа; [CC0](https://creativecommons.org/publicdomain/zero/1.0/) | Голос Нестора — Пс 113:13–25 (в еврейском счёте 115:5–17) на иврите, напев и речитатив: срез 90 Гц–2,2…3 кГц, шумоподавление, сдвиг высоты −0,5 / −1,5 / −1 / −1 полутон, лёгкое размытие согласных, короткое эхо. Под голосом тихо (≈ −8 дБ) — напев Low chant (adharca, CC0) со сдвигом высоты и едва слышный гул. Бесшовные петли 52 / 46 / 42 / 25 с, 22 кГц, моно |
| `saint_drone_01.ogg` | [singers dominance](https://freesound.org/s/876338/) | delzana | ⏳ уточняется | Бесшовная петля 3,8 с из ровной низкой ноты, 22 кГц, моно |
| `crowd_panic.ogg` | [man screaming](https://freesound.org/s/325548/); [man in excruciating pain](https://freesound.org/s/876075/); [wilhelm scream alternative 1](https://freesound.org/s/813303/); [wilhelm scream alternative 5](https://freesound.org/s/813307/); [wake up scared](https://freesound.org/s/588666/); [man struggle](https://freesound.org/s/682137/); [gasp01](https://freesound.org/s/218410/) | archeos, sebasteks, qubodup, thepig01, henkonen, kokopetiyot | ⏳ уточняется | Сборная петля 40 с: 70 криков из этих записей на разной высоте, громкости и удалении + ускоренный гомон из `market_crowd.ogg` (Vital_Sounds, CC BY 3.0) |
| `crowd_stampede.ogg` | [01969 walking barefoot stone](https://freesound.org/s/101755/) | robinhood76 | ⏳ уточняется | Сборная петля 30 с: ~780 шагов (эти босые + `steps_stone_run_*`, HenKonen, CC0) на разной высоте + синтезированный низкий гул |
| `cloth_rustle_07…14.ogg` | [Clothing Rustles](https://freesound.org/s/128233/); [Clothing rustle cotton](https://freesound.org/s/427866/) | trettfilms, leonelmail | ⏳ уточняется | Нарезано на 8 шорохов до 1 с, срез ниже 120 Гц, моно |
| `shroud_drop_01…02.ogg` | [Taking off a robe](https://freesound.org/s/395083/); [Putting on a robe](https://freesound.org/s/395081/) | sgcardinal | ⏳ уточняется | Тихие записи: шум вычтен по спектру, срез ниже 150 Гц, вырезано 4 с |
| `hammer_nail_07…09.ogg`, `hammer_nail_10…15.ogg` | [outside hammer](https://freesound.org/s/342542/); [Hammering a nail into a wooden block](https://freesound.org/s/490752/) | sgrowe, jordishaw | ⏳ уточняется | 07–09 — далёкие удары на улице (для «из-за скалы»); 10–15 — отдельные удары, опущены на 3 полутона |
| `choke_05…08.ogg` | [Choking](https://freesound.org/s/853561/) | smit5832 | ⏳ уточняется | Нарезано на 4 хрипа, срез ниже 90 Гц, моно |
| `breath_struggle_01.ogg` | [human stuggled breath male](https://freesound.org/s/653104/) | roisingleeson | ⏳ уточняется | Тихая запись: шум вычтен, 8 с напряжённого дыхания (героя держат) |
| `grab_01…02.ogg` | [Distort mic grab 6](https://freesound.org/s/539947/) | saintsamael | ⏳ уточняется | Опущено на 2 полутона, срез выше 3,5 кГц; во втором — плюс шорох ткани |
| `saint_growl_01…08.ogg` | [hraurhing into my hand](https://freesound.org/s/786537/) | saltbearer | ⏳ уточняется | Нарезано на 8 хрипов-рыков до 3,6 с, полоса 70 Гц–5 кГц, моно |
| `saint_sniff_01…02.ogg` | [Sniffing snuffle nose sound](https://freesound.org/s/445975/) | breviceps | ⏳ уточняется | Опущено на 2 и 4 полутона (ниже, грубее) |
| `ritual_far_01.ogg` | [two male voices chanting … wood block and a bell](https://freesound.org/s/686628/) | calebjay | ⏳ уточняется | Только низы (60–650 Гц: колокольчик срезан), длинное эхо, петля 30 с, 22 кГц — далёкий обряд за стеной |
| `wake_groan_01…08.ogg` | [Man Waking Up From Sleep](https://freesound.org/s/500801/); [yawn 01](https://freesound.org/s/503483/); [yawn 02](https://freesound.org/s/503490/) | khenshom, larakaa | ⏳ уточняется | 01–06 — кряхтение и выдохи при пробуждении; 07–08 — зевки на 3 полутона ниже (тяжёлый выдох) |
| `thud_far_01…02.ogg` | [80s power snare](https://freesound.org/s/422679/) | yellowtree | ⏳ уточняется | Опущено на 14 и 18 полутонов, срез выше 1,2 / 0,9 кГц, эхо — глухой удар вдалеке |
| `ring_ears_01.ogg`, `toll_low_01.ogg` | [church bell](https://freesound.org/s/841352/) | miriamsperb | ⏳ уточняется | Звон в ушах: «заморозка» спектра колокола, 7 верхних обертонов (2,9–4,2 кГц), 7 с. Низкий гул: удар на две октавы ниже, срез выше 700 Гц |


Из второго архива не взята одна запись: [irish heart](https://freesound.org/s/267344/) (contramundum) — по спектру внутри голос поверх музыкального тона, сердцебиения нет. Сердце пока заглушка.

⏳ **Лицензии этой таблицы сверены не все**: страницы freesound в день обработки не открывались. У freesound бывают только CC0, CC BY, CC BY-NC и (у старых записей) Sampling+ — для бесплатной игры с указанием авторов подходят все четыре. Перед платным релизом сверить каждую строку и заменить записи с NC.

⚠️ **NC — только некоммерческое использование.** Пока игра бесплатная в браузере — можно. Если когда-нибудь игра станет платной, `breath_tired_*` и `breath_calm_*` надо заменить (на CC0 / CC BY или свою запись).

Строка для титров (автор просит указывать всех троих, без косвенных ссылок):
«Horror Prayer Roman Catholic 02» — klankbeeld, toiletrolltube, freesound.org — CC BY 4.0
«HORROR Cetti's Warbler» — klankbeeld, freesound.org — CC BY 4.0
«Male Heavy Breathing» — MihirFreeSound, freesound.org — CC BY-NC 3.0
«male breathing» — FALCONS_SHADOW, freesound.org — CC BY-NC 3.0
«Ukrainian city farmers market1» — Vital_Sounds, freesound.org — CC BY 3.0
«Dark horror ambience» — Daniel_Brooks, freesound.org — CC BY 4.0

Необязательно (CC0), но приятно авторам — в титрах «Шаги и дыхание»:
«footsteps» — 1bob; «Footsteps stone floor» — HenKonen; «Walking up stone staircase» — Sadiquecat (просит формат: «… sound by Sadiquecat on Freesound.org in CC0 licence»); «Male_Breath_Fast_Loop_Stereo» — Nox_Sound. Фоны: «Morning Birds» — solarpsychedelic; «Drone-Horror Wind» — cat-fox_alex; «107 BPM Industrial Ambient Loop» — looplicator. Все — freesound.org, CC0.

Просьбы автора klankbeeld (сверх лицензии): не использовать его звуки в стоковых библиотеках и не выкладывать «сырые» файлы отдельно (например, на YouTube). В игре — можно.

## Четвёртый набор (27.11): огонь, засов, скрип дерева

Нарезка и выравнивание — `tools/audio/pack4_sfx.py`. Моно, OGG Vorbis q4. В реестре `data/sounds.gd`: `fire_crackle`, `fire_crackle_far`, `bolt_clank`, `wood_strain`.

| Файл | Источник (freesound.org) | Автор | Лицензия | Что изменено |
|---|---|---|---|---|
| `fire_crackle_loop.ogg` | [Fire Crackle and Flames 001](https://freesound.org/s/363093/) | TheWoodlandNomad | [CC0](https://creativecommons.org/publicdomain/zero/1.0/) | Взято 2–28,5 с, срез ниже 90 Гц и выше 12 кГц, мягкий лимитер (щелчки сжаты, тело треска слышно), бесшовная петля 24 с (перекрёст 2,5 с), моно 32 кГц. Для жаровен (3D) и огня за скалой в конце демо |
| `bolt_clank_01…04.ogg` | [metal hinge deadbolt latch slide open close door wall tight hallway echo](https://freesound.org/s/407320/) | kyles | ⏳ уточняется (у автора остальные звуки — [CC0](https://creativecommons.org/publicdomain/zero/1.0/)) | 4 удара засова с хвостом эха (~0,75 с), срез ниже 70 Гц, 96 → 44,1 кГц, громкость как у `gate_rattle`. Запертые ворота |
| `wood_strain_01…05.ogg` | [Stepping on floorboards 2 (wood creak strain)](https://freesound.org/s/851663/) | peteratoner | ⏳ уточняется | Пять самых длинных скрипов (1,6–2,4 с), опущены на 4–6 полутонов (тяжёлая балка), срез ниже 60 Гц и выше 9 кГц, 48 → 44,1 кГц. Крест поднимают (конец демо, распятие на уровне 2) |

### Пятый набор (декабрь 2026)

Все — моно, OGG Vorbis q4; громкость выровнена (`loud120` / LUFS, пик не выше −3 дБFS), у петель — стык с перекрёстным затуханием. Сборка — разовым скриптом (обрезка, фильтры, лимитер). «⏳ уточняется» — лицензию проверить на странице звука до публичного релиза (нужны CC0 или CC BY, не NC).

| Файл | Источник (freesound.org) | Автор | Лицензия | Что изменено |
|---|---|---|---|---|
| `heartbeat_01…03.ogg` | [Heartbeat](https://freesound.org/s/535478/) | Moulaythami | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) | Три одиночных удара (0,6 с), полоса 25–900 Гц |
| `distant_choir_loop.ogg` | [221029_2225_FR_MaleChoir](https://freesound.org/s/657761/) | kevp888 (Kevin Luce) | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) | 2–44 с, полоса 120–3000 Гц (вдали), петля 38,8 с |
| `dogs_far_loop.ogg` | [koira haukkuu kaukana yö / dog barking far away in the night](https://freesound.org/s/243059/) | ylearkisto | ⏳ уточняется | 1–59,5 с, полоса 200–3500 Гц, петля 56,7 с |
| `shard_break_01…06.ogg` | [small ceramics](https://freesound.org/s/661777/) | wax_vibe | ⏳ уточняется | Шесть самых громких стуков глины, лимитер |
| `stone_fall_01.ogg` | [rock falling on hard ground](https://freesound.org/s/491092/) | delonow | ⏳ уточняется | 0,9–2,4 с, лимитер |
| `door_creak_01…03.ogg` | [large creaky door](https://freesound.org/s/799523/) | throndronis | ⏳ уточняется | Три скрипа из записи |
| `door_creak_04.ogg` | [wooden creaking door](https://freesound.org/s/842232/) | sandwichbill | ⏳ уточняется | Целиком, затухание в конце |
| `door_slam_01.ogg` | [wooden door slamming open](https://freesound.org/s/389811/) | krnash | ⏳ уточняется | 0,4–2,3 с |
| `shuffle_01…03.ogg` | [shuffle footsteps](https://freesound.org/s/572646/) | sthran | ⏳ уточняется | Три куска по 3–3,5 с, срез ниже 80 Гц |
| `boots_stairs_far_01…02.ogg` | [120807 footsteps up stone stairs slow boots echo, Aarhus](https://freesound.org/s/616615/) | trp | ⏳ уточняется | Два куска по 9 с, полоса 100–5000 Гц, лимитер |
| `padlock_open_01.ogg` | [turning the key in a steel padlock](https://freesound.org/s/632480/) + [opening a steel padlock shackle with key turning noise](https://freesound.org/s/632488/) | ani_music | ⏳ уточняется | Поворот ключа, пауза 80 мс, щелчок дужки — склеено, лимитер |
| `key_pickup_01…02.ogg` | [shaking keys](https://freesound.org/s/868088/) | kinitdev | ⏳ уточняется | Два коротких звяка из записи |
| `ladder_drag_01.ogg` | [tools step ladder wooden dragged 03](https://freesound.org/s/449367/) | dwoboyle | ⏳ уточняется | Целиком, лимитер |
| `beam_creak_01…05.ogg` | [wood_creak_03](https://freesound.org/s/177778/) | dheming | ⏳ уточняется | Пять скрипов, срез ниже 80 Гц |
| `embers_loop.ogg` | [fire crackling loop](https://freesound.org/s/650574/) | soundofsong | ⏳ уточняется | Полоса 300–4000 Гц, тише, петля 4,4 с |
| `angel_wings_loop.ogg` | [fabric flapping](https://freesound.org/s/701647/) + [flag flapping in the wind, cable knocking on the mast](https://freesound.org/s/434079/) | ienba; felix.blume | ⏳ уточняется | Полотнище ниже на 5 полутонов + флаг (25–60 с) ниже на 7, глуше (до 2 / 1,2 кГц), смешано; петля 12,3 с. Для ангела (этап 6) |
| `angel_beat_01…03.ogg`, `angel_beat_chase_01…03.ogg`, `angel_clap_01…02.ogg` | [fabric flapping](https://freesound.org/s/701647/) + [flag flapping in the wind, cable knocking on the mast](https://freesound.org/s/434079/) | ienba; felix.blume | ⏳ уточняется | Махи и хлопок крыльев, собраны из `angel_wings_loop.ogg` (`tools/audio/angel_wings.py`) |
| `grille_open_01.ogg` | [iron gate and hard stop](https://freesound.org/s/729281/) | fordps3 | ⏳ уточняется | 0–4,6 с, лимитер — решётка заставы открывается |
| `grille_open_02.ogg` | [squeaky metal gate opening and closing](https://freesound.org/s/593854/) | newlocknew | ⏳ уточняется | 0,55–8,2 с (скрип и удар), срез ниже 100 Гц, лимитер |
| `shard_break_07…09.ogg` | [porcelain shards](https://freesound.org/s/763616/) | ienba | ⏳ уточняется | Начала трёх падений по 0,85 с, лимитер |

## Голоса ElevenLabs (20.12.2026, тариф Starter — коммерческая лицензия)

Всё сгенерировано на платном тарифе Starter ElevenLabs (elevenlabs.io), модель Eleven v4: по условиям ElevenLabs контент, созданный во время платной подписки, можно использовать коммерчески бессрочно. Обработка: тишина по краям обрезана, громкость −18 LUFS (ангел — −20), моно 44,1 кГц, OGG Vorbis.

| Файл | Голос ElevenLabs | Что это |
|---|---|---|
| `voice_messenger_01…05.ogg` | «Вестник» — свой голос, Voice Design | вестник во вступлении, по-арамейски (еврейскими буквами): 01 «Истратьота… истратьота!» (Солдат!.. Солдат!), 02 «Кивраййа… кивраййа итпаттаху» (Гробы… гробы открылись…), 03 «Митайя мехалхин… ана хазит… мехалхин» (Мёртвые ходят. Я сам видел — ходят…), 04 «Каддишайя… каму! Атъин ле-карта!» (Святые… они встали. Они идут в город.), 05 «Эрок… шама ат? Эрок!» (Беги… слышишь? Беги!) |
| `mimic_call.ogg`, `mimic_open.ogg` | «Дверь» — свой голос, Voice Design | голос за дверью по-гречески: «Ἔστι τις ἐκεῖ; Βοήθησόν μοι…» / «Ἄνοιξον… παρακαλῶ σε…» |
| `centurion_last_words.ogg` | «Сотник» — свой голос, Voice Design | последние слова сотника на кресте (уровень 2): «Ἀληθῶς Θεοῦ Υἱὸς ἦν οὗτος» |
| `angel_fear_not_01…04.ogg` | Atlas, Aria, Talos, David | «Не бойся» шёпотом: иврит, греческий, арамейский, латынь — в каждом варианте четыре голоса слоями со сдвигом 0,17 с |

## Звуки ChatGPT (24.12.2026)

Сгенерированы в ChatGPT (модель ChatGPT Sound) по нашим запросам; тексты запросов и дубли — `tools/audio/gpt_prompts.json`, раскладка и обработка — `tools/audio/pack6_gpt.py`. Моно 44,1 кГц (толпа — стерео 32 кГц), OGG Vorbis q4. ⏳ По общим условиям OpenAI права на результат у того, кто его создал; отдельную страницу условий для звуков из облака открыть не удалось — сверить перед платным релизом.

| Файл | Что это |
|---|---|
| `lamp_on_01…02`, `lamp_off_01…02`, `lamp_take_01` | светильник: занялся, накрыли, сняли с камня |
| `throw_swing_01…03` | взмах руки в броске |
| `hide_in_01…02`, `hide_out_01…02`, `chest_lid_open_01`, `chest_lid_close_01` | залез под стол, под ложе, в сундук и вылез; крышка сундука |
| `boards_break_01…02`, `well_winch_01`, `well_bucket_01` | двор гончара: доски, ворот колодца, ведро |
| `bronze_pan_01…02`, `door_palm_01…04`, `key_in_jar_01…02` | бронзовая чаша, ладонью в дверь, ключ в кувшине |
| `whisper_01…03` | шёпот ложной тревоги (речь задом наперёд, слов нет) |
| `menu_move_01`, `menu_select_01` | меню |
| `angel_chord_01`, `angel_open_01…02`, `angel_burn_01`, `angel_scrape_01…05`, `angel_wings_near_01…02`, `angel_lid_01…04` | ангел: хор, глаз открылся, испепеление, перья по стене, крылья вплотную, малое крыло |
| `thud_far_new_01…04`, `body_fall_new_01…04`, `hit_head_new_01`, `grab_new_01…03`, `hit_wet_new_01…05`, `heartbeat_new_01…03`, `pot_wobble_new_01…04`, `wood_fall_new_01…04`, `wood_clack_new_01…05`, `breath_tired_new_01…07`, `breath_calm_new_01…03`, `crowd_panic_new`, `crowd_stampede_new` | замены записей выше; старые файлы лежат рядом и включаются кнопкой в панели (0) |

Пока старые файлы в игре, их авторы остаются в титрах. Если новые оставляем насовсем и старые удаляем — уходят обе записи с NC (`breath_tired`, `breath_calm`) и несколько строк «⏳ уточняется».

## Рог сбора (27.12.2026)

| Файл | Что это |
|---|---|
| `cornu_call_01.ogg` | рог на плацу уровня 2: синтез (`tools/audio/cornu.py`), чужих записей нет. Моно 32 кГц, OGG Vorbis q4 |
