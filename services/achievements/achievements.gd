class_name Achievements
extends RefCounted
## Achievement catalogue. Evaluation is a pure function of session stats and
## lifetime totals so it is deterministic and unit-testable.

const LIST := [
	{"id": "first_shift", "name": "First Shift", "desc": "Survive your first gravity shift.", "icon": "gravity"},
	{"id": "chain_reaction", "name": "Chain Reaction", "desc": "Clear a line with a gravity cascade.", "icon": "sparkle"},
	{"id": "cascade_architect", "name": "Cascade Architect", "desc": "Reach a cascade chain of ×2 or more.", "icon": "shift"},
	{"id": "perfect_void", "name": "Perfect Void", "desc": "Empty the entire arena.", "icon": "star"},
	{"id": "quad", "name": "Quadrant", "desc": "Clear four lines at once.", "icon": "grid"},
	{"id": "combo_5", "name": "In The Flow", "desc": "Reach a ×5 combo.", "icon": "bolt"},
	{"id": "gravity_master", "name": "Gravity Master", "desc": "Survive 20 gravity shifts in one game.", "icon": "gravity"},
	{"id": "beyond_horizon", "name": "Beyond the Horizon", "desc": "Reach level 10.", "icon": "trophy"},
	{"id": "master_of_chaos", "name": "Master of Chaos", "desc": "Score 25,000 in Chaos.", "icon": "chaos"},
	{"id": "sprinter", "name": "Sprinter", "desc": "Score 15,000 in Time Attack.", "icon": "time"},
	{"id": "daily_regular", "name": "Daily Regular", "desc": "Complete 5 daily challenges.", "icon": "daily"},
	{"id": "centurion", "name": "Centurion", "desc": "Clear 1,000 lines in total.", "icon": "infinity"},
]


static func find(id: String) -> Dictionary:
	for a in LIST:
		if a["id"] == id:
			return a
	return {}


## Returns achievement ids earned by this session (not filtered by unlocked).
static func evaluate(stats: Dictionary, lifetime: Dictionary, daily_count: int) -> PackedStringArray:
	var out := PackedStringArray()
	var mode: String = stats.get("mode", "")
	if int(stats.get("shifts", 0)) >= 1:
		out.append("first_shift")
	if int(stats.get("cascade_lines", 0)) >= 1:
		out.append("chain_reaction")
	if int(stats.get("max_cascade", 0)) >= 2:
		out.append("cascade_architect")
	if int(stats.get("perfect_clears", 0)) >= 1:
		out.append("perfect_void")
	if int(stats.get("quads", 0)) >= 1:
		out.append("quad")
	if int(stats.get("max_combo", 0)) >= 5:
		out.append("combo_5")
	if int(stats.get("shifts", 0)) >= 20:
		out.append("gravity_master")
	if int(stats.get("level", 1)) >= 10:
		out.append("beyond_horizon")
	if mode == "chaos" and int(stats.get("score", 0)) >= 25000:
		out.append("master_of_chaos")
	if mode == "time_attack" and int(stats.get("score", 0)) >= 15000:
		out.append("sprinter")
	if daily_count >= 5:
		out.append("daily_regular")
	if int(lifetime.get("lines", 0)) >= 1000:
		out.append("centurion")
	return out


## Experience for a finished session.
static func xp_for(stats: Dictionary, rules: ScoreRules) -> int:
	var xp := int(stats.get("score", 0)) / maxi(1, rules.score_per_xp)
	xp += int(stats.get("lines", 0)) * 2
	xp += int(stats.get("shifts", 0)) * 3
	xp += int(stats.get("perfect_clears", 0)) * 50
	xp += int(stats.get("max_cascade", 0)) * 10
	return maxi(1, xp)
