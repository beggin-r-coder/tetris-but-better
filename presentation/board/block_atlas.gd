class_name BlockAtlas
extends RefCounted
## Procedurally generated atlas used by the block shader: tile 0 is plain, tiles
## 1..8 carry an accessibility glyph mask (alpha) for each colour slot so that
## colour is never the only differentiator.

const TILE := 64
const TILES := 9
const BODY_FRACTION := 0.92  # visible block body relative to one cell
const PAD := 0.14            # must match the shader's `pad`

static var _texture: Texture2D
static var _material_cache: Dictionary = {}


static func texture() -> Texture2D:
	if _texture == null:
		_texture = _build()
	return _texture


static func src_rect(slot: int, glyphs: bool) -> Rect2:
	var tile := (slot % 8) + 1 if glyphs else 0
	return Rect2(tile * TILE, 0, TILE, TILE)


## Quad size for a given cell size (body plus halo margin).
static func quad_size(cell: float) -> float:
	return cell * BODY_FRACTION / (1.0 - 2.0 * PAD)


static func _build() -> Texture2D:
	var img := Image.create(TILE * TILES, TILE, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	for t in range(1, TILES):
		for y in TILE:
			for x in TILE:
				# Glyph space: -1..1 across the block body.
				var p := (Vector2(x + 0.5, y + 0.5) / TILE - Vector2(0.5, 0.5)) * 2.0 / (1.0 - 2.0 * PAD)
				var a := _glyph(t - 1, p)
				if a > 0.0:
					img.set_pixel(t * TILE + x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)


static func _glyph(kind: int, p: Vector2) -> float:
	var d := 1.0
	var s := 0.3
	match kind:
		0:  # dot
			d = p.length() - s * 0.7
		1:  # ring
			d = absf(p.length() - s) - 0.07
		2:  # plus
			d = minf(maxf(absf(p.x) - s, absf(p.y) - 0.07), maxf(absf(p.y) - s, absf(p.x) - 0.07))
		3:  # cross
			var r := p.rotated(PI / 4.0)
			d = minf(maxf(absf(r.x) - s, absf(r.y) - 0.07), maxf(absf(r.y) - s, absf(r.x) - 0.07))
		4:  # triangle outline
			var q := Vector2(absf(p.x), p.y + 0.08)
			var tri := maxf(q.x * 0.866 + q.y * 0.5, -q.y) - s * 0.55
			d = absf(tri) - 0.06
		5:  # square outline
			d = absf(maxf(absf(p.x), absf(p.y)) - s * 0.85) - 0.065
		6:  # diamond
			d = absf(p.x) + absf(p.y) - s
		7:  # double bar
			d = minf(maxf(absf(p.x) - s, absf(p.y - 0.13) - 0.055), maxf(absf(p.x) - s, absf(p.y + 0.13) - 0.055))
	return clampf(0.5 - d * 40.0, 0.0, 1.0)


## Builds a block material for a theme and quality preset.
static func make_material(theme: ThemeDefinition, quality: int, ghost: bool = false) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://assets/shaders/block.gdshader")
	apply_theme(mat, theme, quality)
	mat.set_shader_parameter("ghost", ghost)
	return mat


static func apply_theme(mat: ShaderMaterial, theme: ThemeDefinition, quality: int) -> void:
	var hc := ThemeManager.high_contrast() if Engine.get_main_loop() != null else false
	mat.set_shader_parameter("glass", theme.glass * (0.6 if hc else 1.0))
	mat.set_shader_parameter("gloss", theme.gloss)
	mat.set_shader_parameter("edge_glow", theme.edge_glow * (1.4 if hc else 1.0))
	mat.set_shader_parameter("inner_glow", theme.inner_glow)
	mat.set_shader_parameter("metallic", theme.metallic)
	mat.set_shader_parameter("frost", theme.frost)
	mat.set_shader_parameter("radius", theme.corner_radius)
	mat.set_shader_parameter("pad", PAD)
	mat.set_shader_parameter("tiles", float(TILES))
	mat.set_shader_parameter("quality", float(quality))
	mat.set_shader_parameter("halo_strength", 0.12 if quality == 0 else 0.35)
	mat.set_shader_parameter("glyph_strength", 1.0 if ThemeManager.colorblind_active() else 0.0)
