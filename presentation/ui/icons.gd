class_name Icons
extends RefCounted
## Vector icon set rendered from inline SVG at runtime, so icons stay crisp at
## any screen density. All icons are white; tint them with modulate or the
## Button icon colour overrides.

const SVG_HEAD := "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='#ffffff' stroke-width='2' stroke-linecap='round' stroke-linejoin='round'>"

const PATHS := {
	"play": "<path d='M8 5.5v13l10.5-6.5z' fill='#ffffff'/>",
	"pause": "<rect x='6.5' y='5' width='3.6' height='14' rx='1' fill='#ffffff' stroke='none'/><rect x='13.9' y='5' width='3.6' height='14' rx='1' fill='#ffffff' stroke='none'/>",
	"gear": "<circle cx='12' cy='12' r='3'/><path d='M19.4 15a1.7 1.7 0 0 0 .3 1.8l.1.1a2 2 0 1 1-2.8 2.8l-.1-.1a1.7 1.7 0 0 0-1.8-.3 1.7 1.7 0 0 0-1 1.5V21a2 2 0 1 1-4 0v-.1a1.7 1.7 0 0 0-1.1-1.5 1.7 1.7 0 0 0-1.8.3l-.1.1a2 2 0 1 1-2.8-2.8l.1-.1a1.7 1.7 0 0 0 .3-1.8 1.7 1.7 0 0 0-1.5-1H3a2 2 0 1 1 0-4h.1a1.7 1.7 0 0 0 1.5-1.1 1.7 1.7 0 0 0-.3-1.8l-.1-.1a2 2 0 1 1 2.8-2.8l.1.1a1.7 1.7 0 0 0 1.8.3H9a1.7 1.7 0 0 0 1-1.5V3a2 2 0 1 1 4 0v.1a1.7 1.7 0 0 0 1 1.5 1.7 1.7 0 0 0 1.8-.3l.1-.1a2 2 0 1 1 2.8 2.8l-.1.1a1.7 1.7 0 0 0-.3 1.8V9a1.7 1.7 0 0 0 1.5 1H21a2 2 0 1 1 0 4h-.1a1.7 1.7 0 0 0-1.5 1z'/>",
	"grid": "<rect x='4' y='4' width='6.5' height='6.5' rx='1.2'/><rect x='13.5' y='4' width='6.5' height='6.5' rx='1.2'/><rect x='4' y='13.5' width='6.5' height='6.5' rx='1.2'/><rect x='13.5' y='13.5' width='6.5' height='6.5' rx='1.2'/>",
	"chart": "<path d='M5 20V11M12 20V5M19 20v-7'/>",
	"user": "<circle cx='12' cy='8' r='3.6'/><path d='M4.5 20.5c1.2-3.8 4.2-5.6 7.5-5.6s6.3 1.8 7.5 5.6'/>",
	"back": "<path d='M15 5l-7 7 7 7'/>",
	"left": "<path d='M15 5l-7 7 7 7'/>",
	"right": "<path d='M9 5l7 7-7 7'/>",
	"down": "<path d='M5 9l7 7 7-7'/>",
	"up": "<path d='M5 15l7-7 7 7'/>",
	"hard_drop": "<path d='M12 3v11M7 9.5l5 5 5-5M5.5 20.5h13'/>",
	"rotate_cw": "<path d='M20 11a8 8 0 1 1-2.6-5.9'/><path d='M20 4v5h-5'/>",
	"rotate_ccw": "<path d='M4 11a8 8 0 1 0 2.6-5.9'/><path d='M4 4v5h5'/>",
	"hold": "<path d='M7 4L3.5 7.5 7 11M3.5 7.5H16a4 4 0 0 1 4 4M17 20l3.5-3.5L17 13M20.5 16.5H8a4 4 0 0 1-4-4'/>",
	"lock": "<rect x='5' y='10.5' width='14' height='10' rx='2.2'/><path d='M8 10.5V7.5a4 4 0 0 1 8 0v3'/><circle cx='12' cy='15.5' r='1.2' fill='#ffffff' stroke='none'/>",
	"star": "<path d='M12 2.8l2.8 5.8 6.3.9-4.6 4.4 1.1 6.3L12 17.2l-5.6 3 1.1-6.3-4.6-4.4 6.3-.9z' fill='#ffffff' stroke='none'/>",
	"music": "<path d='M9 18V5.5l11-2V16'/><circle cx='6.5' cy='18' r='2.5'/><circle cx='17.5' cy='16' r='2.5'/>",
	"speaker": "<path d='M11 5L6 9H3v6h3l5 4z'/><path d='M15.5 8.5a5 5 0 0 1 0 7M18.5 5.5a9 9 0 0 1 0 13'/>",
	"vibration": "<rect x='8' y='4' width='8' height='16' rx='1.8'/><path d='M4 8v8M1.5 10v4M20 8v8M22.5 10v4'/>",
	"monitor": "<rect x='3' y='4' width='18' height='12' rx='2'/><path d='M8 20.5h8M12 16v4.5'/>",
	"gamepad": "<path d='M7 8h10a4.5 4.5 0 0 1 4.4 5.4l-.6 3a2.4 2.4 0 0 1-4.1 1.1L14.5 15h-5l-2.2 2.5a2.4 2.4 0 0 1-4.1-1.1l-.6-3A4.5 4.5 0 0 1 7 8z'/><path d='M8 10.5v3M6.5 12h3'/><circle cx='15.5' cy='11' r='.6' fill='#ffffff'/><circle cx='17' cy='13' r='.6' fill='#ffffff'/>",
	"palette": "<path d='M12 3a9 9 0 1 0 0 18c1.2 0 1.8-.9 1.8-1.8 0-.5-.2-.9-.5-1.2-.3-.3-.5-.7-.5-1.2 0-1 .8-1.8 1.8-1.8h2.1A5.3 5.3 0 0 0 21 9.8C21 6 17 3 12 3z'/><circle cx='7.5' cy='11' r='1.2' fill='#ffffff'/><circle cx='10' cy='7' r='1.2' fill='#ffffff'/><circle cx='14.5' cy='7' r='1.2' fill='#ffffff'/>",
	"eye": "<path d='M1.5 12S5.5 5 12 5s10.5 7 10.5 7-4 7-10.5 7S1.5 12 1.5 12z'/><circle cx='12' cy='12' r='3'/>",
	"contrast": "<circle cx='12' cy='12' r='9'/><path d='M12 3a9 9 0 0 1 0 18z' fill='#ffffff'/>",
	"trophy": "<path d='M8 21h8M12 17v4M7 4h10v5a5 5 0 0 1-10 0z'/><path d='M7 6H4v1.5A3.5 3.5 0 0 0 7.5 11M17 6h3v1.5a3.5 3.5 0 0 1-3.5 3.5'/>",
	"share": "<circle cx='18' cy='5' r='2.6'/><circle cx='6' cy='12' r='2.6'/><circle cx='18' cy='19' r='2.6'/><path d='M8.3 13.4l7.4 4.2M15.7 6.4L8.3 10.6'/>",
	"home": "<path d='M3.5 11L12 4l8.5 7M6 9.5V20h12V9.5'/>",
	"restart": "<path d='M3.5 12a8.5 8.5 0 1 0 2.5-6'/><path d='M3 4v5h5'/>",
	"close": "<path d='M6 6l12 12M18 6L6 18'/>",
	"check": "<path d='M5 12.5l4.5 4.5L19 7.5'/>",
	"gravity": "<path d='M7 3v6M4.5 6.5L7 9l2.5-2.5M17 21v-6M14.5 17.5L17 15l2.5 2.5M3 17h6M6.5 14.5L9 17l-2.5 2.5M21 7h-6M17.5 4.5L15 7l2.5 2.5'/>",
	"infinity": "<path d='M12 12c-2-2.7-3.8-4-5.5-4a4 4 0 0 0 0 8c1.7 0 3.5-1.3 5.5-4zm0 0c2 2.7 3.8 4 5.5 4a4 4 0 0 0 0-8c-1.7 0-3.5 1.3-5.5 4z'/>",
	"zen": "<path d='M12 21c-4.5-2.5-7-6-7-10 3 0 5.5 1.3 7 3.5 1.5-2.2 4-3.5 7-3.5 0 4-2.5 7.5-7 10z'/><path d='M12 14.5V6M9.5 8.5L12 6l2.5 2.5'/>",
	"time": "<circle cx='12' cy='13' r='8'/><path d='M12 9v4l2.5 2.5M9.5 2.5h5'/>",
	"daily": "<rect x='3.5' y='5' width='17' height='15.5' rx='2.2'/><path d='M3.5 10h17M8 3v4M16 3v4'/><path d='M12 13.2l.9 1.8 2 .3-1.4 1.4.3 2-1.8-.9-1.8.9.3-2-1.4-1.4 2-.3z' fill='#ffffff' stroke='none'/>",
	"chaos": "<path d='M13 2.5L5 13.5h6l-1 8 8-11h-6z'/>",
	"shift": "<path d='M4 4h6M4 4v6M20 20h-6M20 20v-6M4 4l6 6M20 20l-6-6M20 4h-6M20 4v6M4 20h6M4 20v-6'/>",
	"puzzle": "<path d='M9 3.5h3v2a1.8 1.8 0 1 0 3.6 0v-2h3.9v3.9h-2a1.8 1.8 0 1 0 0 3.6h2v3.9h-3.9v-2a1.8 1.8 0 1 0-3.6 0v2H9v-3.9H7a1.8 1.8 0 1 1 0-3.6h2z'/>",
	"bolt": "<path d='M13 2.5L5 13.5h6l-1 8 8-11h-6z'/>",
	"sparkle": "<path d='M12 3v4M12 17v4M3 12h4M17 12h4M5.6 5.6l2.8 2.8M15.6 15.6l2.8 2.8M5.6 18.4l2.8-2.8M15.6 8.4l2.8-2.8'/>",
	"copy": "<rect x='8' y='8' width='12.5' height='12.5' rx='2'/><path d='M5.5 15.5H5a1.5 1.5 0 0 1-1.5-1.5V5A1.5 1.5 0 0 1 5 3.5h9A1.5 1.5 0 0 1 15.5 5v.5'/>",
}

static var _cache: Dictionary = {}


## Returns an icon texture rendered at `size` pixels.
static func get_icon(icon_name: String, size: int = 48) -> Texture2D:
	var key := "%s@%d" % [icon_name, size]
	if _cache.has(key):
		return _cache[key]
	var body: String = PATHS.get(icon_name, PATHS["close"])
	var svg := SVG_HEAD + body + "</svg>"
	var img := Image.new()
	var err := img.load_svg_from_string(svg, float(size) / 24.0)
	if err != OK:
		push_warning("Icon %s failed to render" % icon_name)
		img = Image.create(size, size, false, Image.FORMAT_RGBA8)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func has_icon(icon_name: String) -> bool:
	return PATHS.has(icon_name)
