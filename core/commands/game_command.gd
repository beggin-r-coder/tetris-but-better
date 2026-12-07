class_name GameCommand
extends RefCounted
## Abstract gameplay commands. Every input scheme (keyboard, gestures, touch
## buttons, controller, replays, tests) produces only these.

enum {
	NONE = 0,
	MOVE_LEFT = 1,
	MOVE_RIGHT = 2,
	ROTATE_CW = 3,
	ROTATE_CCW = 4,
	SOFT_DROP_ON = 5,
	SOFT_DROP_OFF = 6,
	SOFT_DROP_STEP = 7,
	HARD_DROP = 8,
	HOLD = 9,
}

const NAMES := {
	NONE: "NONE", MOVE_LEFT: "MOVE_LEFT", MOVE_RIGHT: "MOVE_RIGHT",
	ROTATE_CW: "ROTATE_CW", ROTATE_CCW: "ROTATE_CCW",
	SOFT_DROP_ON: "SOFT_DROP_ON", SOFT_DROP_OFF: "SOFT_DROP_OFF",
	SOFT_DROP_STEP: "SOFT_DROP_STEP", HARD_DROP: "HARD_DROP", HOLD: "HOLD",
}


static func name_of(cmd: int) -> String:
	return NAMES.get(cmd, "UNKNOWN")
