extends Node
## Директор звука: городской гул из слоёв + диегетическая музыка/толпа тусовки.
## Слои — реальные записи (assets/sfx, лицензии в scripts/credits_licenses.md),
## петли зациклены. Если файл слоя не загрузился — автоматический откат на
## старый синтез (_synth_*), чтобы звук не пропадал. Микс = сцена (scene_layers)
## + tension (тревога). На вебе старт отложен до первого ввода.

const RATE := 22050
const LOOP_SEC := 4.286  # 8 тактов кика при 112 BPM — бесшовная музыка (fallback)

## Реальные записи по слоям. «sub» без файла — остаётся синтез (глубокий дрон).
const LOOP_FILES := {
	"vent": "res://assets/sfx/vent_room_tone.wav",
	"fridge": "res://assets/sfx/fridge_hum_loop.wav",
	"street": "res://assets/sfx/street_night_loop.ogg",
	"pc": "res://assets/sfx/pc_machine_loop.ogg",
	"music": "res://assets/sfx/music_chilllofir_loop.ogg",
	"crowd": "res://assets/sfx/crowd_cafe_murmur.wav",
}

var layers := {"vent": 0.0, "fridge": 0.0, "street": 0.0, "pc": 0.0, "music": 0.0, "crowd": 0.0, "sub": 0.0}
## Базовые уровни сцены (set_layer) — живут поверх tension-микса.
var scene_layers := {"vent": 0.0, "fridge": 0.0, "street": 0.0, "pc": 0.0, "music": 0.0, "crowd": 0.0, "sub": 0.0}

var _players := {}
var _started := false
var _log_accum := 0.0
var _buzz_player: AudioStreamPlayer
var _duck_factor := 1.0
var _duck_until_ms := 0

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
	TestHarness.log_event("audio_started", {})

func _build_players() -> void:
	var streams := {
		"vent": _layer_stream("vent", _to_stream(_seamless(_synth_vent()))),
		"fridge": _layer_stream("fridge", _to_stream(_seamless(_synth_fridge()))),
		"street": _layer_stream("street", _to_stream(_seamless(_synth_street()))),
		"pc": _layer_stream("pc", _to_stream(_seamless(_synth_pc()))),
		"music": _layer_stream("music", _to_stream(_synth_music())),
		"crowd": _layer_stream("crowd", _to_stream(_seamless(_synth_crowd()))),
		"sub": _to_stream(_seamless(_synth_sub())),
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
			TestHarness.log_event("sfx_file", {
				"layer": layer_name, "path": path, "ok": true,
				"class": s.get_class(), "length": s.get_length(),
			})
			return s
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
	var t_eff := clampf((Game.tension - 10.0) / 60.0, 0.0, 1.0)
	if _duck_until_ms != 0 and Time.get_ticks_msec() > _duck_until_ms:
		_duck_until_ms = 0
		_duck_factor = 1.0
	# Целевые уровни: сцена задаёт базу, tension добавляет тревогу.
	# Калибровка (раунд 2): файлы слоёв выровнены по RMS (фон ~0.08–0.10,
	# музыка/толпа громче), поэтому таргеты честные и тихий город не теряется:
	# vent/street держатся у 0.18, суб-дрон — только при высокой тревоге.
	var targets := {
		"vent": maxf(0.18 + 0.05 * t_eff, scene_layers["vent"]),
		"street": maxf(0.18 - 0.06 * t_eff, scene_layers["street"]),
		"fridge": scene_layers["fridge"],
		"pc": scene_layers["pc"],
		"music": scene_layers["music"],
		"crowd": scene_layers["crowd"],
		# Суб-дрон только при tension > 40 (t_eff > 0.5), максимум 0.35:
		# ровный гул без пульсаций — тревога нарастает плавно.
		"sub": clampf((t_eff - 0.5) * 2.0, 0.0, 1.0) * 0.35,
	}
	for layer_name in targets:
		var target: float = targets[layer_name] * _duck_factor
		layers[layer_name] = lerpf(layers[layer_name], target, delta * 1.5)
		var gain: float = clampf(layers[layer_name], 0.0001, 1.0)
		_players[layer_name].volume_db = linear_to_db(gain)
	_log_accum += delta
	if _log_accum > 5.0:
		_log_accum = 0.0
		TestHarness.log_event("audio_mix", {"tension": Game.tension, "layers": layers})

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

## Суб-бас тревоги: ровный дрон из детюн-пары 40 + 40.7 Гц — лёгкое
## биение 0.7 Гц без LFO-модуляции громкости (пульсация раздражала).
func _synth_sub() -> PackedFloat32Array:
	var n := int(RATE * LOOP_SEC)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		out[i] = (sin(TAU * 40.0 * t) * 0.5 + sin(TAU * 40.7 * t) * 0.45) * 0.85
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
