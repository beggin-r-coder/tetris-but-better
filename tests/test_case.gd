class_name TestCase
extends RefCounted
## Minimal assertion base class for the headless test runner. Every method
## starting with `test_` is executed on a fresh instance.

var _failures: PackedStringArray = PackedStringArray()
var _assertions: int = 0


func get_failures() -> PackedStringArray:
	return _failures


func get_assertion_count() -> int:
	return _assertions


func fail(msg: String) -> void:
	_failures.append(msg)


func assert_true(cond: bool, msg: String = "expected true") -> void:
	_assertions += 1
	if not cond:
		fail(msg)


func assert_false(cond: bool, msg: String = "expected false") -> void:
	assert_true(not cond, msg)


func assert_eq(actual: Variant, expected: Variant, msg: String = "") -> void:
	_assertions += 1
	if typeof(actual) != typeof(expected) or actual != expected:
		fail("%s expected <%s> got <%s>" % [msg, str(expected), str(actual)])


func assert_ne(actual: Variant, unexpected: Variant, msg: String = "") -> void:
	_assertions += 1
	if actual == unexpected:
		fail("%s did not expect <%s>" % [msg, str(actual)])


## Build a session with sensible test defaults.
static func make_session(seed_value: int = 1234, configure: Callable = Callable()) -> GameSession:
	var cfg := GameModeConfig.new()
	if configure.is_valid():
		configure.call(cfg)
	var s := GameSession.new(cfg, seed_value)
	return s


## Run fixed steps.
static func run_steps(s: GameSession, steps: int) -> void:
	for i in steps:
		s.step()


## Advance until the session reaches `target` state or the step budget ends.
static func run_until_state(s: GameSession, target: int, max_steps: int = 5000) -> bool:
	for i in max_steps:
		if s.state == target:
			return true
		s.step()
	return s.state == target
