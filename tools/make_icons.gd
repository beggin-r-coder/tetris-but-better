extends SceneTree
## Rasterizes the SVG app icon into the PNGs Android needs.
##   godot --headless --path . -s res://tools/make_icons.gd

const OUT := "res://assets/icons/android/"


func _initialize() -> void:
	var svg := FileAccess.get_file_as_string("res://assets/icons/icon.svg")
	# Legacy launcher icon: the full design.
	_render(svg, 192.0 / 256.0, OUT + "icon_192.png")
	# Adaptive background: full-bleed gradient only.
	var bg := '<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 256 256"><defs><linearGradient id="bg" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#0b0d14"/><stop offset="1" stop-color="#141830"/></linearGradient></defs><rect width="256" height="256" fill="url(#bg)"/></svg>'
	_render(bg, 432.0 / 256.0, OUT + "icon_background_432.png")
	# Adaptive foreground: blocks and arrow only (frame and plate removed) so
	# the launcher's mask never clips the artwork.
	var fg := svg
	var plate := fg.find('<rect width="256"')
	fg = fg.substr(0, plate) + fg.substr(fg.find("/>", plate) + 2)
	var frame := fg.find('<rect x="34"')
	fg = fg.substr(0, frame) + fg.substr(fg.find("/>", frame) + 2)
	_render(fg, 432.0 / 256.0, OUT + "icon_foreground_432.png")
	# Web favicon / PWA-friendly icon.
	_render(svg, 1.0, OUT + "icon_256.png")
	quit()


func _render(svg: String, scale: float, path: String) -> void:
	var img := Image.new()
	var err := img.load_svg_from_string(svg, scale)
	if err != OK:
		printerr("failed ", path)
		return
	img.save_png(ProjectSettings.globalize_path(path))
	print("wrote ", path, " ", img.get_size())
