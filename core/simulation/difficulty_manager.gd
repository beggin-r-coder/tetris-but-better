class_name DifficultyManager
extends RefCounted
## Level progression and fall speed. Fall interval decays geometrically per
## level and is scaled by the mode's speed factor.

const BASE_INTERVAL_MS := 1000.0
const DECAY := 0.85
const MIN_INTERVAL_MS := 25

var start_level: int = 1
var max_level: int = 30
var lines_per_level: int = 10
var speed_factor: float = 1.0
var level: int = 1


func _init(p_start: int = 1, p_lines_per_level: int = 10, p_speed: float = 1.0, p_max: int = 30) -> void:
	start_level = p_start
	lines_per_level = maxi(1, p_lines_per_level)
	speed_factor = maxf(0.05, p_speed)
	max_level = p_max
	level = start_level


## Updates level from total lines; returns true if the level changed.
func update(total_lines: int) -> bool:
	var new_level := mini(start_level + total_lines / lines_per_level, max_level)
	if new_level != level:
		level = new_level
		return true
	return false


func fall_interval_ms() -> int:
	return interval_for_level(level)


func interval_for_level(lvl: int) -> int:
	var ms := BASE_INTERVAL_MS * pow(DECAY, float(lvl - 1)) / speed_factor
	return maxi(MIN_INTERVAL_MS, int(round(ms)))
