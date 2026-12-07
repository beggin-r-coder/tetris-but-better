class_name ScoreManager
extends RefCounted
## Owns score, combo and the clear-score calculation for a session.

var rules: ScoreRules
var score_multiplier: float = 1.0
var score: int = 0
var combo: int = 0  # consecutive clearing placements; 0 = no active combo


class ClearResult:
	var gain: int = 0
	var base: int = 0
	var combo_bonus: int = 0
	var perfect_bonus: int = 0
	var multiplier: float = 1.0
	var label: String = ""


func _init(p_rules: ScoreRules, p_multiplier: float = 1.0) -> void:
	rules = p_rules
	score_multiplier = p_multiplier


func add_drop(cells: int, hard: bool) -> int:
	var per := rules.hard_drop_per_cell if hard else rules.soft_drop_per_cell
	var gain := cells * per
	score += gain
	return gain


## Score a line clear. `cascade_chain` > 0 marks a gravity-induced cascade,
## which uses the cascade multiplier instead of advancing the combo.
func score_clear(lines: int, level: int, cascade_chain: int, perfect: bool) -> ClearResult:
	var r := ClearResult.new()
	var lvl := level if rules.level_multiplier else 1
	r.base = rules.base_line_score(lines) * lvl
	if cascade_chain > 0:
		r.multiplier = rules.cascade_multiplier(cascade_chain)
	else:
		combo += 1
		if combo > 1:
			r.combo_bonus = rules.combo_bonus * (combo - 1) * lvl
	if perfect:
		r.perfect_bonus = rules.perfect_clear_bonus * lvl
	r.gain = int(round((float(r.base) * r.multiplier + r.combo_bonus + r.perfect_bonus) * score_multiplier))
	score += r.gain
	r.label = label_for(lines, cascade_chain, perfect)
	return r


func break_combo() -> void:
	combo = 0


func add_flat(points: int) -> int:
	var gain := int(round(points * score_multiplier))
	score += gain
	return gain


static func label_for(lines: int, cascade_chain: int, perfect: bool) -> String:
	if perfect:
		return "PERFECT VOID"
	var names := ["", "SINGLE", "DOUBLE", "TRIPLE", "QUAD"]
	var base: String = names[lines] if lines < names.size() else "%d LINES" % lines
	if cascade_chain > 0:
		return "CASCADE ×%d" % cascade_chain
	return base
