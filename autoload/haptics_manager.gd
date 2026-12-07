extends Node
## Android vibration patterns. Respects the user's haptic settings and the
## platform's capabilities; on desktop it is a no-op.

# Each pattern: Array of [delay_ms, duration_ms, amplitude 0..1]
const PATTERNS := {
	"move": [[0, 6, 0.15]],
	"rotate": [[0, 10, 0.25]],
	"land": [[0, 14, 0.3]],
	"hard_drop": [[0, 26, 0.6]],
	"line": [[0, 30, 0.55]],
	"combo": [[0, 30, 0.6], [70, 40, 0.8]],
	"gravity_shift": [[0, 20, 0.35], [120, 20, 0.5], [380, 60, 1.0]],
	"perfect": [[0, 40, 0.7], [90, 40, 0.8], [180, 90, 1.0]],
	"game_over": [[0, 120, 0.6]],
	"ui": [[0, 8, 0.2]],
}

var _supported := false
var _last_ms := 0


func _ready() -> void:
	_supported = OS.has_feature("android") or OS.has_feature("ios")


func pulse(pattern: String) -> void:
	if not _supported or not bool(SettingsManager.get_value(&"haptics_enabled")):
		return
	if pattern == "move":
		return  # movement haptics are disabled by default (too fatiguing)
	var intensity := float(SettingsManager.get_value(&"haptic_intensity"))
	if intensity <= 0.01:
		return
	var now := Time.get_ticks_msec()
	if now - _last_ms < 18 and pattern in ["rotate", "land"]:
		return
	_last_ms = now
	var steps: Array = PATTERNS.get(pattern, [])
	for step in steps:
		var delay: int = step[0]
		var dur: int = step[1]
		var amp: float = clampf(float(step[2]) * intensity, 0.05, 1.0)
		if delay <= 0:
			Input.vibrate_handheld(dur, amp)
		else:
			get_tree().create_timer(delay / 1000.0, true, false, true).timeout.connect(
				func() -> void: Input.vibrate_handheld(dur, amp))
