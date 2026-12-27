extends Node
## Директор звука: городской гул из 5 слоёв. Слои синтезируются в коде
## (без внешних ассетов), петли бесшовные. Микс управляется Game.tension.
## На вебе старт отложен до первого пользовательского ввода (unlock аудио).

const RATE := 22050
const LOOP_SEC := 4.0

var layers := {"vent": 0.0, "fridge": 0.0, "street": 0.0, "pc": 0.0, "sub": 0.0}

var _players := {}
var _started := false
var _log_accum := 0.0

func silence() -> void:
	## Полная цифровая тишина (финал сцены 13).
	for layer_name in _players:
		_players[layer_name].stop()
		_players[layer_name].volume_db = -80.0
	for layer_name in layers:
		layers[layer_name] = 0.0
	TestHarness.log_event("audio_silence", {})

var _duck_factor := 1.0
var _duck_until_ms := 0

## Краткое «молчание»: гул почти исчезает и возвращается (переходы, «это я»).
func duck(seconds: float, floor_level: float = 0.15) -> void:
	_duck_factor = floor_level
	_duck_until_ms = Time.get_ticks_msec() + int(seconds * 1000)
	TestHarness.log_event("audio_duck", {"seconds": seconds})

func _ready() -> void:
	_build_players()
	_build_buzz()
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

var _buzz_player: AudioStreamPlayer

func _build_buzz() -> void:
	_buzz_player = AudioStreamPlayer.new()
	_buzz_player.stream = _synth_buzz()
	_buzz_player.volume_db = -6.0
	add_child(_buzz_player)
	Phone.push_received.connect(func(_id): _buzz_player.play())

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
		"vent": _to_stream(_seamless(_synth_vent())),
		"fridge": _to_stream(_seamless(_synth_fridge())),
		"street": _to_stream(_seamless(_synth_street())),
		"pc": _to_stream(_seamless(_synth_pc())),
		"sub": _to_stream(_seamless(_synth_sub())),
	}
	for layer_name in streams:
		var p := AudioStreamPlayer.new()
		p.stream = streams[layer_name]
		p.volume_db = -80.0
		add_child(p)
		_players[layer_name] = p

func set_layer(layer_name: String, value: float) -> void:
	if layers.has(layer_name):
		layers[layer_name] = clampf(value, 0.0, 1.0)

func _process(delta: float) -> void:
	var t: float = Game.tension / 100.0
	if _duck_until_ms != 0 and Time.get_ticks_msec() > _duck_until_ms:
		_duck_until_ms = 0
		_duck_factor = 1.0
	# Целевые уровни: базовый «уют», который с ростом тревоги уходит в суб-бас.
	var targets := {
		"vent": 0.28 + 0.1 * t,
		"street": 0.4 - 0.15 * t,
		"fridge": 0.0,
		"pc": 0.0,
		"sub": t * t * 0.55,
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

# --- Синтез ------------------------------------------------------------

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

## Суб-бас тревоги: 40 Гц.
func _synth_sub() -> PackedFloat32Array:
	var n := int(RATE * LOOP_SEC)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		out[i] = sin(TAU * 40.0 * t) * 0.8
	return out
