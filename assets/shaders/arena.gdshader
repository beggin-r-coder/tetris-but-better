shader_type canvas_item;
// Arena panel: glass well with a fine grid, inner shadow, luminous frame and
// a directional "floor" glow showing where gravity currently pulls.

uniform vec4 accent : source_color = vec4(0.47, 0.91, 1.0, 1.0);
uniform vec4 accent2 : source_color = vec4(1.0, 0.24, 0.65, 1.0);
uniform vec4 grid_color : source_color = vec4(1.0, 1.0, 1.0, 0.045);
uniform float cells = 12.0;
uniform float pad = 0.03;           // quad margin outside the well
uniform float charge = 0.0;         // 0..1 anticipation glow before a shift
uniform float danger = 0.0;         // 0..1 stack height warning
uniform float time_s = 0.0;
uniform float frame_glow = 1.0;
uniform float dim = 0.0;
uniform float rot = 0.0;            // residual arena rotation (keeps glow screen-relative)

float sd_round_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0 / (1.0 - 2.0 * pad);
	float d = sd_round_box(p, vec2(1.0), 0.04);
	float aa = max(fwidth(d), 0.001);
	float inside = 1.0 - smoothstep(-aa, aa, d);
	vec2 g = (p * 0.5 + 0.5) * cells;
	vec2 gf = abs(fract(g) - 0.5);
	float gw = fwidth(g.x) * 1.2;
	float grid = max(smoothstep(0.5 - gw, 0.5, gf.x), smoothstep(0.5 - gw, 0.5, gf.y));
	vec3 well = vec3(0.025, 0.03, 0.045);
	vec2 sp = vec2(cos(rot) * p.x - sin(rot) * p.y, sin(rot) * p.x + cos(rot) * p.y);
	// Floor glow at the bottom (gravity is always screen-down).
	float floor_glow = smoothstep(0.55, 1.0, sp.y) * 0.12;
	vec3 col = well + accent.rgb * floor_glow;
	col += grid_color.rgb * grid * grid_color.a * 2.2;
	// Inner shadow near edges.
	col *= 0.75 + 0.25 * smoothstep(0.0, 0.18, -d);
	col = mix(col, col * 0.35, dim);
	// Frame line + glow.
	float frame = 1.0 - smoothstep(0.0, aa * 2.5, abs(d + 0.006));
	float glow = exp(-abs(d) * 30.0) * 0.5;
	vec3 frame_col = mix(accent.rgb, accent2.rgb, smoothstep(-0.6, 1.0, sp.y) * 0.85);
	frame_col = mix(frame_col, accent2.rgb, charge * (0.6 + 0.4 * sin(time_s * 18.0)));
	frame_col = mix(frame_col, vec3(1.0, 0.33, 0.44), danger * 0.6);
	float energy = frame_glow * (0.55 + charge * 1.4);
	vec3 outc = col * inside + frame_col * (frame * 0.9 + glow * energy);
	float a = clamp(inside * 0.96 + frame + glow * energy, 0.0, 1.0);
	COLOR = vec4(outc, a);
}
