---
paths:
  - "export_presets.cfg"
  - "tools/build_itch.sh"
---

## 0. Технические правила: сборка для itch.io

- **Сборка для itch.io** — пресет «itch» (тот же веб, плюс тег `itch`) и `./tools/build_itch.sh` → `build/descensus_itch.zip`. В ней выключены отладочные клавиши 0–9 (`tma/debug/keys.itch=false`), а уровень 1 кончается крестом у ворот, без прорыва и уровня 2 (`tma/demo/end_at_gate.itch=true`; флаг читать только через `ProjectSettings.get_setting_with_override`). На itch: Kind of project — HTML, zip «played in the browser», размер окна 960×720, кнопка полноэкранного режима, SharedArrayBuffer не нужен.
