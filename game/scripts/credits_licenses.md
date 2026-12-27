# Звуковые ассеты «НОМЕР» — лицензии и источники

Все файлы в `assets/sfx/` — свободные лицензии (CC0, кроме отмеченного).
Слои подключены в `autoload/audio_director.gd` (`LOOP_FILES`), слои без файла
падают в старый процедурный синтез (`_synth_*` в том же файле).

## Слои AudioDirector

| Файл | Слой | Что это | Источник | Автор | Лицензия |
|---|---|---|---|---|---|
| `vent_room_tone.wav` | vent | Room tone: низкий гул, слабый гул кондиционера, отдалённая улица. 13.5 с seamless-петля. Перекодирован: 44.1→22.05 kHz mono, кроссфейд-петля 0.5 с. | https://mildlyuseless.com/res/ambience-room-tone-loop (прямая ссылка: https://mildlyuseless.com/res/sfx/ambience/ambience-room-tone-loop.wav) | Mildly Useless | CC0 1.0 |
| `fridge_hum_loop.wav` | fridge | Гул холодильника. 8.7 с, из MP3 декодирован, mono, кроссфейд-петля 0.5 с. | https://opengameart.org/content/fridge-loop-1 (файл: https://opengameart.org/sites/default/files/amb_fridge_loop_1_0.mp3) | Kresiek The Furry | CC0 1.0 |
| `street_highway_loop.ogg` | street | Петля шоссе/улицы с редкими проездами машин. 16.7 с. | https://opengameart.org/content/100-cc0-sfx-2 (файл sfx100v2_loop_highway.ogg: https://opengameart.org/sites/default/files/sfx_100_v2.zip) | rubberduck | CC0 1.0 |
| `pc_machine_loop.ogg` | pc | Ровный машинный гул (вентилятор/электроника). 7.6 с. | https://opengameart.org/content/100-cc0-sfx-2 (файл sfx100v2_loop_machine_01.ogg: https://opengameart.org/sites/default/files/sfx_100_v2.zip) | rubberduck | CC0 1.0 |
| `music_chilllofir_loop.ogg` | music | Диегетическая музыка с тусовки: lo-fi hip hop инструментал, 97 с seamless-петля. Оригинал omfgdude «Chill lofi inspired», loop-редакция qubodup. | https://opengameart.org/content/chill-lofi-inspired-loop-edit (файл: https://opengameart.org/sites/default/files/chilllofir-loop.ogg) | omfgdude, loop-редакция qubodup | CC0 1.0 |
| `crowd_cafe_murmur.wav` | crowd | Гул толпы: много голосов, слов не разобрать. 15.5 с seamless-петля. Перекодирован: 44.1→22.05 kHz mono, кроссфейд-петля 0.5 с. | https://mildlyuseless.com/res/ambience-cafe-murmur-loop (прямая ссылка: https://mildlyuseless.com/res/sfx/ambience/ambience-cafe-murmur-loop.wav) | Mildly Useless | CC0 1.0 |
| (нет файла) | sub | Глубокий дрон тревоги 40/40.7 Гц с LFO — остался процедурный синтез (`_synth_sub`). | — | — | — |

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
- Кроссфейд-петли (vent, crowd, fridge) делались локальным скриптом при
  подготовке (уменьшение длительности хвоста на 0.5 с и вживление его в
  начало), сам материал не изменялся.
- Шаги в `player.gd` пока остаются синтезом — файлы выше отложены на будущее.
