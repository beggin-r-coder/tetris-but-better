extends Node
## Owns the cosmetic theme catalogue and resolves accessibility overrides
## (colourblind palettes, high contrast) into final colours.

signal theme_changed(theme: ThemeDefinition)

const THEME_IDS: PackedStringArray = ["optical", "aurora", "obsidian", "cryo", "inferno", "matrix", "sakura", "cosmos", "chromium"]
## Okabe-Ito derived palette: distinguishable for the common colour vision
## deficiencies. Paired with per-slot glyphs drawn on blocks.
const COLORBLIND_PALETTE: PackedColorArray = [
	Color("56b4e9"), Color("e69f00"), Color("009e73"), Color("f0e442"),
	Color("0072b2"), Color("d55e00"), Color("cc79a7"), Color("f2f2f2"),
]

# Design tokens (spec defaults); themes may override accent colours.
const BACKGROUND := Color("050609")
const SURFACE := Color("11141d")
const ARENA := Color("0b0d13")
const GRID := Color("1b202b")
const SURFACE_ELEVATED := Color("181b25")
const PRIMARY := Color("77e8ff")
const SECONDARY := Color("a78bfa")
const HIGHLIGHT := Color("f1f4f8")
const TEXT_SECONDARY := Color("858c9c")
const WARNING := Color("ffb45c")
const DANGER := Color("ff5470")
const MAGENTA := Color("ff3da5")

var themes: Array[ThemeDefinition] = []
var current: ThemeDefinition


func _ready() -> void:
	for id in THEME_IDS:
		var t := load("res://resources/themes/%s.tres" % id) as ThemeDefinition
		if t != null:
			themes.append(t)
	current = get_theme_by_id(SettingsManager.get_value(&"theme"))
	if current == null or not is_unlocked(current):
		current = themes[0]
	SettingsManager.setting_changed.connect(_on_setting_changed)


func get_theme_by_id(id: String) -> ThemeDefinition:
	for t in themes:
		if String(t.id) == id:
			return t
	return null


func is_unlocked(t: ThemeDefinition) -> bool:
	if t.unlock_level <= 0:
		return true
	if (SaveManager.profile.get("unlocked_themes", []) as Array).has(String(t.id)):
		return true
	return SaveManager.player_level() >= t.unlock_level


func select(id: String) -> void:
	var t := get_theme_by_id(id)
	if t == null or not is_unlocked(t):
		return
	SettingsManager.set_value(&"theme", id)


func _on_setting_changed(key: StringName, value: Variant) -> void:
	match key:
		&"theme":
			var t := get_theme_by_id(str(value))
			if t != null:
				current = t
				theme_changed.emit(current)
		&"colorblind", &"high_contrast":
			theme_changed.emit(current)


func colorblind_active() -> bool:
	return str(SettingsManager.get_value(&"colorblind")) != "off"


func high_contrast() -> bool:
	return bool(SettingsManager.get_value(&"high_contrast"))


func piece_color(slot: int) -> Color:
	var c: Color
	if colorblind_active():
		c = COLORBLIND_PALETTE[((slot % 8) + 8) % 8]
	else:
		c = current.piece_color(slot)
	if high_contrast():
		c = c.lightened(0.15)
		c.s = minf(1.0, c.s * 1.15)
	return c


func accent() -> Color:
	return current.accent


func accent2() -> Color:
	return current.accent2
