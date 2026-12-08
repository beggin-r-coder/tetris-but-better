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

@export_group("Glass material")
## Every theme is a parameter set for the one shared glass shader
## (assets/shaders/block.gdshader); see docs/VISUALS.md for what each does.
@export_range(0.3, 1.0) var glass_opacity: float = 0.78      ## body opacity at the centre
@export_range(0.02, 0.5) var bevel_width: float = 0.17       ## bevel band, in half-cell units
@export_range(0.0, 0.5) var corner_radius: float = 0.16      ## fraction of the cell
@export_range(0.0, 1.0) var glass_depth: float = 0.7         ## optical thickness / edge density
@export_range(0.0, 2.0) var fresnel_strength: float = 0.8    ## edge reflectivity
@export_range(0.0, 2.0) var specular_strength: float = 0.75  ## softbox + bevel highlights
@export_range(0.0, 1.0) var specular_softness: float = 0.55  ## 0 = sharp, 1 = diffuse
@export_range(0.0, 1.0) var iridescence_strength: float = 0.25
@export_range(0.0, 1.0) var emission_strength: float = 0.12  ## self-illumination (keep low)
@export_range(0.0, 1.0) var frost_amount: float = 0.0        ## frosted micro-texture
@export_range(0.0, 1.0) var metallic: float = 0.0            ## liquid-metal response
@export_range(0.0, 1.0) var shadow_strength: float = 0.42    ## contact shadow / occlusion
@export var environment_tint: Color = Color("8fd8ff")        ## reflected environment (cool)
@export var environment_tint2: Color = Color("b49cff")       ## second reflection colour

@export_group("Effects")
@export var shatter: Shatter = Shatter.GLASS
@export var ambient: Ambient = Ambient.MOTES
@export var particle_gravity: float = 900.0
@export_range(0.0, 2.0) var music_brightness: float = 1.0


func piece_color(slot: int) -> Color:
	if piece_colors.is_empty():
		return accent
	return piece_colors[((slot % piece_colors.size()) + piece_colors.size()) % piece_colors.size()]
