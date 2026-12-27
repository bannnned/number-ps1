# Звуковые ассеты «НОМЕР» — лицензии и источники

Все файлы в `assets/sfx/` — свободные лицензии (CC0, кроме отмеченного).
Слои подключены в `autoload/audio_director.gd` (`LOOP_FILES`), слои без файла
падают в старый процедурный синтез (`_synth_*` в том же файле).

## Слои AudioDirector

| Файл | Слой | Что это | Источник | Автор | Лицензия |
|---|---|---|---|---|---|
| `vent_room_tone.wav` | vent | Ровный room tone: тонкий воздух + низкий руммбл. Исходник перекодирован (44.1→22.05 kHz mono, кроссфейд-петля 0.5 с) и в раунде 2 обработан: FFT-нож тонов 58/116/174 Гц (кондиционер), hi-pass тапер <55 Гц, AGC-выравнивание 7-с свелла трафика, лёгкий air-бамп ~900 Гц, RMS 0.10. Модуляция огибающей 0.08→0.03. | https://mildlyuseless.com/res/ambience-room-tone-loop (прямая ссылка: https://mildlyuseless.com/res/sfx/ambience/ambience-room-tone-loop.wav) | Mildly Useless | CC0 1.0 |
| `fridge_hum_loop.wav` | fridge | Бытовой гул техники (морозилка/вентилятор): моторный гул 108/216 Гц + мягкая воздушная струя. Ресемплинг 44.1→22.05 kHz mono, low-pass 2.4–3.6 кГц, RMS 0.08. Заменил визжащий мотор 237/297 Гц из старого файла (читался как «завод»). | https://mildlyuseless.com/res/ambience-fan-hum-loop (прямая ссылка: https://mildlyuseless.com/res/sfx/ambience/ambience-fan-hum-loop.wav) | Mildly Useless | CC0 1.0 |
| `street_night_cars_loop.ogg` | street | Ночная улица с редкими машинами: реальная запись дороги — низкий руммбл полотна (~59 Гц) + отдельные проезды машин (раунд 3; заменил `street_night_loop.ogg` из background-drones-vol-2 — его low-pass качели читались игроком как «шум волн»). Обработка: 44.1→22.05 kHz mono, нормализация к RMS 0.20 + soft-limit (crest ~5), мягкий high-shelf (LP 5.5 кГц 50%), кроссфейд-петля 1.5 с. Итог: 58 с, RMS 0.1965, пик 0.978. | https://opengameart.org/content/high-traffic-road-sounds (файл: https://opengameart.org/sites/default/files/gatve%20Varniu_2.ogg) | IgnasD | CC0 1.0 |
| `pc_machine_loop.ogg` | pc | Мягкий гул электроники/вентилятора. Обработан в раунде 2: FFT-нож тонов 81/135/189 Гц (машинный «завод»), AGC, mono 22.05 kHz, RMS 0.10. | https://opengameart.org/content/100-cc0-sfx-2 (файл sfx100v2_loop_machine_01.ogg: https://opengameart.org/sites/default/files/sfx_100_v2.zip) | rubberduck | CC0 1.0 |
| `music_chilllofir_loop.ogg` | music | Диегетическая музыка с тусовки: lo-fi hip hop инструментал, 97 с seamless-петля. Оригинал omfgdude «Chill lofi inspired», loop-редакция qubodup. | https://opengameart.org/content/chill-lofi-inspired-loop-edit (файл: https://opengameart.org/sites/default/files/chilllofir-loop.ogg) | omfgdude, loop-редакция qubodup | CC0 1.0 |
| `crowd_cafe_murmur.wav` | crowd | Гул толпы: много голосов, слов не разобрать. 15.5 с seamless-петля. Перекодирован: 44.1→22.05 kHz mono, кроссфейд-петля 0.5 с. | https://mildlyuseless.com/res/ambience-cafe-murmur-loop (прямая ссылка: https://mildlyuseless.com/res/sfx/ambience/ambience-cafe-murmur-loop.wav) | Mildly Useless | CC0 1.0 |
| `sub_drone_loop.ogg` | sub | Глухой низкий дрон тревоги (раунд 3; заменил синтез-пару 40/40.7 Гц, которую игрок слышал как «жужжание с амплитудой»). Хоррор-эмбиент, ровная огибающая (env_std ~10%), доминанта ~67 Гц. Обработка: mono 22.05 kHz, low-pass 300 Гц (глухой руммбл без событий), нормализация к RMS 0.16 + soft-limit, кроссфейд-петля 2 с. Итог: 29 с, RMS 0.1589, пик 0.715. | https://opengameart.org/content/abandoned-passages-horror-ambience-loop (файл: https://opengameart.org/sites/default/files/freezer.ogg) | congusbongus | CC0 1.0 |
| (нет файла) | sub (fallback) | Резервный синтез: шум через однополюсный LP ~120 Гц (руммбл) + тихий заякоренный тон 38 Гц (163 цикла на петлю, бесшовно), RMS 0.16. Без детюн-пары — биения читались как жужжание. | — | — | — |

## Бонусные файлы (в assets/sfx, пока не подключены к сценам)

| Файл | Что это | Источник | Автор | Лицензия |
|---|---|---|---|---|
| `bonus_footstep_concrete_01.ogg` | Шаг по твёрдой поверхности | https://opengameart.org/content/100-cc0-sfx-2 (sfx100v2_footstep_01.ogg) | rubberduck | CC0 1.0 |
| `bonus_footstep_concrete_02.ogg` | Шаг по твёрдой поверхности | https://opengameart.org/content/100-cc0-sfx-2 (sfx100v2_footstep_02.ogg) | rubberduck | CC0 1.0 |
| `bonus_footstep_wood_01.ogg` | Шаг по дереву | https://opengameart.org/content/100-cc0-sfx-2 (sfx100v2_footstep_wood_01.ogg) | rubberduck | CC0 1.0 |
| `bonus_footstep_wood_02.ogg` | Шаг по дереву | https://opengameart.org/content/100-cc0-sfx-2 (sfx100v2_footstep_wood_02.ogg) | rubberduck | CC0 1.0 |
| `bonus_footstep_wet_01.ogg` | Мокрый шаг | https://opengameart.org/content/100-cc0-sfx-2 (sfx100v2_footstep_wet_01.ogg) | rubberduck | CC0 1.0 |
| `bonus_tv_static.mp3` | ТВ-статика/радиошум, 30 с | https://opengameart.org/content/static (файл ScatterNoise1.mp3: https://opengameart.org/sites/default/files/ScatterNoise1.mp3) | xhunterko | CC0 1.0 |

## Синтез (без файлов)

`_synth_vent`, `_synth_fridge`, `_synth_street`, `_synth_pc`, `_synth_music`,
`_synth_crowd`, `_synth_sub`, `_synth_buzz` (вибрация телефона в
`audio_director.gd`) — процедурный синтез внутри проекта, внешних лицензий нет.
Используются как fallback и для телефона/саба.

## Примечания

- CC0 1.0: https://creativecommons.org/publicdomain/zero/1.0/ — использование
  без указания авторства; атрибуция выше — на всякий случай, по-хорошему.
- Кроссфейд-петли (vent, crowd, fridge, street) делались локальными скриптами
  при подготовке; обработка раунда 2 (ножы тонов, AGC-выравнивание огибающей,
  ресемплинг, нормализация RMS) — тем же способом, материал исходников не
  выкладывался.
- Шаги в `player.gd` пока остаются синтезом — файлы выше отложены на будущее.
