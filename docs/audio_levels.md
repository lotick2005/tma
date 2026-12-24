# Громкость звуков: замер

Собрано `python3 tools/audio/measure_levels.py --md docs/audio_levels.md` (не править руками).
Выравнивание файлов — `tools/audio/level_groups.py`. Баланс между звуками — `db`, `unit`, `range` в `data/sounds.gd`.

- **громк.** — самый громкий кусок 120 мс, дБFS; у группы — медиана по вариантам, **разброс** — от самого тихого до самого громкого варианта;
- **LUFS** — интегральная громкость (только файлы длиннее 1 с);
- **начало** — тишина перед звуком, мс; **стык** — у петель: скачок на стыке относительно обычного шага сигнала (×) и перепад громкости через стык, дБ. Щелчок — скачок больше ×3 и громче −50 дБFS.
- «нет в реестре» — файл лежит в `audio/`, но в `data/sounds.gd` пока не вписан (звуки будущих этапов).

## Все файлы

| Файл | Звук в реестре | Кан. | Длина, с | Громк. | LUFS | RMS | Пик | Начало, мс | Петля: стык |
|---|---|---|---|---|---|---|---|---|---|
| ambient_drone.ogg | ambient_drone | 2 | 622,04 | -13,5 | -24,5 | -26,4 | -3,0 | 3561 | — |
| angel_beat_01.ogg | angel_beat | 1 | 1,37 | -14,0 | -21,2 | -21,8 | -2,3 | 95 | — |
| angel_beat_02.ogg | angel_beat | 1 | 1,37 | -14,2 | -21,0 | -22,0 | -2,3 | 73 | — |
| angel_beat_03.ogg | angel_beat | 1 | 1,37 | -14,0 | -21,7 | -22,6 | -4,3 | 74 | — |
| angel_beat_chase_01.ogg | angel_beat_chase | 1 | 0,58 | -13,0 | — | -19,1 | -3,4 | 30 | — |
| angel_beat_chase_02.ogg | angel_beat_chase | 1 | 0,58 | -13,0 | — | -19,1 | -3,2 | 30 | — |
| angel_beat_chase_03.ogg | angel_beat_chase | 1 | 0,58 | -13,3 | — | -19,5 | -2,2 | 36 | — |
| angel_burn_01.ogg | angel_burn | 1 | 4,00 | -18,1 | -29,1 | -29,3 | -7,2 | 0 | — |
| angel_chord_01.ogg | angel_chord | 1 | 10,00 | -16,0 | -19,0 | -19,4 | -6,2 | 24 | — |
| angel_clap_01.ogg | angel_clap | 1 | 0,45 | -15,3 | — | -21,0 | -1,0 | 0 | — |
| angel_clap_02.ogg | angel_clap | 1 | 0,45 | -14,6 | — | -20,3 | -0,8 | 0 | — |
| angel_fear_not_01.ogg | angel_fear_not | 1 | 1,47 | -14,3 | -20,2 | -20,0 | -2,5 | 0 | — |
| angel_fear_not_02.ogg | angel_fear_not | 1 | 1,43 | -17,7 | -20,2 | -22,2 | -6,2 | 0 | — |
| angel_fear_not_03.ogg | angel_fear_not | 1 | 1,33 | -14,5 | -20,4 | -20,1 | -2,4 | 0 | — |
| angel_fear_not_04.ogg | angel_fear_not | 1 | 1,50 | -16,3 | -21,0 | -22,8 | -2,3 | 0 | — |
| angel_lid_01.ogg | angel_lid | 1 | 0,52 | -29,5 | — | -35,4 | -5,1 | 1 | — |
| angel_lid_02.ogg | angel_lid | 1 | 0,50 | -29,6 | — | -34,0 | -2,5 | 1 | — |
| angel_lid_03.ogg | angel_lid | 1 | 0,50 | -29,6 | — | -34,6 | -6,8 | 2 | — |
| angel_lid_04.ogg | angel_lid | 1 | 0,50 | -29,5 | — | -34,1 | -7,5 | 1 | — |
| angel_open_01.ogg | angel_open | 1 | 1,88 | -18,1 | -28,3 | -28,4 | -8,5 | 0 | — |
| angel_open_02.ogg | angel_open | 1 | 1,88 | -17,9 | -28,8 | -28,0 | -9,1 | 0 | — |
| angel_scrape_01.ogg | angel_scrape | 1 | 0,50 | -22,2 | — | -25,3 | -5,0 | 2 | — |
| angel_scrape_02.ogg | angel_scrape | 1 | 0,50 | -22,2 | — | -24,9 | -4,8 | 2 | — |
| angel_scrape_03.ogg | angel_scrape | 1 | 0,50 | -22,2 | — | -25,4 | -4,0 | 1 | — |
| angel_scrape_04.ogg | angel_scrape | 1 | 0,52 | -22,3 | — | -25,8 | -7,0 | 1 | — |
| angel_scrape_05.ogg | angel_scrape | 1 | 0,50 | -22,3 | — | -24,6 | -5,2 | 1 | — |
| angel_wings_loop.ogg | angel_wings | 1 | 12,25 | -18,8 | -28,2 | -27,2 | -3,2 | 0 | ×0,3, 4,1 дБ |
| angel_wings_near_01.ogg | angel_wings_near | 1 | 1,50 | -18,0 | -25,3 | -27,9 | -5,3 | 2 | — |
| angel_wings_near_02.ogg | angel_wings_near | 1 | 1,50 | -18,0 | -24,4 | -26,2 | -5,7 | 1 | — |
| beam_creak_01.ogg | beam_creak | 1 | 1,54 | -24,4 | -28,3 | -31,4 | -2,4 | 4 | — |
| beam_creak_02.ogg | beam_creak | 1 | 2,07 | -25,5 | -28,4 | -30,1 | -9,2 | 0 | — |
| beam_creak_03.ogg | beam_creak | 1 | 1,90 | -24,3 | -27,3 | -29,2 | -6,7 | 2 | — |
| beam_creak_04.ogg | beam_creak | 1 | 1,80 | -24,6 | -27,5 | -29,3 | -4,4 | 0 | — |
| beam_creak_05.ogg | beam_creak | 1 | 2,11 | -24,7 | -28,6 | -29,7 | -3,9 | 0 | — |
| birds_morning_mono.ogg | birds | 1 | 100,00 | -15,9 | -26,2 | -29,5 | -1,6 | 5 | ×0,4, -6,3 дБ |
| boards_break_01.ogg | boards_break | 1 | 1,00 | -21,2 | — | -29,7 | -4,2 | 0 | — |
| boards_break_02.ogg | boards_break | 1 | 1,00 | -21,8 | — | -30,8 | -2,5 | 0 | — |
| body_fall_01.ogg | body_fall (прежний) | 1 | 0,73 | -10,9 | — | -18,7 | -2,3 | 0 | — |
| body_fall_02.ogg | body_fall (прежний) | 1 | 0,93 | -10,9 | — | -19,7 | -3,0 | 0 | — |
| body_fall_03.ogg | body_fall (прежний) | 1 | 0,70 | -11,0 | — | -18,5 | -3,1 | 0 | — |
| body_fall_new_01.ogg | body_fall | 1 | 0,80 | -10,9 | — | -18,7 | -3,0 | 0 | — |
| body_fall_new_02.ogg | body_fall | 1 | 0,80 | -10,9 | — | -18,4 | -2,3 | 0 | — |
| body_fall_new_03.ogg | body_fall | 1 | 0,80 | -10,9 | — | -18,4 | -2,1 | 0 | — |
| body_fall_new_04.ogg | body_fall | 1 | 0,80 | -11,0 | — | -18,7 | -2,9 | 0 | — |
| bolt_clank_01.ogg | bolt_clank | 1 | 0,78 | -18,6 | — | -25,3 | -2,7 | 1 | — |
| bolt_clank_02.ogg | bolt_clank | 1 | 0,74 | -18,7 | — | -25,6 | -7,0 | 1 | — |
| bolt_clank_03.ogg | bolt_clank | 1 | 0,76 | -18,6 | — | -26,1 | -6,6 | 1 | — |
| bolt_clank_04.ogg | bolt_clank | 1 | 0,76 | -18,7 | — | -25,8 | -3,2 | 2 | — |
| boots_stairs_far_01.ogg | alarm_boots | 1 | 8,91 | -20,0 | -30,6 | -31,2 | -3,1 | 4 | — |
| boots_stairs_far_02.ogg | alarm_boots | 1 | 8,90 | -20,0 | -32,0 | -31,4 | -6,8 | 2 | — |
| breath_calm_01.ogg | breath_calm (прежний) | 1 | 2,03 | -20,3 | -27,4 | -27,9 | -9,5 | 4 | — |
| breath_calm_02.ogg | breath_calm (прежний) | 1 | 1,70 | -20,3 | -24,2 | -24,7 | -9,5 | 4 | — |
| breath_calm_new_01.ogg | breath_calm | 1 | 1,85 | -20,5 | -24,6 | -26,7 | -6,9 | 1 | — |
| breath_calm_new_02.ogg | breath_calm | 1 | 1,95 | -20,5 | -26,9 | -28,4 | -9,8 | 0 | — |
| breath_calm_new_03.ogg | breath_calm | 1 | 1,90 | -20,5 | -26,2 | -28,3 | -10,2 | 0 | — |
| breath_run_01.ogg | breath_run | 1 | 0,97 | -15,2 | — | -23,1 | -4,0 | 4 | — |
| breath_run_02.ogg | breath_run | 1 | 0,96 | -15,3 | — | -22,3 | -3,9 | 4 | — |
| breath_run_03.ogg | breath_run | 1 | 1,02 | -15,1 | -20,6 | -22,2 | -3,9 | 10 | — |
| breath_run_04.ogg | breath_run | 1 | 1,05 | -15,3 | -20,7 | -22,3 | -3,4 | 4 | — |
| breath_run_05.ogg | breath_run | 1 | 1,00 | -15,2 | -20,9 | -22,5 | -2,5 | 4 | — |
| breath_struggle_01.ogg | breath_struggle | 1 | 8,15 | -17,9 | -28,4 | -29,7 | -9,9 | 3 | — |
| breath_tired_01.ogg | breath_tired (прежний) | 1 | 1,10 | -17,6 | -20,9 | -22,8 | -6,5 | 9 | — |
| breath_tired_02.ogg | breath_tired (прежний) | 1 | 1,26 | -17,1 | -19,9 | -22,1 | -6,4 | 8 | — |
| breath_tired_03.ogg | breath_tired (прежний) | 1 | 1,18 | -17,3 | -17,6 | -20,1 | -6,1 | 7 | — |
| breath_tired_04.ogg | breath_tired (прежний) | 1 | 1,18 | -17,5 | -19,7 | -22,2 | -5,4 | 6 | — |
| breath_tired_05.ogg | breath_tired (прежний) | 1 | 1,08 | -17,8 | -19,7 | -22,5 | -4,8 | 4 | — |
| breath_tired_06.ogg | breath_tired (прежний) | 1 | 1,32 | -17,9 | -19,6 | -22,1 | -7,3 | 5 | — |
| breath_tired_07.ogg | breath_tired (прежний) | 1 | 1,08 | -17,5 | -19,0 | -21,7 | -5,6 | 4 | — |
| breath_tired_new_01.ogg | breath_tired | 1 | 1,22 | -17,7 | -24,7 | -25,6 | -6,0 | 0 | — |
| breath_tired_new_02.ogg | breath_tired | 1 | 1,22 | -17,7 | -25,7 | -26,0 | -5,7 | 1 | — |
| breath_tired_new_03.ogg | breath_tired | 1 | 1,22 | -17,7 | -26,2 | -26,3 | -5,4 | 0 | — |
| breath_tired_new_04.ogg | breath_tired | 1 | 1,22 | -17,7 | -26,4 | -25,9 | -6,1 | 0 | — |
| breath_tired_new_05.ogg | breath_tired | 1 | 1,22 | -17,7 | -26,7 | -26,3 | -6,2 | 0 | — |
| breath_tired_new_06.ogg | breath_tired | 1 | 1,22 | -17,6 | -26,5 | -26,3 | -7,2 | 0 | — |
| breath_tired_new_07.ogg | breath_tired | 1 | 1,22 | -17,6 | -27,1 | -26,1 | -7,0 | 0 | — |
| bronze_pan_01.ogg | bronze_pan | 1 | 2,20 | -22,9 | -34,3 | -34,5 | -8,9 | 1 | — |
| bronze_pan_02.ogg | bronze_pan | 1 | 2,20 | -22,9 | -32,9 | -34,2 | -9,9 | 1 | — |
| centurion_last_words.ogg | centurion_last_words | 1 | 4,43 | -12,0 | -17,7 | -19,7 | -2,0 | 0 | — |
| chest_lid_close_01.ogg | chest_lid_close | 1 | 0,60 | -27,0 | — | -33,8 | -10,8 | 1 | — |
| chest_lid_open_01.ogg | chest_lid_open | 1 | 0,60 | -28,0 | — | -33,5 | -18,0 | 1 | — |
| choke_01.ogg | choke | 1 | 1,49 | -16,1 | -26,5 | -25,2 | -6,6 | 4 | — |
| choke_02.ogg | choke | 1 | 2,11 | -16,3 | -20,4 | -22,1 | -4,0 | 4 | — |
| choke_03.ogg | choke | 1 | 1,83 | -16,3 | -23,6 | -23,5 | -1,6 | 3 | — |
| choke_04.ogg | choke | 1 | 1,45 | -16,2 | -20,2 | -20,9 | -7,9 | 3 | — |
| choke_05.ogg | choke | 1 | 0,89 | -16,3 | — | -18,3 | -4,6 | 2 | — |
| choke_06.ogg | choke | 1 | 1,06 | -16,1 | -21,5 | -23,3 | -7,9 | 1 | — |
| choke_07.ogg | choke | 1 | 1,06 | -16,1 | -17,5 | -20,2 | -5,1 | 0 | — |
| choke_08.ogg | choke | 1 | 2,16 | -16,0 | -22,2 | -23,3 | -4,7 | 1 | — |
| cloth_rustle_01.ogg | angel_wings_near (прежний), cloth_rustle | 1 | 0,57 | -24,0 | — | -29,4 | -2,4 | 5 | — |
| cloth_rustle_02.ogg | angel_wings_near (прежний), cloth_rustle | 1 | 0,47 | -24,0 | — | -29,2 | -5,1 | 4 | — |
| cloth_rustle_03.ogg | angel_wings_near (прежний), cloth_rustle | 1 | 0,58 | -24,1 | — | -27,7 | -3,9 | 4 | — |
| cloth_rustle_04.ogg | angel_wings_near (прежний), cloth_rustle | 1 | 0,89 | -24,0 | — | -27,9 | -6,4 | 8 | — |
| cloth_rustle_05.ogg | angel_wings_near (прежний), cloth_rustle | 1 | 0,54 | -24,0 | — | -28,4 | -1,6 | 8 | — |
| cloth_rustle_06.ogg | angel_wings_near (прежний), cloth_rustle | 1 | 0,68 | -24,2 | — | -30,7 | -5,2 | 5 | — |
| cloth_rustle_07.ogg | angel_wings_near (прежний), cloth_rustle | 1 | 0,93 | -24,2 | — | -27,7 | -10,9 | 2 | — |
| cloth_rustle_08.ogg | angel_wings_near (прежний), cloth_rustle | 1 | 0,87 | -23,9 | — | -28,1 | -10,2 | 2 | — |
| cloth_rustle_09.ogg | angel_wings_near (прежний), cloth_rustle | 1 | 0,99 | -24,3 | — | -30,7 | -10,7 | 9 | — |
| cloth_rustle_10.ogg | angel_wings_near (прежний), cloth_rustle | 1 | 0,99 | -23,3 | — | -26,5 | -10,0 | 3 | — |
| cloth_rustle_11.ogg | angel_wings_near (прежний), cloth_rustle | 1 | 1,02 | -24,3 | -24,0 | -27,2 | -8,7 | 4 | — |
| cloth_rustle_12.ogg | angel_wings_near (прежний), cloth_rustle | 1 | 0,99 | -24,2 | — | -28,7 | -10,5 | 2 | — |
| cloth_rustle_13.ogg | angel_wings_near (прежний), cloth_rustle | 1 | 1,00 | -24,3 | — | -27,9 | -10,3 | 5 | — |
| cloth_rustle_14.ogg | angel_wings_near (прежний), cloth_rustle | 1 | 0,99 | -23,5 | — | -26,5 | -5,8 | 4 | — |
| crowd_panic.ogg | crowd_panic (прежний) | 2 | 40,00 | -16,8 | -19,1 | -22,6 | -4,6 | 0 | ×1,1, -1,4 дБ |
| crowd_panic_new.ogg | crowd_panic | 2 | 40,00 | -17,0 | -15,3 | -18,4 | -3,3 | 0 | ×0,1, 0,2 дБ |
| crowd_stampede.ogg | crowd_stampede (прежний) | 2 | 30,00 | -16,9 | -21,8 | -24,5 | -1,5 | 1 | ×0,2, 11,3 дБ |
| crowd_stampede_new.ogg | crowd_stampede | 2 | 30,00 | -17,0 | -16,0 | -19,3 | -2,5 | 0 | ×0,0, -2,3 дБ |
| dark_ambience.ogg | dark_ambience | 2 | 54,50 | -23,0 | -24,9 | -26,4 | -13,2 | 1 | ×1,7, 1,4 дБ |
| distant_choir_loop.ogg | distant_singing | 1 | 38,80 | -19,1 | -26,5 | -26,0 | -10,5 | 0 | ×0,4, 4,8 дБ |
| dogs_far_loop.ogg | dogs | 1 | 56,70 | -18,6 | -26,8 | -30,0 | -8,9 | 0 | ×0,3, -8,5 дБ |
| door_creak_01.ogg | alarm_door_creak | 1 | 3,99 | -18,9 | -22,8 | -22,6 | -7,3 | 2 | — |
| door_creak_02.ogg | alarm_door_creak | 1 | 2,84 | -19,0 | -21,9 | -21,8 | -5,4 | 3 | — |
| door_creak_03.ogg | alarm_door_creak | 1 | 3,35 | -19,0 | -23,4 | -23,2 | -7,9 | 2 | — |
| door_creak_04.ogg | alarm_door_creak | 1 | 3,26 | -19,0 | -25,1 | -25,3 | -10,2 | 2 | — |
| door_palm_01.ogg | door_palm | 1 | 0,35 | -19,7 | — | -24,3 | -4,8 | 1 | — |
| door_palm_02.ogg | door_palm | 1 | 0,35 | -19,7 | — | -24,3 | -1,8 | 1 | — |
| door_palm_03.ogg | door_palm | 1 | 0,35 | -19,7 | — | -24,3 | -4,2 | 0 | — |
| door_palm_04.ogg | door_palm | 1 | 0,37 | -19,7 | — | -24,6 | -1,5 | 1 | — |
| door_prayer.ogg | *нет* | 1 | 5,00 | -21,9 | -27,9 | -27,3 | -15,1 | 16 | — |
| door_slam_01.ogg | door_slam, alarm_door_creak | 1 | 1,87 | -15,0 | -24,1 | -26,7 | -4,2 | 0 | — |
| door_sob.ogg | *нет* | 1 | 1,61 | -23,0 | -26,6 | -28,4 | -12,4 | 9 | — |
| embers_loop.ogg | embers | 1 | 4,43 | -24,4 | -32,4 | -35,5 | -2,9 | 0 | ×0,0, 1,5 дБ |
| fire_crackle_loop.ogg | fire_crackle, fire_crackle_far | 1 | 24,00 | -18,6 | -31,0 | -35,3 | -1,5 | 6 | ×0,0, -3,9 дБ |
| gasp_wake_01.ogg | gasp_wake | 1 | 0,99 | -15,2 | — | -21,4 | -8,3 | 4 | — |
| gasp_wake_02.ogg | gasp_wake | 1 | 0,67 | -15,1 | — | -18,3 | -3,9 | 1 | — |
| gasp_wake_03.ogg | gasp_wake | 1 | 1,35 | -15,0 | -22,7 | -22,8 | -4,3 | 2 | — |
| gasp_wake_04.ogg | gasp_wake | 1 | 0,51 | -15,0 | — | -20,1 | -7,0 | 2 | — |
| gate_rattle_01.ogg | gate_rattle | 1 | 3,66 | -18,5 | -28,3 | -31,1 | -2,8 | 1 | — |
| gate_rattle_02.ogg | gate_rattle | 1 | 1,40 | -18,1 | -21,2 | -26,0 | -1,2 | 2 | — |
| gate_rattle_03.ogg | gate_rattle | 1 | 1,20 | -18,3 | -22,1 | -26,8 | -2,5 | 4 | — |
| gate_rattle_04.ogg | gate_rattle | 1 | 2,90 | -18,3 | -29,0 | -30,5 | -2,3 | 3 | — |
| grab_01.ogg | shove, grab (прежний) | 1 | 0,88 | -12,0 | — | -17,2 | -9,1 | 0 | — |
| grab_02.ogg | shove, grab (прежний) | 1 | 0,88 | -12,0 | — | -17,2 | -9,1 | 0 | — |
| grab_new_01.ogg | grab | 1 | 0,70 | -19,1 | — | -22,1 | -11,1 | 0 | — |
| grab_new_02.ogg | grab | 1 | 0,70 | -19,3 | — | -21,9 | -10,8 | 0 | — |
| grab_new_03.ogg | grab | 1 | 0,70 | -19,2 | — | -23,2 | -11,3 | 0 | — |
| grille_open_01.ogg | grille_open | 1 | 4,59 | -17,0 | -23,2 | -24,7 | -6,9 | 1 | — |
| grille_open_02.ogg | grille_open | 1 | 7,63 | -16,9 | -27,1 | -31,5 | -3,7 | 1 | — |
| groan_pain_01.ogg | groan_pain | 1 | 0,45 | -14,8 | — | -19,8 | -1,4 | 5 | — |
| groan_pain_02.ogg | groan_pain | 1 | 0,68 | -14,1 | — | -19,0 | -2,2 | 2 | — |
| hammer_nail_01.ogg | *нет* | 1 | 0,52 | -24,6 | — | -31,0 | -3,7 | 4 | — |
| hammer_nail_02.ogg | *нет* | 1 | 0,52 | -24,7 | — | -31,0 | -1,9 | 3 | — |
| hammer_nail_03.ogg | *нет* | 1 | 0,52 | -24,7 | — | -31,0 | -4,1 | 6 | — |
| hammer_nail_04.ogg | *нет* | 1 | 0,52 | -24,7 | — | -31,0 | -6,0 | 6 | — |
| hammer_nail_05.ogg | *нет* | 1 | 0,52 | -24,7 | — | -30,9 | -6,4 | 10 | — |
| hammer_nail_06.ogg | *нет* | 1 | 0,52 | -25,1 | — | -31,4 | -6,4 | 7 | — |
| hammer_nail_07.ogg | hammer_far | 1 | 0,38 | -19,6 | — | -24,5 | -1,7 | 1 | — |
| hammer_nail_08.ogg | hammer_far | 1 | 0,37 | -19,9 | — | -24,8 | -2,0 | 4 | — |
| hammer_nail_09.ogg | hammer_far | 1 | 0,39 | -20,2 | — | -25,2 | -1,7 | 4 | — |
| hammer_nail_10.ogg | *нет* | 1 | 0,52 | -22,2 | — | -28,6 | -2,3 | 0 | — |
| hammer_nail_11.ogg | *нет* | 1 | 0,55 | -22,4 | — | -29,0 | -3,9 | 0 | — |
| hammer_nail_12.ogg | *нет* | 1 | 0,52 | -22,4 | — | -28,8 | -4,2 | 0 | — |
| hammer_nail_13.ogg | *нет* | 1 | 0,52 | -22,2 | — | -28,6 | -7,1 | 0 | — |
| hammer_nail_14.ogg | *нет* | 1 | 0,52 | -22,5 | — | -28,9 | -8,2 | 3 | — |
| hammer_nail_15.ogg | *нет* | 1 | 0,52 | -22,3 | — | -28,7 | -6,2 | 0 | — |
| heartbeat_01.ogg | heartbeat (прежний) | 1 | 0,51 | -16,0 | — | -20,2 | -5,1 | 3 | — |
| heartbeat_02.ogg | heartbeat (прежний) | 1 | 0,51 | -16,0 | — | -20,3 | -4,5 | 3 | — |
| heartbeat_03.ogg | heartbeat (прежний) | 1 | 0,51 | -16,0 | — | -20,9 | -5,7 | 3 | — |
| heartbeat_new_01.ogg | heartbeat | 1 | 0,52 | -16,2 | — | -19,9 | -3,4 | 1 | — |
| heartbeat_new_02.ogg | heartbeat | 1 | 0,50 | -16,2 | — | -20,3 | -2,9 | 0 | — |
| heartbeat_new_03.ogg | heartbeat | 1 | 0,50 | -16,2 | — | -20,0 | -2,9 | 1 | — |
| hide_in_01.ogg | hide_in | 1 | 0,90 | -35,1 | — | -41,6 | -18,8 | 0 | — |
| hide_in_02.ogg | hide_in | 1 | 0,92 | -35,1 | — | -42,0 | -19,3 | 0 | — |
| hide_out_01.ogg | hide_out | 1 | 0,70 | -35,0 | — | -41,2 | -18,8 | 0 | — |
| hide_out_02.ogg | hide_out | 1 | 0,70 | -35,1 | — | -41,4 | -19,7 | 0 | — |
| hit_head.ogg | hit_head (прежний) | 1 | 0,49 | -9,2 | — | -15,2 | -1,4 | 0 | — |
| hit_head_new_01.ogg | hit_head | 1 | 0,46 | -9,3 | — | -15,0 | -1,4 | 1 | — |
| hit_wet_01.ogg | hit_wet (прежний) | 1 | 0,55 | -17,0 | — | -23,4 | -2,8 | 0 | — |
| hit_wet_02.ogg | hit_wet (прежний) | 1 | 0,79 | -16,8 | — | -24,9 | -3,7 | 0 | — |
| hit_wet_03.ogg | hit_wet (прежний) | 1 | 0,62 | -16,9 | — | -23,8 | -1,7 | 0 | — |
| hit_wet_04.ogg | hit_wet (прежний) | 1 | 0,89 | -16,9 | — | -25,3 | -3,4 | 0 | — |
| hit_wet_new_01.ogg | hit_wet | 1 | 0,60 | -17,0 | — | -23,9 | -3,4 | 0 | — |
| hit_wet_new_02.ogg | hit_wet | 1 | 0,60 | -17,0 | — | -24,0 | -3,4 | 0 | — |
| hit_wet_new_03.ogg | hit_wet | 1 | 0,60 | -16,9 | — | -23,9 | -3,0 | 1 | — |
| hit_wet_new_04.ogg | hit_wet | 1 | 0,60 | -16,9 | — | -23,9 | -4,5 | 0 | — |
| hit_wet_new_05.ogg | hit_wet | 1 | 0,60 | -16,9 | — | -23,9 | -3,2 | 0 | — |
| industrial_loop.ogg | industrial_loop | 2 | 17,93 | -18,7 | -23,9 | -23,4 | -7,1 | 1 | ×1,2, 1,7 дБ |
| key_in_jar_01.ogg | key_in_jar | 1 | 0,62 | -29,3 | — | -35,8 | -12,7 | 0 | — |
| key_in_jar_02.ogg | key_in_jar | 1 | 0,60 | -29,1 | — | -35,8 | -11,3 | 1 | — |
| key_pickup_01.ogg | key_pickup | 1 | 0,65 | -20,1 | — | -25,8 | -5,1 | 2 | — |
| key_pickup_02.ogg | key_pickup | 1 | 0,70 | -20,0 | — | -26,5 | -5,7 | 1 | — |
| ladder_drag_01.ogg | ladder_drag | 1 | 1,77 | -15,9 | -21,6 | -23,8 | -3,1 | 4 | — |
| lamp_off_01.ogg | lamp_off | 1 | 0,40 | -36,2 | — | -40,0 | -18,8 | 1 | — |
| lamp_off_02.ogg | lamp_off | 1 | 0,40 | -36,2 | — | -40,4 | -21,7 | 1 | — |
| lamp_on_01.ogg | lamp_on | 1 | 0,40 | -32,2 | — | -35,6 | -19,4 | 1 | — |
| lamp_on_02.ogg | lamp_on | 1 | 0,40 | -32,0 | — | -36,5 | -21,6 | 0 | — |
| lamp_take_01.ogg | lamp_take | 1 | 0,72 | -31,5 | — | -37,6 | -15,6 | 0 | — |
| market_crowd.ogg | ambience_day_crowd | 2 | 74,00 | -22,8 | -24,1 | -26,8 | -10,4 | 2 | ×2,1, -1,2 дБ |
| menu_move_01.ogg | menu_move | 1 | 0,12 | -28,8 | — | -28,8 | -3,1 | 0 | — |
| menu_select_01.ogg | menu_select | 1 | 0,52 | -23,1 | — | -27,9 | -9,7 | 1 | — |
| mimic_call.ogg | mimic_call | 1 | 3,05 | -13,0 | -16,7 | -20,1 | -1,1 | 0 | — |
| mimic_open.ogg | mimic_open | 1 | 2,62 | -13,2 | -19,7 | -21,8 | -2,0 | 0 | — |
| padlock_open_01.ogg | padlock_open | 1 | 1,12 | -21,2 | -25,3 | -28,6 | -1,8 | 4 | — |
| parchment_01.ogg | parchment | 1 | 1,21 | -23,9 | -27,5 | -29,8 | -1,5 | 4 | — |
| parchment_02.ogg | parchment | 1 | 1,98 | -24,1 | -29,8 | -31,2 | -3,4 | 4 | — |
| parchment_03.ogg | parchment | 1 | 0,96 | -24,1 | — | -31,0 | -2,5 | 4 | — |
| parchment_04.ogg | parchment | 1 | 1,74 | -24,0 | -29,6 | -30,8 | -3,7 | 4 | — |
| pot_break_01.ogg | pot_break | 1 | 1,00 | -20,0 | -28,9 | -28,8 | -4,2 | 1 | — |
| pot_break_02.ogg | pot_break | 1 | 1,58 | -19,9 | -25,3 | -31,1 | -2,0 | 1 | — |
| pot_break_03.ogg | pot_break | 1 | 2,38 | -20,0 | -30,4 | -32,9 | -1,7 | 1 | — |
| pot_break_04.ogg | pot_break | 1 | 1,91 | -20,2 | -23,6 | -30,3 | -7,8 | 2 | — |
| pot_break_05.ogg | pot_break | 1 | 2,40 | -20,0 | -25,2 | -27,6 | -6,0 | 2 | — |
| pot_break_06.ogg | pot_break | 1 | 2,60 | -19,9 | -27,0 | -31,0 | -7,5 | 2 | — |
| pot_wobble_01.ogg | pot_wobble (прежний) | 1 | 0,88 | -20,5 | — | -28,1 | -9,9 | 4 | — |
| pot_wobble_02.ogg | pot_wobble (прежний) | 1 | 0,79 | -20,5 | — | -24,8 | -1,5 | 4 | — |
| pot_wobble_03.ogg | pot_wobble (прежний) | 1 | 1,02 | -20,6 | -26,4 | -26,0 | -2,8 | 4 | — |
| pot_wobble_new_01.ogg | pot_wobble | 1 | 0,90 | -20,5 | — | -25,5 | -10,5 | 1 | — |
| pot_wobble_new_02.ogg | pot_wobble | 1 | 0,92 | -20,5 | — | -24,5 | -7,6 | 1 | — |
| pot_wobble_new_03.ogg | pot_wobble | 1 | 0,90 | -20,5 | — | -25,2 | -10,9 | 1 | — |
| pot_wobble_new_04.ogg | pot_wobble | 1 | 0,90 | -20,5 | — | -26,5 | -10,0 | 0 | — |
| prayer_choir.ogg | prayer_choir | 2 | 149,82 | -23,5 | -29,8 | -32,5 | -14,1 | 14 | ×4,9, -2,2 дБ |
| prayer_choir_mono.ogg | prayer_choir_3d | 1 | 149,82 | -22,4 | -31,5 | -31,3 | -13,3 | 3 | ×3,0, -1,9 дБ |
| ring_ears_01.ogg | ring_ears | 1 | 7,00 | -24,0 | -27,4 | -31,2 | -14,3 | 4 | — |
| ritual_far_01.ogg | ritual_far | 1 | 30,50 | -20,2 | -25,9 | -25,2 | -11,0 | 0 | ×0,9, 0,8 дБ |
| rubble_fall_01.ogg | alarm_stone_fall | 1 | 1,26 | -25,6 | -30,1 | -32,5 | -10,3 | 1 | — |
| rubble_fall_02.ogg | *нет* | 1 | 2,48 | -25,6 | -35,5 | -35,8 | -8,1 | 3 | — |
| rubble_fall_03.ogg | alarm_stone_fall | 1 | 1,69 | -25,6 | -34,3 | -34,8 | -8,7 | 4 | — |
| rubble_fall_04.ogg | *нет* | 1 | 1,22 | -25,3 | -30,7 | -32,0 | -8,7 | 8 | — |
| rubble_fall_05.ogg | *нет* | 1 | 1,59 | -25,8 | -35,6 | -35,4 | -1,8 | 3 | — |
| rubble_fall_06.ogg | *нет* | 1 | 1,68 | -25,8 | -32,6 | -32,8 | -2,7 | 2 | — |
| rubble_fall_07.ogg | *нет* | 1 | 1,77 | -25,5 | -31,1 | -32,8 | -7,1 | 2 | — |
| saint_chant_01.ogg | saint_chant_01 | 1 | 52,43 | -15,3 | -25,1 | -24,6 | -6,2 | 0 | ×0,3, -1,8 дБ |
| saint_chant_02.ogg | saint_chant_02 | 1 | 46,00 | -16,3 | -25,4 | -24,8 | -6,8 | 0 | ×0,4, -3,6 дБ |
| saint_chant_03.ogg | saint_chant_03 | 1 | 41,74 | -16,0 | -25,2 | -24,8 | -6,0 | 0 | ×0,1, -1,2 дБ |
| saint_chant_phrase_01.ogg | *нет* | 1 | 10,35 | -15,9 | -21,9 | -22,2 | -7,3 | 9 | — |
| saint_drone_01.ogg | saint_drone | 1 | 3,80 | -21,1 | -24,0 | -23,4 | -10,5 | 0 | ×0,3, -1,2 дБ |
| saint_growl_01.ogg | saint_growl | 1 | 2,88 | -13,9 | -18,4 | -18,2 | -7,9 | 4 | — |
| saint_growl_02.ogg | saint_growl | 1 | 3,60 | -13,9 | -17,5 | -16,9 | -7,8 | 5 | — |
| saint_growl_03.ogg | saint_growl | 1 | 2,62 | -13,9 | -18,7 | -18,4 | -8,0 | 2 | — |
| saint_growl_04.ogg | saint_growl | 1 | 3,60 | -13,9 | -17,3 | -16,9 | -7,8 | 3 | — |
| saint_growl_05.ogg | saint_growl | 1 | 3,60 | -13,9 | -17,0 | -16,5 | -7,7 | 7 | — |
| saint_growl_06.ogg | saint_growl | 1 | 3,60 | -13,9 | -18,1 | -17,5 | -7,7 | 6 | — |
| saint_growl_07.ogg | saint_growl | 1 | 3,46 | -13,9 | -19,5 | -18,9 | -7,3 | 7 | — |
| saint_growl_08.ogg | saint_growl | 1 | 3,60 | -13,9 | -17,6 | -17,0 | -8,6 | 6 | — |
| saint_mumble_01.ogg | saint_mumble | 1 | 25,52 | -18,1 | -26,0 | -25,4 | -7,7 | 0 | ×0,0, -7,3 дБ |
| saint_sniff_01.ogg | saint_sniff | 1 | 0,93 | -19,2 | — | -25,4 | -2,6 | 4 | — |
| saint_sniff_02.ogg | saint_sniff | 1 | 1,05 | -19,2 | -22,9 | -25,4 | -2,8 | 4 | — |
| scream_man_01.ogg | scream_man | 1 | 2,03 | -13,5 | -18,0 | -19,2 | -2,6 | 4 | — |
| scream_man_02.ogg | scream_man | 1 | 2,38 | -13,1 | -18,5 | -19,4 | -1,8 | 7 | — |
| scream_man_03.ogg | scream_man | 1 | 1,87 | -13,5 | -15,9 | -17,4 | -3,8 | 6 | — |
| scream_man_04.ogg | scream_man | 1 | 2,41 | -13,5 | -18,6 | -19,8 | -5,2 | 4 | — |
| scream_man_05.ogg | scream_man | 1 | 2,71 | -13,5 | -17,0 | -17,9 | -3,9 | 4 | — |
| scream_man_06.ogg | scream_man | 1 | 2,57 | -13,7 | -19,9 | -20,9 | -1,7 | 2 | — |
| scream_pain_01.ogg | scream_pain | 1 | 2,71 | -11,1 | -19,1 | -19,4 | -2,4 | 4 | — |
| scream_pain_02.ogg | scream_pain | 1 | 3,67 | -11,3 | -15,1 | -18,2 | -1,3 | 4 | — |
| shard_break_01.ogg | shard_break | 1 | 0,67 | -20,5 | — | -24,4 | -3,3 | 2 | — |
| shard_break_02.ogg | shard_break | 1 | 0,58 | -21,6 | — | -28,4 | -2,7 | 4 | — |
| shard_break_03.ogg | shard_break | 1 | 0,58 | -22,0 | — | -28,8 | -2,5 | 1 | — |
| shard_break_04.ogg | shard_break | 1 | 0,59 | -21,6 | — | -28,2 | -3,4 | 2 | — |
| shard_break_05.ogg | shard_break | 1 | 0,62 | -21,6 | — | -28,2 | -2,5 | 4 | — |
| shard_break_06.ogg | shard_break | 1 | 0,70 | -19,6 | — | -22,6 | -3,3 | 1 | — |
| shard_break_07.ogg | shard_break | 1 | 0,83 | -21,4 | — | -28,0 | -3,1 | 4 | — |
| shard_break_08.ogg | shard_break | 1 | 0,87 | -21,3 | — | -27,7 | -2,7 | 2 | — |
| shard_break_09.ogg | shard_break | 1 | 0,82 | -20,8 | — | -28,3 | -3,0 | 4 | — |
| shroud_drop_01.ogg | *нет* | 1 | 3,80 | -22,9 | -28,1 | -30,6 | -11,5 | 4 | — |
| shroud_drop_02.ogg | *нет* | 1 | 3,99 | -23,2 | -27,7 | -29,0 | -7,5 | 3 | — |
| shuffle_01.ogg | angel_scrape (прежний), alarm_shuffle | 1 | 2,93 | -21,6 | -25,3 | -29,2 | -7,0 | 1 | — |
| shuffle_02.ogg | angel_scrape (прежний), alarm_shuffle | 1 | 3,48 | -21,5 | -25,9 | -30,1 | -8,7 | 3 | — |
| shuffle_03.ogg | angel_scrape (прежний), alarm_shuffle | 1 | 3,36 | -21,4 | -26,6 | -31,0 | -9,4 | 2 | — |
| steps_barefoot_01.ogg | steps_barefoot | 1 | 0,34 | -30,2 | — | -32,5 | -4,9 | 2 | — |
| steps_barefoot_02.ogg | steps_barefoot | 1 | 0,33 | -29,8 | — | -33,0 | -3,0 | 3 | — |
| steps_barefoot_03.ogg | steps_barefoot | 1 | 0,32 | -30,2 | — | -32,2 | -5,0 | 2 | — |
| steps_barefoot_04.ogg | steps_barefoot | 1 | 0,32 | -30,0 | — | -32,4 | -4,9 | 2 | — |
| steps_barefoot_05.ogg | steps_barefoot | 1 | 0,33 | -30,2 | — | -33,8 | -8,7 | 2 | — |
| steps_barefoot_06.ogg | steps_barefoot | 1 | 0,46 | -29,7 | — | -33,2 | -4,5 | 2 | — |
| steps_barefoot_07.ogg | steps_barefoot | 1 | 0,41 | -29,5 | — | -34,5 | -8,8 | 7 | — |
| steps_barefoot_08.ogg | steps_barefoot | 1 | 0,43 | -30,3 | — | -35,1 | -3,1 | 3 | — |
| steps_barefoot_09.ogg | steps_barefoot | 1 | 0,34 | -30,0 | — | -33,5 | -3,8 | 3 | — |
| steps_barefoot_10.ogg | steps_barefoot | 1 | 0,33 | -29,9 | — | -32,1 | -1,2 | 3 | — |
| steps_stairs_01.ogg | step_stairs | 1 | 0,31 | -24,3 | — | -28,5 | -4,2 | 7 | — |
| steps_stairs_02.ogg | step_stairs | 1 | 0,34 | -24,2 | — | -28,7 | -4,6 | 6 | — |
| steps_stairs_03.ogg | step_stairs | 1 | 0,31 | -24,3 | — | -28,4 | -2,1 | 6 | — |
| steps_stairs_04.ogg | step_stairs | 1 | 0,31 | -24,2 | — | -28,4 | -6,5 | 3 | — |
| steps_stairs_05.ogg | step_stairs | 1 | 0,31 | -23,9 | — | -28,0 | -5,5 | 3 | — |
| steps_stairs_06.ogg | step_stairs | 1 | 0,34 | -24,2 | — | -28,6 | -6,0 | 3 | — |
| steps_stairs_07.ogg | step_stairs | 1 | 0,31 | -24,2 | — | -28,4 | -1,8 | 10 | — |
| steps_stairs_08.ogg | step_stairs | 1 | 0,31 | -24,3 | — | -28,4 | -4,3 | 3 | — |
| steps_stairs_09.ogg | step_stairs | 1 | 0,31 | -24,5 | — | -28,6 | -4,5 | 4 | — |
| steps_stairs_10.ogg | step_stairs | 1 | 0,31 | -24,2 | — | -28,0 | -3,4 | 4 | — |
| steps_stone_01.ogg | step_stone | 1 | 0,30 | -19,5 | — | -23,5 | -5,7 | 4 | — |
| steps_stone_02.ogg | step_stone | 1 | 0,30 | -19,5 | — | -23,4 | -7,1 | 2 | — |
| steps_stone_03.ogg | step_stone | 1 | 0,30 | -19,6 | — | -23,5 | -9,6 | 3 | — |
| steps_stone_04.ogg | step_stone | 1 | 0,30 | -19,6 | — | -23,5 | -3,1 | 4 | — |
| steps_stone_05.ogg | step_stone | 1 | 0,30 | -19,7 | — | -23,6 | -7,8 | 3 | — |
| steps_stone_06.ogg | step_stone | 1 | 0,30 | -19,4 | — | -23,3 | -5,1 | 3 | — |
| steps_stone_07.ogg | step_stone | 1 | 0,32 | -19,6 | — | -23,8 | -8,4 | 3 | — |
| steps_stone_08.ogg | step_stone | 1 | 0,30 | -19,6 | — | -23,5 | -6,0 | 2 | — |
| steps_stone_09.ogg | step_stone | 1 | 0,30 | -19,3 | — | -23,1 | -5,8 | 4 | — |
| steps_stone_10.ogg | step_stone | 1 | 0,32 | -19,2 | — | -23,4 | -6,2 | 2 | — |
| steps_stone_11.ogg | step_stone | 1 | 0,32 | -19,2 | — | -23,4 | -5,1 | 4 | — |
| steps_stone_12.ogg | step_stone | 1 | 0,30 | -19,6 | — | -23,5 | -7,5 | 3 | — |
| steps_stone_run_01.ogg | step_stone_run | 1 | 0,21 | -21,1 | — | -23,6 | -1,8 | 3 | — |
| steps_stone_run_02.ogg | step_stone_run | 1 | 0,21 | -21,0 | — | -23,5 | -1,6 | 3 | — |
| steps_stone_run_03.ogg | step_stone_run | 1 | 0,21 | -20,2 | — | -22,7 | -1,7 | 4 | — |
| steps_stone_run_04.ogg | step_stone_run | 1 | 0,21 | -21,2 | — | -23,6 | -1,4 | 3 | — |
| steps_stone_run_05.ogg | step_stone_run | 1 | 0,21 | -21,1 | — | -23,6 | -1,7 | 2 | — |
| steps_stone_run_06.ogg | step_stone_run | 1 | 0,21 | -20,4 | — | -22,8 | -1,6 | 3 | — |
| stone_drop_01.ogg | stone_drop | 1 | 0,57 | -25,5 | — | -32,3 | -3,5 | 4 | — |
| stone_drop_02.ogg | stone_drop | 1 | 0,43 | -25,1 | — | -29,3 | -1,3 | 1 | — |
| stone_drop_03.ogg | stone_drop | 1 | 0,63 | -25,2 | — | -31,1 | -3,7 | 7 | — |
| stone_drop_04.ogg | stone_drop | 1 | 0,40 | -25,1 | — | -29,9 | -2,8 | 3 | — |
| stone_drop_05.ogg | stone_drop | 1 | 0,44 | -25,5 | — | -30,1 | -4,0 | 3 | — |
| stone_fall_01.ogg | alarm_stone_fall | 1 | 1,45 | -23,7 | -36,4 | -33,9 | -2,5 | 0 | — |
| struggle_01.ogg | struggle | 1 | 0,89 | -15,1 | — | -20,0 | -1,0 | 7 | — |
| throw_swing_01.ogg | throw_swing | 1 | 0,30 | -32,2 | — | -35,9 | -17,7 | 1 | — |
| throw_swing_02.ogg | throw_swing | 1 | 0,30 | -32,2 | — | -36,1 | -16,0 | 0 | — |
| throw_swing_03.ogg | throw_swing | 1 | 0,30 | -32,3 | — | -36,0 | -17,9 | 0 | — |
| thud_far_01.ogg | thud_far (прежний) | 1 | 2,38 | -14,1 | -25,1 | -25,8 | -6,4 | 0 | — |
| thud_far_02.ogg | thud_far (прежний) | 1 | 2,99 | -15,0 | -26,9 | -27,5 | -7,1 | 0 | — |
| thud_far_new_01.ogg | thud_far, alarm_distant_thud | 1 | 1,50 | -15,2 | -25,6 | -25,8 | -5,0 | 1 | — |
| thud_far_new_02.ogg | thud_far, alarm_distant_thud | 1 | 1,50 | -15,0 | -25,7 | -25,8 | -4,9 | 0 | — |
| thud_far_new_03.ogg | thud_far, alarm_distant_thud | 1 | 1,50 | -15,1 | -25,6 | -25,6 | -5,3 | 1 | — |
| thud_far_new_04.ogg | thud_far, alarm_distant_thud | 1 | 1,50 | -15,1 | -24,0 | -25,9 | -4,0 | 0 | — |
| toll_low_01.ogg | angel_strike, angel_burn (прежний) | 1 | 6,88 | -16,1 | -21,7 | -21,2 | -6,9 | 8 | — |
| voice_messenger_01.ogg | voice_messenger_1 | 1 | 3,64 | -11,1 | -17,2 | -19,8 | -1,7 | 0 | — |
| voice_messenger_02.ogg | voice_messenger_2 | 1 | 2,90 | -13,8 | -21,4 | -23,3 | -2,2 | 0 | — |
| voice_messenger_03.ogg | voice_messenger_3 | 1 | 3,85 | -10,6 | -15,9 | -17,0 | -1,7 | 0 | — |
| voice_messenger_04.ogg | voice_messenger_4 | 1 | 3,53 | -9,6 | -15,9 | -18,0 | -1,7 | 0 | — |
| voice_messenger_05.ogg | voice_messenger_5 | 1 | 2,30 | -11,3 | -18,0 | -19,6 | -2,4 | 0 | — |
| wake_groan_01.ogg | wake_groan | 1 | 1,65 | -17,0 | -22,9 | -22,6 | -7,3 | 2 | — |
| wake_groan_02.ogg | wake_groan | 1 | 0,77 | -17,3 | — | -21,5 | -6,6 | 0 | — |
| wake_groan_03.ogg | wake_groan | 1 | 0,75 | -17,1 | — | -19,9 | -4,7 | 0 | — |
| wake_groan_04.ogg | wake_groan | 1 | 0,83 | -17,3 | — | -22,4 | -4,5 | 1 | — |
| wake_groan_05.ogg | wake_groan | 1 | 0,77 | -17,7 | — | -22,1 | -1,6 | 1 | — |
| wake_groan_06.ogg | wake_groan | 1 | 1,57 | -16,9 | -23,5 | -22,8 | -9,4 | 2 | — |
| wake_groan_07.ogg | *нет* | 1 | 0,83 | -16,9 | — | -22,7 | -10,1 | 4 | — |
| wake_groan_08.ogg | *нет* | 1 | 1,24 | -17,0 | -21,7 | -21,5 | -11,7 | 0 | — |
| well_bucket_01.ogg | well_bucket | 1 | 1,00 | -24,9 | — | -32,9 | -9,2 | 0 | — |
| well_winch_01.ogg | well_winch | 1 | 2,40 | -27,7 | -35,5 | -36,1 | -17,0 | 0 | — |
| whisper_01.ogg | whisper | 1 | 2,25 | -19,6 | -26,0 | -29,9 | -2,4 | 0 | — |
| whisper_02.ogg | whisper | 1 | 2,17 | -19,3 | -26,9 | -29,8 | -2,9 | 0 | — |
| whisper_03.ogg | whisper | 1 | 2,41 | -19,2 | -23,8 | -27,3 | -4,5 | 0 | — |
| wind_drone.ogg | wind_drone | 2 | 24,00 | -25,2 | -27,0 | -29,4 | -15,5 | 2 | ×1,8, -0,1 дБ |
| wood_clack_01.ogg | wood_clack (прежний) | 1 | 0,23 | -23,7 | — | -26,6 | -1,8 | 1 | — |
| wood_clack_02.ogg | wood_clack (прежний) | 1 | 0,28 | -23,9 | — | -27,5 | -2,2 | 7 | — |
| wood_clack_03.ogg | wood_clack (прежний) | 1 | 0,28 | -23,7 | — | -27,3 | -4,5 | 0 | — |
| wood_clack_04.ogg | wood_clack (прежний) | 1 | 0,30 | -23,5 | — | -27,5 | -1,7 | 4 | — |
| wood_clack_05.ogg | wood_clack (прежний) | 1 | 0,28 | -23,2 | — | -26,8 | -2,2 | 1 | — |
| wood_clack_new_01.ogg | wood_clack | 1 | 0,30 | -24,2 | — | -28,1 | -5,5 | 0 | — |
| wood_clack_new_02.ogg | wood_clack | 1 | 0,30 | -23,8 | — | -27,8 | -5,5 | 0 | — |
| wood_clack_new_03.ogg | wood_clack | 1 | 0,30 | -23,9 | — | -27,8 | -3,4 | 0 | — |
| wood_clack_new_04.ogg | wood_clack | 1 | 0,30 | -24,1 | — | -28,0 | -3,9 | 1 | — |
| wood_clack_new_05.ogg | wood_clack | 1 | 0,30 | -23,8 | — | -27,7 | -3,4 | 0 | — |
| wood_drag_01.ogg | wood_drag | 1 | 1,04 | -14,2 | -21,8 | -22,3 | -1,7 | 4 | — |
| wood_fall_01.ogg | wood_fall (прежний) | 1 | 0,88 | -21,0 | — | -27,6 | -2,0 | 4 | — |
| wood_fall_02.ogg | wood_fall (прежний) | 1 | 0,82 | -20,8 | — | -28,9 | -1,6 | 9 | — |
| wood_fall_03.ogg | wood_fall (прежний) | 1 | 1,00 | -21,0 | — | -28,3 | -3,9 | 2 | — |
| wood_fall_new_01.ogg | wood_fall | 1 | 0,90 | -21,1 | — | -28,8 | -6,8 | 0 | — |
| wood_fall_new_02.ogg | wood_fall | 1 | 0,92 | -21,0 | — | -27,9 | -6,3 | 1 | — |
| wood_fall_new_03.ogg | wood_fall | 1 | 0,90 | -21,1 | — | -26,8 | -6,5 | 1 | — |
| wood_fall_new_04.ogg | wood_fall | 1 | 0,90 | -21,1 | — | -27,6 | -8,3 | 0 | — |
| wood_strain_01.ogg | wood_strain | 1 | 2,39 | -27,6 | -33,1 | -33,2 | -15,6 | 4 | — |
| wood_strain_02.ogg | wood_strain | 1 | 1,65 | -27,7 | -31,7 | -32,9 | -17,3 | 4 | — |
| wood_strain_03.ogg | wood_strain | 1 | 1,56 | -27,5 | -35,2 | -34,9 | -16,8 | 4 | — |
| wood_strain_04.ogg | wood_strain | 1 | 1,68 | -27,6 | -31,4 | -31,9 | -16,7 | 4 | — |
| wood_strain_05.ogg | wood_strain | 1 | 1,48 | -27,6 | -31,1 | -31,5 | -15,6 | 4 | — |

## Баланс у слушателя

Что получается из файла + `db` реестра + затухания по расстоянию (`tools/audio/mix_table.py`), дБFS. У петель — «обычно…громко» (у напева «громко» — сама фраза). Добавки из кода (бег +1, присед −7, напев в погоне +2, ищет −7), фильтры и эхо сюда не входят. За одной стеной прямой звук мира теряет 6 дБ, голоса и шаги святых — 3,5 дБ. За глубокой преградой потери в 1,8 раза больше. Эхо теряет 40 % от этих значений в дБ. «·» — дальше дальности, не слышно.

| Звук | Шина | Файл: обычно / громко | db | unit / range | Не из точки | 1,5 м | 3 м | 6 м | 12 м | 15 м | 25 м |
|---|---|---|---|---|---|---|---|---|---|---|---|
| ambient_drone | Ambience | −30 / −20 | -8 | — | −38 (до −28) |  |  |  |  |  |  |
| wind_drone | Ambience | −30 / −28 | -12 | — | −42 (до −40) |  |  |  |  |  |  |
| ambience_day_crowd | Ambience | −27 / −25 | -10 | — | −37 (до −35) |  |  |  |  |  |  |
| dark_ambience | Ambience | −27 / −24 | -8 | — | −35 (до −32) |  |  |  |  |  |  |
| industrial_loop | Music | −24 / −21 | -10 | — | −34 (до −31) |  |  |  |  |  |  |
| birds | Ambience | −31 / −25 | -6 | 6 / 60 |  | −35…−28 | −35…−28 | −38…−32 | −45…−39 | −48…−41 | −54…−48 |
| dogs | Ambience | −43 / −24 | -4 | 8 / 70 |  | −45…−25 | −45…−25 | −46…−26 | −53…−33 | −55…−36 | −61…−42 |
| distant_singing | Ambience | −26 / −23 | -4 | 10 / 90 |  | −27…−24 | −27…−25 | −28…−25 | −33…−30 | −35…−32 | −41…−38 |
| crowd_panic | Ambience | −18 / −18 | -6 | — | −24 (до −24) |  |  |  |  |  |  |
| crowd_stampede | Ambience | −19 / −19 | -11.5 | — | −31 (до −30) |  |  |  |  |  |  |
| scream_man | Voices | −14 | -6 | 3 / 60 |  | −17 | −20 | −26 | −33 | −36 | −43 |
| shove | SFX | −12 | -5 | — | −17 |  |  |  |  |  |  |
| hit_head | SFX | −9 | -3 | — | −12 |  |  |  |  |  |  |
| ring_ears | SFX | −24 | -6 | — | −30 |  |  |  |  |  |  |
| body_fall | SFX | −11 | -6 | 2.5 / 35 |  | −14 | −19 | −26 | −34 | −37 | −48 |
| thud_far | SFX | −15 | -4 | 6 / 60 |  | −16 | −17 | −20 | −27 | −30 | −36 |
| gasp_wake | SFX | −15 | -8 | — | −23 |  |  |  |  |  |  |
| wake_groan | SFX | −17 | -10 | — | −27 |  |  |  |  |  |  |
| voice_messenger_1 | Voices | −11 | -7 | 2 / 25 |  | −16 | −23 | −30 | −39 | −44 | · |
| voice_messenger_2 | Voices | −14 | -4 | 2 / 25 |  | −16 | −22 | −30 | −39 | −43 | · |
| voice_messenger_3 | Voices | −11 | -7 | 2 / 25 |  | −16 | −22 | −30 | −39 | −43 | · |
| voice_messenger_4 | Voices | −10 | -8 | 2 / 25 |  | −16 | −22 | −30 | −39 | −43 | · |
| voice_messenger_5 | Voices | −11 | -7 | 2 / 25 |  | −16 | −23 | −30 | −40 | −44 | · |
| prayer_choir | Music | −34 / −28 | -6 | — | −40 (до −34) |  |  |  |  |  |  |
| prayer_choir_3d | Voices | −33 / −27 | -2 | 2.5 / 32 |  | −32…−26 | −37…−31 | −44…−38 | −52…−46 | −56…−50 | −68…−62 |
| angel_chord | Angel | −16 | -1.2 | 4 / 60 |  | −14 | −15 | −22 | −29 | −31 | −38 |
| angel_fear_not | Angel | −15 | -7 | 3 / 20 |  | −20 | −24 | −32 | −42 | −48 | · |
| angel_wings | Angel | −28 / −24 | -6 | 5 / 50 |  | −31…−27 | −31…−28 | −36…−33 | −44…−40 | −46…−43 | −54…−50 |
| angel_beat | Angel | −14 | -5 | 5 / 40 |  | −16 | −17 | −22 | −30 | −33 | −42 |
| angel_beat_chase | Angel | −13 | 0 | 6 / 50 |  | −10 | −11 | −14 | −21 | −24 | −31 |
| angel_clap | Angel | −15 | 0 | 5 / 40 |  | −12 | −13 | −18 | −26 | −29 | −37 |
| angel_strike | Angel | −16 | 0 | 8 / 60 |  | −13 | −14 | −15 | −22 | −24 | −31 |
| angel_burn | Angel | −18 | 4 | — | −14 |  |  |  |  |  |  |
| angel_wings_near | Angel | −18 | -2 | 4 / 20 |  | −18 | −19 | −27 | −38 | −44 | · |
| angel_scrape | Angel | −22 | -4 | 3.5 / 35 |  | −24 | −26 | −33 | −41 | −44 | −54 |
| saint_chant_01 | Voices | −25 / −21 | 3 | 2.5 / 50 |  | −20…−16 | −24…−20 | −31…−27 | −38…−34 | −41…−37 | −48…−44 |
| saint_chant_02 | Voices | −25 / −21 | 3 | 2.5 / 50 |  | −19…−15 | −24…−20 | −31…−27 | −38…−34 | −41…−37 | −48…−44 |
| saint_chant_03 | Voices | −25 / −22 | 3 | 2.5 / 50 |  | −20…−16 | −24…−21 | −31…−27 | −38…−35 | −41…−37 | −48…−45 |
| saint_mumble | Voices | −26 / −22 | 1 | 2.5 / 40 |  | −22…−18 | −27…−23 | −34…−30 | −41…−38 | −44…−41 | −53…−49 |
| saint_sniff | Voices | −19 | -10 | 2.5 / 24 |  | −27 | −32 | −39 | −49 | −53 | · |
| saint_drone | Voices | −23 / −23 | -8 | 2.5 / 40 |  | −29…−28 | −34…−33 | −40…−40 | −48…−47 | −51…−50 | −60…−59 |
| saint_growl | Voices | −14 | -7 | 2 / 30 |  | −19 | −25 | −32 | −41 | −44 | −58 |
| steps_barefoot | SFX | −30 | 2.5 | 3 / 24 |  | −25 | −29 | −36 | −46 | −50 | · |
| cloth_rustle | SFX | −24 | -11 | 2 / 12 |  | −34 | −41 | −51 | · | · | · |
| hit_wet | SFX | −17 | -2 | 3 / 40 |  | −16 | −20 | −26 | −34 | −37 | −46 |
| grab | SFX | −19 | -6 | 2 / 20 |  | −23 | −30 | −38 | −49 | −55 | · |
| struggle | SFX | −15 | -6 | — | −21 |  |  |  |  |  |  |
| breath_struggle | SFX | −18 | -6 | — | −24 |  |  |  |  |  |  |
| choke | SFX | −16 | -5 | — | −21 |  |  |  |  |  |  |
| whisper | Voices | −19 | 6 | 2 / 25 |  | −11 | −18 | −25 | −35 | −39 | · |
| step_stone | SFX | −20 | -12 | 1.5 / 18 |  | −32 | −39 | −47 | −59 | −67 | · |
| step_stone_run | SFX | −21 | -11.5 | 1.5 / 18 |  | −33 | −40 | −48 | −60 | −68 | · |
| step_stairs | SFX | −24 | -8.5 | 1.5 / 18 |  | −33 | −40 | −48 | −60 | −68 | · |
| breath_run | SFX | −15 | -19 | — | −34 |  |  |  |  |  |  |
| breath_tired | SFX | −18 | -18 | — | −36 |  |  |  |  |  |  |
| breath_calm | SFX | −21 | -22 | — | −43 |  |  |  |  |  |  |
| heartbeat | SFX | −16 | -4 | — | −20 |  |  |  |  |  |  |
| shard_break | SFX | −21 | -3 | 3 / 40 |  | −22 | −25 | −32 | −40 | −42 | −51 |
| pot_break | SFX | −20 | -1 | 3 / 40 |  | −18 | −22 | −28 | −36 | −39 | −48 |
| wood_fall | SFX | −21 | -1.5 | 3 / 40 |  | −20 | −23 | −30 | −38 | −41 | −50 |
| pot_wobble | SFX | −20 | -3 | 2.5 / 30 |  | −21 | −26 | −33 | −42 | −45 | −59 |
| stone_drop | SFX | −25 | -1 | 2.5 / 35 |  | −24 | −29 | −35 | −43 | −47 | −57 |
| wood_clack | SFX | −24 | -4 | 2.5 / 30 |  | −25 | −30 | −37 | −46 | −49 | −63 |
| mimic_call | Voices | −13 | 2 | 3 / 12 |  | −9 | −13 | −23 | · | · | · |
| centurion_last_words | Voices | −12 | -6 | 2 / 12 |  | −17 | −24 | −34 | · | · | · |
| mimic_open | Voices | −13 | 2 | 3 / 12 |  | −9 | −14 | −23 | · | · | · |
| wood_drag | SFX | −14 | -4 | 2.5 / 25 |  | −16 | −21 | −28 | −38 | −42 | · |
| parchment | SFX | −24 | -4 | — | −28 |  |  |  |  |  |  |
| gate_rattle | SFX | −18 | -6 | 3 / 30 |  | −22 | −25 | −32 | −41 | −44 | −58 |
| bolt_clank | SFX | −19 | -5 | 3 / 30 |  | −21 | −25 | −32 | −40 | −44 | −58 |
| wood_strain | SFX | −28 | 0 | 8 / 70 |  | −25 | −25 | −26 | −33 | −35 | −41 |
| fire_crackle | World | −42 / −28 | -1 | 2.5 / 18 |  | −41…−27 | −46…−32 | −54…−40 | −66…−52 | −74…−60 | · |
| fire_crackle_far | SFX | −42 / −28 | 0 | 8 / 70 |  | −39…−25 | −40…−26 | −40…−27 | −47…−33 | −50…−36 | −56…−42 |
| hammer_far | SFX | −20 | 2 | 8 / 70 |  | −15 | −15 | −16 | −23 | −25 | −32 |
| scream_pain | Voices | −11 | -2 | 6 / 70 |  | −10 | −11 | −14 | −21 | −23 | −29 |
| groan_pain | Voices | −14 | 0 | 6 / 60 |  | −12 | −12 | −15 | −22 | −25 | −31 |
| ritual_far | Voices | −25 / −23 | 0 | 8 / 70 |  | −23…−21 | −23…−21 | −24…−22 | −31…−29 | −33…−31 | −39…−37 |
| alarm_stone_fall | SFX | −26 | 2 | 3 / 40 |  | −21 | −24 | −31 | −39 | −42 | −50 |
| door_slam | SFX | −15 | -2 | 3 / 35 |  | −14 | −18 | −25 | −33 | −36 | −46 |
| alarm_door_creak | SFX | −19 | -2 | 3 / 40 |  | −18 | −22 | −28 | −36 | −39 | −48 |
| alarm_distant_thud | SFX | −15 | -7.5 | 6 / 60 |  | −20 | −20 | −24 | −31 | −33 | −40 |
| alarm_shuffle | SFX | −21 | 0 | 2.5 / 30 |  | −19 | −24 | −31 | −40 | −43 | −57 |
| grille_open | SFX | −17 | -2 | 4 / 45 |  | −16 | −17 | −24 | −31 | −34 | −42 |
| padlock_open | SFX | −21 | -2 | 3 / 30 |  | −21 | −24 | −31 | −40 | −43 | −57 |
| key_pickup | SFX | −20 | -4 | 2 / 15 |  | −22 | −30 | −38 | −54 | · | · |
| ladder_drag | SFX | −16 | -2 | 2.5 / 25 |  | −15 | −21 | −28 | −37 | −41 | · |
| beam_creak | SFX | −25 | 0 | 2 / 15 |  | −23 | −30 | −39 | −54 | · | · |
| embers | World | −37 / −29 | -3 | 1.5 / 10 |  | −42…−34 | −49…−41 | −60…−52 | · | · | · |
| alarm_boots | SFX | −20 | -2 | 4 / 50 |  | −19 | −20 | −27 | −34 | −37 | −44 |
| lamp_on | SFX | −32 | 0 | 0.6 / 8 |  | −42 | −50 | −64 | · | · | · |
| lamp_off | SFX | −36 | 0 | 0.6 / 8 |  | −46 | −54 | −68 | · | · | · |
| lamp_take | SFX | −32 | 0 | 1.5 / 12 |  | −33 | −40 | −50 | · | · | · |
| throw_swing | SFX | −32 | 0 | 0.6 / 8 |  | −42 | −50 | −64 | · | · | · |
| hide_in | SFX | −35 | 0 | 1 / 12 |  | −40 | −47 | −57 | · | · | · |
| hide_out | SFX | −35 | 0 | 1 / 12 |  | −40 | −47 | −57 | · | · | · |
| chest_lid_open | SFX | −28 | 0 | 1.5 / 15 |  | −29 | −36 | −44 | −60 | · | · |
| chest_lid_close | SFX | −27 | 0 | 1.5 / 18 |  | −28 | −35 | −43 | −55 | −63 | · |
| boards_break | SFX | −22 | 0 | 3 / 40 |  | −19 | −22 | −29 | −37 | −40 | −48 |
| well_winch | SFX | −28 | 3 | 3 / 30 |  | −22 | −26 | −33 | −41 | −45 | −59 |
| well_bucket | SFX | −25 | 0 | 2.5 / 25 |  | −22 | −28 | −35 | −44 | −48 | · |
| bronze_pan | SFX | −23 | 0 | 5 / 50 |  | −20 | −20 | −26 | −33 | −36 | −43 |
| door_palm | SFX | −20 | 1.5 | 4 / 45 |  | −15 | −16 | −23 | −30 | −33 | −41 |
| key_in_jar | SFX | −29 | 0 | 2 / 12 |  | −28 | −35 | −45 | · | · | · |
| angel_open | Angel | −18 | 2 | 8 / 60 |  | −13 | −13 | −14 | −21 | −24 | −31 |
| angel_lid | Angel | −30 | 1 | 3 / 20 |  | −26 | −30 | −38 | −49 | −55 | · |
| menu_move | SFX | −29 | -11 | — | −40 |  |  |  |  |  |  |
| menu_select | SFX | −23 | -7 | — | −30 |  |  |  |  |  |  |
| tinnitus *(заглушка)* | Angel | −9 | -18 | — | −27 |  |  |  |  |  |  |
| saint_chant *(заглушка)* | Voices | −13 | -20 | 6 / 40 |  | −31 | −31 | −35 | −43 | −45 | −54 |
| step_earth *(заглушка)* | SFX | −13 | -16 | 1.5 / 18 |  | −30 | −37 | −45 | −57 | −65 | · |
| step_wood *(заглушка)* | SFX | −12 | -17 | 1.5 / 18 |  | −30 | −37 | −45 | −57 | −65 | · |
