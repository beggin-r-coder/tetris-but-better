shader_type canvas_item;
// The gravitational chamber: a dark-glass enclosure with a precision-machined
// frame, a quiet grid, inset shadows, floor illumination along the current
// gravity direction and an anticipation wave along the next one.

uniform vec4 accent : source_color = vec4(0.5, 0.89, 0.94, 1.0);
uniform vec4 accent2 : source_color = vec4(0.66, 0.55, 0.98, 1.0);
uniform vec4 arena_color : source_color = vec4(0.043, 0.051, 0.075, 1.0); // #0B0D13
uniform vec4 grid_color : source_color = vec4(0.106, 0.125, 0.169, 1.0);  // #1B202B
uniform float cells = 12.0;
uniform float pad = 0.03;           // quad margin outside the well (frame + glow)
uniform float charge = 0.0;         // 0..1 energy right before / during a shift
uniform float warn = 0.0;           // shift on the next lock
uniform vec2 next_dir = vec2(0.0, 1.0); // screen direction of the coming floor
uniform float danger = 0.0;         // 0..1 stack height warning
uniform float clear_glow = 0.0;     // environmental response to big clears
uniform float wave = 0.0;           // 0..1 perfect-clear optical wave (0 = off)
uniform float time_s = 0.0;
uniform float frame_glow = 1.0;     // quality scale for glows
uniform float dim = 0.0;
uniform float rot = 0.0;            // residual arena rotation (keeps lighting screen-relative)

float sd_round_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0 / (1.0 - 2.0 * pad);
	float d = sd_round_box(p, vec2(1.0), 0.05);
	float aa = max(fwidth(d), 0.001);
	float inside = 1.0 - smoothstep(-aa, aa, d);
	// Screen-relative position (the arena may be mid-rotation).
	vec2 sp = vec2(cos(rot) * p.x - sin(rot) * p.y, sin(rot) * p.x + cos(rot) * p.y);
	vec2 light = normalize(vec2(-0.55, -0.83));

	// --- Interior ---------------------------------------------------------
	vec3 col = arena_color.rgb * (1.06 - 0.12 * (sp.y * 0.5 + 0.5));
	// Faint diagonal environment reflection on the enclosure glass.
	float sheen = smoothstep(0.6, 1.0, sin(dot(sp, vec2(0.7, 0.45)) * 1.6 - 0.9 + time_s * 0.03));
	col += vec3(0.6, 0.8, 1.0) * sheen * 0.012;
	// Grid: thin, low contrast, but present.
	vec2 g = (p * 0.5 + 0.5) * cells;
	vec2 gf = abs(fract(g) - 0.5);
	float gw = fwidth(g.x) * 1.1;
	float grid = max(smoothstep(0.5 - gw, 0.5, gf.x), smoothstep(0.5 - gw, 0.5, gf.y));
	// Tiny cross marks at grid intersections read as machined detail.
	float cross = (1.0 - smoothstep(0.0, gw * 2.5, min(gf.x, gf.y) - 0.0)) * step(0.42, max(gf.x, gf.y));
	col = mix(col, grid_color.rgb, clamp(grid * grid_color.a + cross * grid_color.a * 0.4, 0.0, 1.0));
	// Floor illumination: gravity is always screen-down.
	float floor_band = smoothstep(0.45, 1.0, sp.y);
	col += accent.rgb * floor_band * floor_band * 0.07 * frame_glow;
	// Anticipation: a light wave travelling along the coming floor.
	float edge_next = smoothstep(0.35, 1.0, dot(sp, next_dir));
	vec2 along_v = vec2(-next_dir.y, next_dir.x);
	float travel = 0.5 + 0.5 * sin(dot(sp, along_v) * 5.0 - time_s * 5.0);
	float anticip = max(warn * (0.55 + 0.45 * travel), charge);
	col += mix(accent.rgb, accent2.rgb, 0.5) * edge_next * edge_next * anticip * 0.16 * frame_glow;
	// Environmental response to big clears and the perfect-clear wave.
	col += accent.rgb * clear_glow * 0.05;
	if (wave > 0.0) {
		float rad = length(sp);
		float ring = exp(-pow((rad - wave * 1.6) * 6.0, 2.0)) * (1.0 - wave);
		col += mix(accent.rgb, accent2.rgb, rad * 0.5) * ring * 0.35;
		col += vec3(1.0) * ring * grid * 0.25;
	}
	// Inset shadow: the floor of the chamber sits below the frame.
	col *= 0.62 + 0.38 * smoothstep(0.0, 0.16, -d);
	col *= 1.0 - 0.25 * smoothstep(-0.06, 0.0, d) * clamp(dot(sp, light) * 0.5 + 0.5, 0.0, 1.0);
	col = mix(col, col * 0.35, dim);

	// --- Machined frame ---------------------------------------------------------
	vec2 n2 = normalize(sp + 1e-4);
	float lit = clamp(dot(n2, light) * 0.5 + 0.5, 0.0, 1.0);   // 1 on the top-left
	float band = 1.0 - smoothstep(0.0, aa * 1.5, abs(d - 0.012) - 0.009);
	vec3 metal = mix(vec3(0.11, 0.125, 0.16), vec3(0.42, 0.47, 0.55), pow(lit, 1.6));
	float bevel_line = 1.0 - smoothstep(0.0, aa * 1.6, abs(d - 0.004));
	vec3 frame_col = metal + vec3(0.85, 0.92, 1.0) * bevel_line * lit * 0.35;
	// Minimal accent light inside the frame; warms up before a shift.
	float inner_line = 1.0 - smoothstep(0.0, aa * 1.4, abs(d + 0.006));
	vec3 accent_mix = mix(accent.rgb, accent2.rgb, smoothstep(-0.8, 1.0, sp.y) * 0.7);
	accent_mix = mix(accent_mix, accent2.rgb, charge * (0.6 + 0.4 * sin(time_s * 14.0)));
	accent_mix = mix(accent_mix, vec3(1.0, 0.36, 0.45), danger * 0.55);
	float energy = frame_glow * (0.35 + charge * 1.2 + warn * 0.25 + clear_glow * 0.6);
	// Corner details: short illuminated brackets just outside the frame.
	vec2 ap = abs(sp);
	float corner = step(0.86, min(ap.x, ap.y));
	float bracket = (1.0 - smoothstep(0.0, aa * 1.5, abs(d - 0.03))) * corner;
	float glow = exp(-max(d, 0.0) * 42.0) * (1.0 - inside) * 0.3;

	vec3 outc = col * inside;
	float a = inside * 0.97;
	outc = mix(outc, frame_col, band);
	a = max(a, band);
	outc += accent_mix * inner_line * (0.35 + energy * 0.5) * inside;
	outc += mix(accent.rgb, vec3(1.0), 0.4) * bracket * (0.55 + energy * 0.4);
	a = max(a, bracket * 0.9);
	outc += accent_mix * glow * energy;
	a = clamp(a + glow * energy, 0.0, 1.0);
	COLOR = vec4(outc, a);
}
