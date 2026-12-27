extends Node
## Директор звука: городской гул из слоёв + диегетическая музыка/толпа тусовки.
## Слои — реальные записи (assets/sfx, лицензии в scripts/credits_licenses.md),
## петли зациклены. Если файл слоя не загрузился — автоматический откат на
## старый синтез (_synth_*), чтобы звук не пропадал. Микс = сцена (scene_layers)
## + tension (тревога). На вебе старт отложен до первого ввода.
##
## Раунд 3 (слышимость): у каждого слоя trim-калибровка (TRIM_DB) — микс-значение
## 0.35–0.6 даёт эффективный RMS ≥ 0.05 на слой (аудибельно, -26 dBFS и выше),
## без раздражения: слои разведены по спектру и громкости, а не заглушены все
## сразу. Смена локации гасит «осиротевшие» слои (музыка тусовки больше не тянется
## в универ/улицу). Суб-дрон — файловая запись (глухой руммбл), не синус-пара.

const RATE := 22050
const LOOP_SEC := 4.286  # 8 тактов кика при 112 BPM — бесшовная музыка (fallback)

## Реальные записи по слоям. street/sub — новые (раунд 3).
const LOOP_FILES := {
	"vent": "res://assets/sfx/vent_room_tone.wav",
	"fridge": "res://assets/sfx/fridge_hum_loop.wav",
	"street": "res://assets/sfx/street_night_cars_loop.ogg",
	"pc": "res://assets/sfx/pc_machine_loop.ogg",
	"music": "res://assets/sfx/music_chilllofir_loop.ogg",
	"crowd": "res://assets/sfx/crowd_cafe_murmur.wav",
	"sub": "res://assets/sfx/sub_drone_loop.ogg",
}

## Измеренный RMS исходников (mono) — база калибровки trim и прикидки
## слышимости в логе (audio_mix.eff_rms). Поддерживать при замене файлов.
const SOURCE_RMS := {
	"vent": 0.100, "fridge": 0.080, "street": 0.1965, "pc": 0.1006,
	"music": 0.1387, "crowd": 0.1532, "sub": 0.1589,
}
## RMS синтезных fallback'ов (для честной прикидки в логе, если файла нет).
const SYNTH_RMS := {
	"vent": 0.091, "fridge": 0.229, "street": 0.150, "pc": 0.178,
	"music": 0.150, "crowd": 0.200, "sub": 0.160,
}
## Trim-калибровка слоёв, дБ. Цель: при типовом микс-значении слоя его
## эффективный RMS ≥ 0.05 (см. отчёт раунда 3), пик ≤ 0.98 на максимуме микса.
##   vent   +6 дБ: 0.5×0.100×2.0  ≈ 0.100 (room tone присутствует всегда)
##   street +0 дБ: файл уже выровнен до RMS 0.1965 (0.45 → 0.088)
##   fridge +8 дБ: 0.35×0.080×2.5 ≈ 0.070 (файл был тише остальных)
##   pc     +6 дБ: 0.35×0.101×2.0 ≈ 0.070
##   music   0 дБ: 0.6×0.139 = 0.083 (исходник громкий, пик 1.0 — запаса нет)
##   crowd +1.5 дБ: 0.6×0.153×1.19 ≈ 0.109
##   sub     0 дБ: файл выровнен до RMS 0.1589 (0.45 → 0.071)
const TRIM_DB := {
	"vent": 6.0, "fridge": 8.0, "street": 0.0, "pc": 6.0,
	"music": 0.0, "crowd": 1.5, "sub": 0.0,
}

## Локации под открытым небом (street слышен напрямую, а не «из окна»).
const OUTDOOR_LOCATIONS := ["m1_street", "menu", "m0_greybox"]
## Локации, где рядом есть компьютер/техника (базовый слой pc).
const PC_LOCATIONS := ["l5_flat", "l6_friend"]

var layers := {"vent": 0.0, "fridge": 0.0, "street": 0.0, "pc": 0.0, "music": 0.0, "crowd": 0.0, "sub": 0.0}
## Базовые уровни сцены (set_layer) — живут поверх tension-микса.
var scene_layers := {"vent": 0.0, "fridge": 0.0, "street": 0.0, "pc": 0.0, "music": 0.0, "crowd": 0.0, "sub": 0.0}

var _players := {}
var _file_ok := {}
var _started := false
var _log_accum := 0.0
var _buzz_player: AudioStreamPlayer
var _duck_factor := 1.0
var _duck_until_ms := 0
## Сброс «осиротевших» слоёв при смене локации: каждый слой помнит локацию,
## которая его выставила; слои прошлой сцены (музыка тусовки и т.п.) не тянутся
## в следующую. Сцены ставят current_location первой строкой _ready, поэтому
## слои «своей» сцены не затрагиваются (без гонок по кадрам).
var _location := ""
var _owner_location := {}

func _ready() -> void:
	_build_players()
	_buzz_player = AudioStreamPlayer.new()
	_buzz_player.stream = _synth_buzz()
	_buzz_player.volume_db = -6.0
	add_child(_buzz_player)
	Phone.push_received.connect(func(_id): _buzz_player.play())
	if OS.has_feature("web"):
		set_process(false)
	else:
		_start()

## Явный старт (титульный экран разблокирует аудио в вебе).
func start_audio() -> void:
	_start()

func _input(event: InputEvent) -> void:
	if not _started and (event is InputEventKey or event is InputEventMouseButton) and not TestHarness.test_mode:
		_start()

func _start() -> void:
	if _started:
		return
	_started = true
	set_process(true)
	for layer_name in _players:
		_players[layer_name].play()
	TestHarness.log_event("audio_started", {"file_layers": _file_ok})

func _build_players() -> void:
	var streams := {
		"vent": _layer_stream("vent", _to_stream(_seamless(_synth_vent()))),
		"fridge": _layer_stream("fridge", _to_stream(_seamless(_synth_fridge()))),
		"street": _layer_stream("street", _to_stream(_seamless(_synth_street()))),
		"pc": _layer_stream("pc", _to_stream(_seamless(_synth_pc()))),
		"music": _layer_stream("music", _to_stream(_synth_music())),
		"crowd": _layer_stream("crowd", _to_stream(_seamless(_synth_crowd()))),
		"sub": _layer_stream("sub", _to_stream(_seamless(_synth_sub()))),
	}
	for layer_name in streams:
		var p := AudioStreamPlayer.new()
		p.stream = streams[layer_name]
		p.volume_db = -80.0
		add_child(p)
		_players[layer_name] = p

## Файл слоя, зацикленный; если файла нет/не грузится — синтез-fallback.
func _layer_stream(layer_name: String, fallback: AudioStream) -> AudioStream:
	var path: String = LOOP_FILES.get(layer_name, "")
	if path != "" and ResourceLoader.exists(path):
		var s: AudioStream = load(path)
		if s != null:
			_make_loop(s)
			_file_ok[layer_name] = true
			TestHarness.log_event("sfx_file", {
				"layer": layer_name, "path": path, "ok": true,
				"class": s.get_class(), "length": s.get_length(),
			})
			return s
	_file_ok[layer_name] = false
	TestHarness.log_event("sfx_file", {
		"layer": layer_name, "path": path, "ok": false, "class": "synth",
	})
	push_warning("AudioDirector: нет файла для слоя «%s» — включаю синтез" % layer_name)
	return fallback

## Включаем цикл у любого типа потока (ogg/mp3: loop, wav: loop_mode).
func _make_loop(s: AudioStream) -> void:
	if s is AudioStreamOggVorbis or s is AudioStreamMP3:
		s.loop = true
	elif s is AudioStreamWAV:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		# Число кадров из длины данных (16-bit PCM), clamp от длины в секундах.
		var frames := int(round(s.get_length() * s.mix_rate))
		if s.format == AudioStreamWAV.FORMAT_16_BITS:
			frames = mini(frames, s.data.size() >> (2 if s.stereo else 1))
		s.loop_end = maxi(frames, 1)

func set_layer(layer_name: String, value: float) -> void:
	if scene_layers.has(layer_name):
		scene_layers[layer_name] = clampf(value, 0.0, 1.0)
		_owner_location[layer_name] = String(Game.current_location)

func set_layer_bulk(values: Dictionary) -> void:
	for key in values:
		set_layer(String(key), float(values[key]))

func silence() -> void:
	## Полная цифровая тишина (финал сцены 13).
	for layer_name in _players:
		_players[layer_name].stop()
		_players[layer_name].volume_db = -80.0
	for layer_name in layers:
		layers[layer_name] = 0.0
		scene_layers[layer_name] = 0.0
	TestHarness.log_event("audio_silence", {})

## Возврат после тишины (эпилог: тёплый гул новой тусовки).
func revive() -> void:
	for layer_name in _players:
		if not _players[layer_name].playing:
			_players[layer_name].play()
	_started = true

## Краткое «молчание»: гул почти исчезает и возвращается (переходы, «это я»).
func duck(seconds: float, floor_level: float = 0.15) -> void:
	_duck_factor = floor_level
	_duck_until_ms = Time.get_ticks_msec() + int(seconds * 1000)
	TestHarness.log_event("audio_duck", {"seconds": seconds})

func _process(delta: float) -> void:
	_reset_orphan_layers()
	var t_eff := clampf((Game.tension - 10.0) / 60.0, 0.0, 1.0)
	if _duck_until_ms != 0 and Time.get_ticks_msec() > _duck_until_ms:
		_duck_until_ms = 0
		_duck_factor = 1.0
	var targets := _mix_targets(t_eff)
	for layer_name in targets:
		var target: float = targets[layer_name] * _duck_factor
		layers[layer_name] = lerpf(layers[layer_name], target, delta * 1.5)
		var gain: float = clampf(layers[layer_name], 0.0001, 1.0)
		# Trim-калибровка слоя поверх микс-громкости (см. TRIM_DB).
		_players[layer_name].volume_db = linear_to_db(gain) + TRIM_DB[layer_name]
	_log_accum += delta
	if _log_accum > 5.0:
		_log_accum = 0.0
		TestHarness.log_event("audio_mix", {
			"tension": Game.tension, "location": _location,
			"layers": layers, "eff_rms": _eff_rms(),
		})

## Целевые уровни: сцена задаёт базу, tension добавляет тревогу.
## Калибровка (раунд 3): таргеты под AUDIBLE-уровень (eff_rms ≥ 0.05 на слой),
## баланс между слоями — vent/room tone держит комнату, street живёт машинами,
## music/crowd открываются только на тусовке, sub — глухой руммбл при тревоге.
func _mix_targets(t_eff: float) -> Dictionary:
	var loc := String(Game.current_location)
	var outdoor: bool = loc in OUTDOOR_LOCATIONS
	# Контекст «тусовка» — по слоям, которые ставит только сцена 1.
	var party: bool = scene_layers["music"] >= 0.4 or scene_layers["crowd"] >= 0.4
	# vent: room tone/вентиляция слышна всегда, с тревогой чуть плотнее.
	var vent: float = maxf(0.5 + 0.1 * t_eff, scene_layers["vent"])
	# street: база 0.45 (задание раунда 3), на тусовке 0.55; в помещении глуше
	# (окно/стена), к пику тревоги улица отходит на второй план.
	var street_base: float = 0.55 if party else (0.45 if outdoor else 0.32)
	var street: float = maxf(street_base - 0.12 * t_eff, scene_layers["street"])
	# fridge/pc: базовые значения только там, где им есть место (в помещении,
	# pc — там, где есть техника); на улице слои живут только от сцены.
	var fridge: float = maxf(0.35, scene_layers["fridge"]) if not outdoor else scene_layers["fridge"]
	var pc: float = maxf(0.35, scene_layers["pc"]) if loc in PC_LOCATIONS else scene_layers["pc"]
	# music/crowd: на тусовке 0.6, в эпилоге — то, что выставила сцена.
	var music: float = maxf(0.6, scene_layers["music"]) if party else scene_layers["music"]
	var crowd: float = maxf(0.6, scene_layers["crowd"]) if party else scene_layers["crowd"]
	# sub: глухой дрон тревоги — от tension ≈34, к пику 0.45 (eff ≈ 0.071).
	var sub: float = clampf((t_eff - 0.4) / 0.6, 0.0, 1.0) * 0.45
	return {
		"vent": vent, "street": street, "fridge": fridge, "pc": pc,
		"music": music, "crowd": crowd, "sub": sub,
	}

## При смене локации гасим слои, владельцем которых не является текущая сцена
## (например, музыка тусовки не должна играть в универе и на улице).
func _reset_orphan_layers() -> void:
	var loc := String(Game.current_location)
	if loc == _location:
		return
	_location = loc
	var reset_count := 0
	for layer_name in scene_layers:
		if String(_owner_location.get(layer_name, "")) != loc and scene_layers[layer_name] != 0.0:
			scene_layers[layer_name] = 0.0
			reset_count += 1
	if reset_count > 0:
		TestHarness.log_event("scene_mix_reset", {"location": loc, "reset": reset_count})

## Прикидка эффективного RMS по слоям (для верификации слышимости в логе).
func _eff_rms() -> Dictionary:
	var eff := {}
	for layer_name in layers:
		var src: float = SOURCE_RMS[layer_name] if _file_ok.get(layer_name, false) else SYNTH_RMS[layer_name]
		eff[layer_name] = snappedf(layers[layer_name] * src * db_to_linear(TRIM_DB[layer_name]), 0.001)
	return eff

# --- Синтез (fallback, если файл слоя не загрузился) ---------------------

func _to_stream(samples: PackedFloat32Array) -> AudioStreamWAV:
	var n := samples.size()
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = n
	s.data = bytes
	return s

## Кроссфейд хвоста в начало — стык петли без щелчка.
func _seamless(src: PackedFloat32Array) -> PackedFloat32Array:
	var fade := int(RATE * 0.5)
	var n := src.size()
	var out := PackedFloat32Array()
	out.resize(n - fade)
	for i in range(n - fade):
		out[i] = src[i]
	for i in fade:
		var k := float(i) / float(fade)
		out[i] = out[i] * k + src[n - fade + i] * (1.0 - k)
	return out

func _noise(count: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(count)
	for i in count:
		out[i] = rng.randf_range(-1.0, 1.0)
	return out

## Вентиляция: приглушённый шум с бегущим средним.
func _synth_vent() -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	var raw := _noise(int(RATE * LOOP_SEC), rng)
	var out := PackedFloat32Array()
	out.resize(raw.size())
	var acc := 0.0
	for i in raw.size():
		acc = lerpf(acc, raw[i], 0.06)
		out[i] = acc * 0.9
	return out

## Холодильник: гул 60/120 Гц.
func _synth_fridge() -> PackedFloat32Array:
	var n := int(RATE * LOOP_SEC)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		out[i] = (sin(TAU * 60.0 * t) * 0.5 + sin(TAU * 120.0 * t) * 0.2) * 0.6
	return out

## Улица: коричневый шум (интегрированный), низкий и мягкий.
func _synth_street() -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 54321
	var raw := _noise(int(RATE * LOOP_SEC), rng)
	var out := PackedFloat32Array()
	out.resize(raw.size())
	var acc := 0.0
	for i in raw.size():
		acc += raw[i] * 0.02
		acc = clampf(acc, -0.7, 0.7)
		out[i] = acc
	return out

## Компьютер: тонкий зум 120 Гц + шипение.
func _synth_pc() -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 999
	var raw := _noise(int(RATE * LOOP_SEC), rng)
	var n := raw.size()
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		out[i] = sin(TAU * 120.0 * t) * 0.25 + raw[i] * 0.05
	return out

## Суб-бас тревоги (fallback): ГЛУХОЙ дрон — шум через низкий резонанс-руммбл +
## тихий заякоренный тон ~38 Гц. Без чистой пары 40/40.7 Гц: биения детюн-пары
## на низкой громкости читались как «жужжание с амплитудой». Тон 163/LOOP_SEC Гц
## — целое число циклов на петлю (бесшовный стык), RMS выровнен к 0.16.
func _synth_sub() -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 13579
	var raw := _noise(int(RATE * LOOP_SEC), rng)
	var n := raw.size()
	var out := PackedFloat32Array()
	out.resize(n)
	var acc := 0.0
	var lp_a := 0.0336  # однополюсный LP ~120 Гц: руммбл вместо «жужжания»
	for i in n:
		var t := float(i) / RATE
		acc = lerpf(acc, raw[i], lp_a)
		var rumble := acc * 2.2
		var anchor := sin(TAU * (163.0 / LOOP_SEC) * t) * 0.10
		out[i] = clampf(rumble + anchor, -1.0, 1.0)
	# Нормализация RMS к 0.16 — fallback звучит как файл, а не «громче/тише».
	var sum_sq := 0.0
	for i in n:
		sum_sq += out[i] * out[i]
	var k := 0.16 / maxf(sqrt(sum_sq / n), 0.0001)
	for i in n:
		out[i] = clampf(out[i] * k, -0.95, 0.95)
	return out

## Диегетическая музыка тусовки «из соседней комнаты»: кик 112 BPM + хэты.
func _synth_music() -> PackedFloat32Array:
	var n := int(RATE * LOOP_SEC)
	var out := PackedFloat32Array()
	out.resize(n)
	var bpm := 112.0
	var beat := 60.0 / bpm
	var beat_samples := int(beat * RATE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var hat_raw := _noise(n, rng)
	for i in n:
		var pos_in_beat := float(i % beat_samples) / RATE
		# кик: синус 55 Гц с быстрым экспоненциальным затуханием
		var kick_env := exp(-pos_in_beat * 18.0)
		var kick := sin(TAU * 55.0 * pos_in_beat) * kick_env * 0.9
		# хэт на оффбите: короткий шумовой всплеск
		var hat_pos := pos_in_beat - beat * 0.5
		var hat := 0.0
		if hat_pos > 0.0 and hat_pos < 0.06:
			hat = hat_raw[i] * exp(-hat_pos * 90.0) * 0.25
		# глухо, как через стену: просто тихо и низко
		out[i] = clampf(kick * 0.6 + hat, -1.0, 1.0)
	return out

## Гул толпы: ленивый шум через полосы + редкие «всплески смеха».
func _synth_crowd() -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7777
	var raw := _noise(int(RATE * LOOP_SEC), rng)
	var n := raw.size()
	var out := PackedFloat32Array()
	out.resize(n)
	var acc1 := 0.0
	var acc2 := 0.0
	var laughs: Array = [0.9, 2.2, 3.5]
	for i in n:
		var t := float(i) / RATE
		acc1 = lerpf(acc1, raw[i], 0.045)
		acc2 = lerpf(acc2, raw[i], 0.14)
		var v := (acc1 * 2.2 + acc2 * 1.4) * 0.35
		for lt: float in laughs:
			var dt: float = t - lt
			if dt > 0.0 and dt < 0.5:
				var env := sin(dt / 0.5 * PI)
				v += raw[(i + int(lt * 137.0)) % n] * env * 0.5
		out[i] = clampf(v, -0.8, 0.8)
	return out

## Вибрация телефона: короткий двойной пульс, без стингера.
func _synth_buzz() -> AudioStreamWAV:
	var n := int(RATE * 0.7)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var pulse := 0.0
		if t < 0.22 or (t > 0.32 and t < 0.54):
			pulse = 1.0
		var v := sin(TAU * 85.0 * t) * pulse * 0.5 + sin(TAU * 170.0 * t) * pulse * 0.2
		out[i] = v
	return _to_stream(out)
