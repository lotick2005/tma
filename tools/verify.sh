#!/usr/bin/env bash
# Проверка игры одной командой. Зовут: скилл /verify, любой другой агент, руками.
#
#   ./tools/verify.sh                — проверки под то, что изменено относительно main
#   ./tools/verify.sh --all          — все проверки (~4 мин на двух ядрах)
#   ./tools/verify.sh sound keys     — только названные
#   ./tools/verify.sh --list         — что есть и что выбралось бы сейчас
#
# По строке на проверку, полный лог — /tmp/tma-verify/<имя>.log.
# Код выхода: 0 — нового красного нет, 1 — есть, 2 — не нашёлся Godot.
# Переменные: GODOT=<путь> — свой бинарник, JOBS=<n> — сколько проверок сразу, LIMIT=<с> — предел на одну.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 2
LOGS=/tmp/tma-verify
CORES=$(nproc 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || echo 2)
JOBS="${JOBS:-$((CORES < 4 ? CORES : 4))}"
LIMIT="${LIMIT:-150}" # самая долгая проверка — прорыв, 60 с; дольше — значит, повисла
# smoke — первым: игра не запустилась — остальное не гоняем. Дальше долгие вперёд: так параллельный прогон короче.
ALL="memory smoke breakout place keys camp hand reach notes shaders voice lamps crowd audit market fire strike saints sound angel hero scale"

# ─── Что запускать ───────────────────────────────────────────────────────────

limit() { # на Mac нет timeout — тогда без ограничения
  if command -v timeout >/dev/null; then timeout "$@"; else shift; "$@"; fi
}
g() { limit "$LIMIT" "$GODOT" --headless --path . "$@"; }
gw() { # с окном: в облаке — виртуальный экран
  if [ "$(uname)" = Linux ] && [ -z "${DISPLAY:-}" ]; then
    limit "$LIMIT" xvfb-run -a "$GODOT" --audio-driver Dummy --path . "$@"
  else
    limit "$LIMIT" "$GODOT" --path . "$@"
  fi
}
t() { g --fixed-fps 60 -s "tools/tests/$1.gd"; }

run() {
  case "$1" in
    memory) memory ;;
    smoke)  g --quit-after 300 ;;
    shaders) gw --quit-after 120 ;; # в headless шейдеры не компилируются
    audit)  t scene_audit ;;
    place)  t place_check ;;
    reach)  t reach_check ;;
    market) g -s tools/tests/market_check.gd -- "$LOGS" ;;
    lamps)  t lamp_audit ;;
    fire)   t fire_check ;;
    keys)   t key_chain_check ;;
    breakout) t breakout_check ;;
    camp)   t camp_check ;;
    hand)   t respawn_hand ;;
    crowd)  g --fixed-fps 30 -s tools/tests/crowd_check.gd ;;
    strike) t first_saint_strike ;;
    sound)  t sound_check ;;
    notes)  gw --fixed-fps 30 -s tools/tests/notes_check.gd ;;
    voice)  t voice_check ;;
    saints) t saint_anim_check ;;
    hero)   t hero_anim_check ;;
    angel)  t angel_check ;;
    scale)  t model_scale_check ;;
    *) echo "нет такой проверки: $1"; return 2 ;;
  esac
}

# Строка, без которой проверка не зелёная: тест дошёл до конца и нарушений нет.
good() {
  case "$1" in
    audit)  echo 'расстановщика — 0$' ;;
    place)  echo 'ВТОРОЙ ПРОХОД.*нарушений 0$' ;;
    reach)  echo 'ДОСТИЖИМОСТЬ: нарушений 0$' ;;
    market) echo 'ПЛОТНОСТЬ РЫНКА: нарушений 0$' ;;
    lamps)  echo 'АУДИТ ОГНЕЙ: нарушений — 0,' ;;
    fire | voice) echo '^FAILED 0$' ;;
    keys)   echo 'ЦЕПОЧКА: ошибок 0$' ;;
    breakout) echo '^ПРОРЫВ: ошибок 0$' ;;
    camp)   echo '^ЛАГЕРЬ: ошибок 0$' ;;
    hand)   echo '^ИТОГ: OK' ;;
    crowd)  echo 'нарушений \{ *\}' ;;
    strike) echo 'УДАР ПО ГОЛОВЕ:.* OK$' ;;
    sound)  echo '^провалов: 0$' ;;
    notes)  echo '^NOTES: ошибок 0$' ;;
    saints) echo '^saint_anim_check: OK' ;;
    hero)   echo '^hero_anim_check: OK' ;;
    angel)  echo '^ИТОГ.*всё в порядке' ;;
    scale)  echo '^МАСШТАБ МОДЕЛЕЙ: неравномерных 0$' ;;
    smoke | shaders) echo '^Навмеш:' ;; # уровень собрался до конца
    *) echo '' ;;
  esac
}

# Падало ещё до этого скрипта (24.12.2026): 🟡, а не ❌. Починил — убери строку. Стало хуже — будет ❌.
known() {
  case "$1" in
    market) echo 'ПЛОТНОСТЬ РЫНКА: нарушений 1$' ;;       # ширма hide_screen (10, 145) стоит в проходе
    saints) echo '^saint_anim_check: нарушений [1-4]$' ;; # рывок ноги в хвате и на повороте погони, 20–23° при пороге 20
  esac
}

# CLAUDE.md грузится в каждую сессию, разделы .claude/rules — когда открыт подходящий файл. Кириллица — 2 байта на букву.
memory() {
  local bad=0 n
  n=$(wc -l <CLAUDE.md | tr -d ' ')
  if [ "$n" -gt 200 ]; then echo "НАРУШЕНИЕ: CLAUDE.md — $n строк, а надо до 200: подробности — в раздел .claude/rules/"; bad=1; fi
  n=$(wc -c <CLAUDE.md | tr -d ' ')
  if [ "$n" -gt 32000 ]; then echo "НАРУШЕНИЕ: CLAUDE.md — $((n / 1024)) КБ, а надо до 31: подробности — в раздел .claude/rules/"; bad=1; fi
  for f in .claude/rules/*.md; do
    n=$(wc -c <"$f" | tr -d ' ')
    if [ "$n" -gt 60000 ]; then echo "НАРУШЕНИЕ: $f — $((n / 1024)) КБ: раздели, длинный хвост Claude не увидит"; bad=1; fi
    grep -q "$(basename "$f")" CLAUDE.md || { echo "НАРУШЕНИЕ: $f нет в карте разделов CLAUDE.md"; bad=1; }
  done
  return $bad
}

# ─── Что выбрать по изменённым файлам ────────────────────────────────────────

changed() {
  local base='' r
  for r in origin/main main; do # в неполном клоне общего предка может не быть — тогда сравнить с самим main
    git rev-parse -q --verify "$r" >/dev/null || continue
    base=$(git merge-base HEAD "$r" 2>/dev/null || echo "$r"); break
  done
  [ -n "$base" ] || base=$(git rev-parse HEAD)
  { git diff --name-only "$base"; git ls-files --others --exclude-standard; } | sort -u
}

pick() { # файлы на входе → имена проверок
  local f
  while IFS= read -r f; do
    case "$f" in
      CLAUDE.md | .claude/*) echo memory; continue ;;
      *.md | *.txt | docs/* | .github/* | *.py | *.sh | *.import | tools/tests/qa_* | audio/CREDITS*) continue ;;
      tools/tests/scene_audit.gd) echo audit; continue ;;
      tools/tests/place_check.gd | tools/tests/visible_check.gd) echo place; continue ;;
      tools/tests/lamp_audit.gd) echo lamps; continue ;;
      tools/tests/key_chain_check.gd) echo keys; continue ;;
      tools/tests/respawn_hand.gd) echo hand; continue ;;
      tools/tests/first_saint_strike.gd) echo strike; continue ;;
      tools/tests/saint_*.gd) echo saints; continue ;;
      tools/tests/hero_anim_check.gd) echo hero; continue ;;
      tools/tests/model_scale_check.gd) echo scale; continue ;;
      tools/tests/*_check.gd) f=${f##*/}; echo "${f%_check.gd}"; continue ;; # reach, market, fire, crowd, sound, notes, voice, angel
      tools/tests/*) continue ;;
    esac
    echo smoke
    case "$f" in # предметы, тела, планировка
      data/level_1* | data/props.gd | data/corpse_bake.gd | models/prop_* | scripts/prop_* | scripts/corpse* | \
        scripts/quarter_* | scripts/western_street.gd | scripts/level_builder.gd | scripts/place_* | \
        scripts/mesh_rest.gd | scripts/antonia_rock.gd) echo audit place reach market lamps keys ;;
    esac
    case "$f" in # ключи, двери, укрытия
      scripts/key_chain.gd | scripts/courtyard.gd | scripts/refuge.gd | scripts/siege.gd | scripts/voice_house.gd) echo reach keys voice ;;
    esac
    case "$f" in # смерть и пробуждение, предмет в руке, физика
      scripts/awaken.gd | scripts/game_state.gd | scripts/phys_prop* | scripts/hero_hands.gd) echo hand keys ;;
    esac
    case "$f" in # концовка уровня 1: завал, погоня, переход
      scripts/breakout* | scripts/demo_end.gd | scripts/travel_black.gd | scripts/western_street.gd | scripts/antonia_rock.gd | \
        scripts/player.gd | scripts/awaken.gd | scripts/game_state.gd | data/level_1* | data/scene_clips.gd | scripts/saint.gd) echo breakout ;;
    esac
    case "$f" in # уровень 2: холм, сотник, лагерь
      data/level_2* | scripts/level_2* | scenes/levels/level_2* | scripts/camp_* | scripts/crucified.gd | scripts/hero_prone.gd | \
        scripts/pose_rig.gd | scripts/pool_water.gd | data/props* | data/scene_clips.gd | data/cutscenes/crucifixion.gd | \
        scripts/cutscene_player.gd | scripts/travel_black.gd | scripts/awaken.gd | scripts/game_state.gd | scripts/prop_*) echo camp ;;
    esac
    case "$f" in
      scripts/saint* | scripts/noise_system.gd | data/stealth.gd | models/saint_*) echo saints fire strike voice ;;
      scripts/robe.gd | scripts/foot_ground.gd | scripts/clip_steps.gd | animations/*) echo saints hero ;;
      scripts/player.gd | scripts/hero_* | scripts/oil_lamp.gd | scripts/lamp_pickup.gd | models/hero*) echo hero hand ;;
      scripts/angel* | scripts/test_angel.gd | data/test_angel.gd | models/angel_* | shaders/angel_* | scenes/*angel.tscn) echo angel ;;
      scripts/crowd.gd | scripts/intro.gd | scripts/cutscene_* | scripts/actor_catalog.gd | \
        scripts/character_model.gd | scripts/anims.gd | data/cutscenes/*) echo crowd strike ;;
      data/notes/* | scripts/notes* | scripts/note_materials.gd | shaders/note_*) echo notes ;;
      data/sounds.gd | audio/* | default_bus_layout.tres | scripts/audio_manager.gd | scripts/sound_* | \
        scripts/ambience_layer.gd | scripts/threat_director.gd | scripts/hero_audio.gd) echo sound ;;
      scripts/glows.gd | scripts/vertex_light.gd | scripts/lighting_preset.gd | data/lighting/*) echo lamps fire ;;
    esac
    case "$f" in shaders/* | data/lighting/* | scripts/psx_material.gd | scenes/ui/psx_post.tscn | project.godot) echo shaders ;; esac
    case "$f" in models/*.glb | data/props.gd) echo scale ;; esac
    case "$f" in scripts/hero_audio.gd | scripts/angel.gd | scripts/menu_list.gd | scripts/settings_panel.gd) echo sound ;; esac
  done | tr ' ' '\n' | sort -u
}

order() { # имена на входе → в порядке ALL
  local want c
  want=" $(tr '\n' ' ') "
  for c in $ALL; do case "$want" in *" $c "*) echo "$c" ;; esac; done
}

# ─── Одна проверка: одна строка ──────────────────────────────────────────────

ERRORS='SCRIPT ERROR|SHADER ERROR|Parse Error|^ERROR: (Failed loading|Cannot open|res://)'
NOISE='^ *at:|^ERROR|^WARNING|^ *(ok|PASS) |^$' # последняя строка без этого — вердикт теста

one() {
  local name=$1 log="$LOGS/$1.log" t0 rc took last
  if [ -e "$LOGS/.stop" ]; then printf '⏭  %-8s        пропущена: игра не запускается\n' "$name"; return 0; fi
  t0=$(date +%s)
  run "$name" >"$log" 2>&1
  rc=$?
  took=$(($(date +%s) - t0))
  last=$(grep -vE "$NOISE" "$log" | tail -1 | cut -c1-110)
  if ! grep -qE "$ERRORS" "$log"; then
    if [ $rc -eq 0 ] && grep -qE "$(good "$name")" "$log" || { [ "$name" = memory ] && [ $rc -eq 0 ]; }; then
      printf '✅ %-8s %3d с\n' "$name" "$took"
      return 0
    fi
    if [ -n "$(known "$name")" ] && grep -qE "$(known "$name")" "$log"; then
      printf '🟡 %-8s %3d с  было и до правки: %s\n' "$name" "$took" "$last"
      return 0
    fi
  fi
  [ $rc -eq 124 ] && last="повисла: не закончилась за $LIMIT с"
  [ "$name" = smoke ] && touch "$LOGS/.stop"
  printf '❌ %-8s %3d с  %s\n' "$name" "$took" "${last:-тест не дошёл до конца}"
  { grep -E -A1 "$ERRORS" "$log"; grep -E 'НАРУШЕНИЕ|ОШИБКА|НЕ ДОШ|В ПРОХОДЕ|^FAIL |^ *BAD|^Вестник' "$log"; } |
    grep -v '^--' | awk '!seen[$0]++' | head -8 | cut -c1-220 | sed 's/^ */     /'
  echo "     лог: $log"
  touch "$LOGS/.failed"
  return 1
}

# ─── Запуск ──────────────────────────────────────────────────────────────────

mkdir -p "$LOGS"
if [ "${1:-}" = --one ]; then one "$2"; exit $?; fi

FILES=$(changed)
case "${1:-}" in
  --all) NAMES=$(echo "$ALL" | tr ' ' '\n') ;;
  '' | --list) NAMES=$(echo "$FILES" | pick | order) ;;
  *) NAMES=$(printf '%s\n' "$@" | order)
     for c in "$@"; do case " $ALL " in *" $c "*) ;; *) echo "нет такой проверки: $c. Есть: $ALL"; exit 2 ;; esac; done ;;
esac
if [ "${1:-}" = --list ]; then
  echo "Есть: $ALL"
  echo "Сейчас выбралось бы: $(echo $NAMES)"
  exit 0
fi
if [ -z "$FILES" ] && [ -z "$NAMES" ]; then echo "Относительно main ничего не изменено. Всё сразу: --all"; exit 0; fi
if [ -z "$NAMES" ]; then echo "Изменены только документы и утилиты — игру не гоняю. Всё сразу: --all"; exit 0; fi

rm -f "$LOGS/.failed" "$LOGS/.stop"
if [ "$NAMES" != memory ]; then
  if [ -z "${GODOT:-}" ]; then
    if [ "$(uname)" = Darwin ]; then GODOT=/Applications/Godot.app/Contents/MacOS/Godot
    else GODOT=$(./tools/get_godot.sh | tail -1); fi
  fi
  if ! "$GODOT" --version >/dev/null 2>&1; then echo "Нет Godot ($GODOT). Свой путь: GODOT=<путь> ./tools/verify.sh"; exit 2; fi
  export GODOT
  # Свежий клон ругается на ещё не импортированный шрифт — это не ошибка. Ошибка в скрипте — дальше не идём.
  # Импорт переписывает .import у моделей (и включает там мипмапы). Модели не менялись — вернуть как было.
  before=$(git diff --name-only -- '*.import')
  "$GODOT" --headless --path . --import >"$LOGS/import.log" 2>&1
  if grep -q 'SCRIPT ERROR' "$LOGS/import.log"; then
    echo "❌ скрипты не собираются, проверки не гоняю:"
    grep -A1 'SCRIPT ERROR' "$LOGS/import.log" | grep -v '^--' | awk '!seen[$0]++' | head -8 | cut -c1-220 | sed 's/^ */     /'
    echo "     лог: $LOGS/import.log"
    BROKEN=1
  fi
  after=$(git diff --name-only -- '*.import' | grep -vxF "${before:-<нет>}")
  if [ -n "$after" ]; then
    if echo "$FILES" | grep -qE '^(models|textures|animations|audio|fonts)/.*\.(glb|png|jpg|ogg|ttf)$'; then
      echo "⚠️  импорт поправил .import у $(echo "$after" | wc -l | tr -d ' ') файлов: свои закоммить, в чужих верни как было (git diff -- '*.import')"
    else
      echo "$after" | tr '\n' '\0' | xargs -0 git checkout -q --
    fi
  fi
fi

[ -n "${BROKEN:-}" ] && exit 1

echo "Изменено файлов: $(echo "$FILES" | grep -c .) → $(echo $NAMES)"
T0=$(date +%s)
echo "$NAMES" | xargs -P "$JOBS" -I{} "$0" --one {} || true
if [ -e "$LOGS/.failed" ]; then echo "ИТОГ: есть красное ($(($(date +%s) - T0)) с)"; exit 1; fi
echo "ИТОГ: нового красного нет ($(($(date +%s) - T0)) с)"
