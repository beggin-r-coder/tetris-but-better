class_name ScoreRules
extends Resource
## Every scoring constant lives here. Do not hardcode scores elsewhere.

@export var soft_drop_per_cell: int = 1
@export var hard_drop_per_cell: int = 2
## Index = number of lines cleared at once (0..4).
@export var line_scores: PackedInt32Array = PackedInt32Array([0, 100, 300, 600, 1000])
## Added per line beyond four in a single clear.
@export var extra_line_bonus: int = 500
@export var perfect_clear_bonus: int = 2500
## combo_bonus * combo * level for every consecutive clearing placement.
@export var combo_bonus: int = 50
## Cascade chain c is multiplied by base + step * (c - 1), capped at max.
@export var cascade_base_multiplier: float = 1.5
@export var cascade_step_multiplier: float = 0.5
@export var cascade_max_multiplier: float = 5.0
## Flat bonus for surviving a gravity shift, scaled by level.
@export var gravity_shift_bonus: int = 50
@export var level_multiplier: bool = true
@export var lines_per_level: int = 10
## Experience: 1 XP per this many points, plus per-event awards.
@export var score_per_xp: int = 100

const DEFAULT_PATH := "res://resources/rules/default_rules.tres"


static func load_default() -> ScoreRules:
	if ResourceLoader.exists(DEFAULT_PATH):
		return load(DEFAULT_PATH) as ScoreRules
	return ScoreRules.new()


func base_line_score(lines: int) -> int:
	if lines <= 0:
		return 0
	if lines < line_scores.size():
		return line_scores[lines]
	var top := line_scores[line_scores.size() - 1]
	return top + (lines - (line_scores.size() - 1)) * extra_line_bonus


func cascade_multiplier(chain: int) -> float:
	if chain <= 0:
		return 1.0
	return minf(cascade_base_multiplier + cascade_step_multiplier * float(chain - 1), cascade_max_multiplier)
