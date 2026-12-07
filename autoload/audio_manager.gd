extends Node
## Audio buses, pooled sound effects with voice limiting and pitch variation,
## and the five-layer adaptive soundtrack.

const SFX_PATH := "res://assets/audio/%s.wav"
const SFX_NAMES: PackedStringArray = [
	"move", "rotate", "blocked", "hold", "land", "hard_drop", "line_1", "line_2",
	"line_3", "line_4", "combo", "gravity_shift", "shift_warn", "cascade", "perfect",
	"ui_tap", "ui_back", "ui_toggle", "ui_whoosh", "game_over", "high_score", "tick",
]
const UI_SOUNDS: PackedStringArray = ["ui_tap", "ui_back", "ui_toggle", "ui_whoosh"]
const MUSIC_LAYERS: PackedStringArray = [
	"music_l1_ambient", "music_l2_perc", "music_l3_bass", "music_l4_arp", "music_l5_intensity",
]
# Intensity at which each layer reaches full volume.
const LAYER_THRESHOLDS: PackedFloat32Array = [0.0, 0.18, 0.38, 0.6, 0.85]
const POOL_SIZE := 18
const MAX_VOICES_PER_SOUND := 3
const MIN_REPEAT_MS := {"move": 28, "rotate": 30, "land": 40, "tick": 100, "blocked": 80}

var _streams: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _pool_index := 0
var _last_played: Dictionary = {}
var _music_players: Array[AudioStreamPlayer] = []
var _layer_gain: PackedFloat32Array = PackedFloat32Array([0, 0, 0, 0, 0])
var _intensity := 0.0
var _target_intensity := 0.0
var _intensity_cap := 1.0
var _music_running := false
var _lowpass: AudioEffectLowPassFilter
var _lowpass_target := 20000.0
var _sweep_time := 0.0
var _rng := RandomNumberGenerator.new()
var _bus_music := -1
var _bus_sfx := -1
var _bus_ui := -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_setup_buses()
	for n in SFX_NAMES:
		var s := load(SFX_PATH % n) as AudioStream
		if s != null:
			_streams[n] = s
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_pool.append(p)
	for n in MUSIC_LAYERS:
		var stream := load(SFX_PATH % n) as AudioStreamWAV
		var p := AudioStreamPlayer.new()
		p.bus = "Music"
		p.volume_db = -80.0
		if stream != null:
			stream = stream.duplicate() as AudioStreamWAV
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			stream.loop_begin = 0
			stream.loop_end = int(stream.get_length() * stream.mix_rate)
			p.stream = stream
		add_child(p)
		_music_players.append(p)
	SettingsManager.setting_changed.connect(func(_k: StringName, _v: Variant) -> void: _apply_volumes())
	_apply_volumes()


func _setup_buses() -> void:
	for bus_name in ["Music", "SFX", "UI", "Ambient"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")
	_bus_music = AudioServer.get_bus_index("Music")
	_bus_sfx = AudioServer.get_bus_index("SFX")
	_bus_ui = AudioServer.get_bus_index("UI")
	_lowpass = AudioEffectLowPassFilter.new()
	_lowpass.cutoff_hz = 20000.0
	_lowpass.resonance = 0.6
	AudioServer.add_bus_effect(_bus_music, _lowpass)


func _apply_volumes() -> void:
	var music_on: bool = SettingsManager.get_value(&"music_enabled")
	AudioServer.set_bus_volume_db(_bus_music, _lin_to_db(float(SettingsManager.get_value(&"music_volume")) if music_on else 0.0))
	AudioServer.set_bus_mute(_bus_music, not music_on)
	AudioServer.set_bus_volume_db(_bus_sfx, _lin_to_db(float(SettingsManager.get_value(&"sfx_volume"))))
	AudioServer.set_bus_volume_db(_bus_ui, _lin_to_db(float(SettingsManager.get_value(&"ui_volume"))))


static func _lin_to_db(v: float) -> float:
	return -80.0 if v <= 0.001 else linear_to_db(v)


## Plays a pooled sound with optional pitch variation (semitone range).
func play(sfx_name: String, volume_db: float = 0.0, pitch: float = 1.0, variation: float = 0.04) -> void:
	var stream: AudioStream = _streams.get(sfx_name)
	if stream == null:
		return
	var now := Time.get_ticks_msec()
	var min_gap: int = MIN_REPEAT_MS.get(sfx_name, 0)
	if min_gap > 0 and now - int(_last_played.get(sfx_name, -100000)) < min_gap:
		return
	# Voice limit per sound.
	var active := 0
	var oldest: AudioStreamPlayer = null
	for p in _pool:
		if p.playing and p.stream == stream:
			active += 1
			if oldest == null or p.get_playback_position() > oldest.get_playback_position():
				oldest = p
	var player: AudioStreamPlayer
	if active >= MAX_VOICES_PER_SOUND and oldest != null:
		player = oldest
	else:
		player = _next_free_player()
	_last_played[sfx_name] = now
	player.bus = "UI" if UI_SOUNDS.has(sfx_name) else "SFX"
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch * (1.0 + _rng.randf_range(-variation, variation))
	player.play()


func _next_free_player() -> AudioStreamPlayer:
	for i in POOL_SIZE:
		var p := _pool[(_pool_index + i) % POOL_SIZE]
		if not p.playing:
			_pool_index = (_pool_index + i + 1) % POOL_SIZE
			return p
	var p := _pool[_pool_index]
	_pool_index = (_pool_index + 1) % POOL_SIZE
	return p


func ui_tap() -> void:
	play("ui_tap", -2.0)


func ui_back() -> void:
	play("ui_back", -2.0)


# --- Adaptive music ---------------------------------------------------------

func start_music() -> void:
	if _music_running:
		return
	_music_running = true
	for p in _music_players:
		if p.stream != null:
			p.play()


func stop_music() -> void:
	_music_running = false
	for p in _music_players:
		p.stop()


## 0..1 musical intensity. Layers crossfade smoothly towards the target.
func set_intensity(value: float) -> void:
	_target_intensity = clampf(value, 0.0, 1.0)


func set_intensity_cap(cap: float) -> void:
	_intensity_cap = clampf(cap, 0.0, 1.0)


## Muffles music (pause menus, game over).
func set_muffled(muffled: bool) -> void:
	_lowpass_target = 900.0 if muffled else 20000.0


## Filter sweep used during gravity shifts.
func gravity_sweep(duration: float) -> void:
	_sweep_time = maxf(duration, 0.2)


func _process(delta: float) -> void:
	if not _music_running:
		return
	var target := minf(_target_intensity, _intensity_cap)
	_intensity = move_toward(_intensity, target, delta * 0.6)
	for i in _music_players.size():
		var th := LAYER_THRESHOLDS[i]
		var want := 1.0 if i == 0 else clampf((_intensity - th + 0.12) / 0.12, 0.0, 1.0)
		_layer_gain[i] = move_toward(_layer_gain[i], want, delta * 1.5)
		_music_players[i].volume_db = -80.0 if _layer_gain[i] <= 0.001 else linear_to_db(_layer_gain[i])
	var cutoff := _lowpass_target
	if _sweep_time > 0.0:
		_sweep_time -= delta
		cutoff = minf(cutoff, 500.0)
	_lowpass.cutoff_hz = lerpf(_lowpass.cutoff_hz, cutoff, clampf(delta * (14.0 if cutoff < _lowpass.cutoff_hz else 3.0), 0.0, 1.0))
