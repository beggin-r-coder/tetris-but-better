class_name ThemeDefinition
extends Resource
## Cosmetic theme. Themes never change gameplay; they only drive shaders,
## particles, colours and audio flavour.

enum Shatter { GLASS, PIXELS, CRYSTAL, ENERGY, METAL, LAVA, PETALS, STARS }
enum Ambient { NONE, MOTES, STARS, EMBERS, SNOW, PETALS, CODE }

@export var id: StringName = &"aurora"
@export var display_name: String = "AURORA"
@export var description: String = ""
@export var unlock_level: int = 0

@export_group("Colours")
@export var background_top: Color = Color("08090d")
@export var background_bottom: Color = Color("11131b")
@export var surface: Color = Color("11131b")
@export var accent: Color = Color("77e8ff")
@export var accent2: Color = Color("ff3da5")
@export var highlight: Color = Color("eafbff")
@export var grid: Color = Color(1, 1, 1, 0.045)
@export var piece_colors: PackedColorArray = PackedColorArray()

@export_group("Block material")
@export_range(0.0, 1.0) var glass: float = 0.75
@export_range(0.0, 1.0) var gloss: float = 0.6
@export_range(0.0, 2.0) var edge_glow: float = 1.0
@export_range(0.0, 1.0) var inner_glow: float = 0.5
@export_range(0.0, 1.0) var metallic: float = 0.0
@export_range(0.0, 1.0) var frost: float = 0.0
@export_range(0.0, 0.5) var corner_radius: float = 0.18

@export_group("Effects")
@export var shatter: Shatter = Shatter.GLASS
@export var ambient: Ambient = Ambient.MOTES
@export var particle_gravity: float = 900.0
@export_range(0.0, 2.0) var music_brightness: float = 1.0


func piece_color(slot: int) -> Color:
	if piece_colors.is_empty():
		return accent
	return piece_colors[((slot % piece_colors.size()) + piece_colors.size()) % piece_colors.size()]
