shader_type canvas_item;
// Precision-machined glass block. One draw per cell; the atlas texture holds
// a plain tile plus eight accessibility glyph masks (tile index = slot + 1).
// COLOR.rgb is the piece colour; values above 1.0 add emissive "energy".

uniform float glass : hint_range(0.0, 1.0) = 0.8;
uniform float gloss : hint_range(0.0, 1.0) = 0.6;
uniform float edge_glow : hint_range(0.0, 2.0) = 1.0;
uniform float inner_glow : hint_range(0.0, 1.0) = 0.5;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float frost : hint_range(0.0, 1.0) = 0.0;
uniform float radius : hint_range(0.0, 0.5) = 0.18;
uniform float pad = 0.14;          // fraction of the quad reserved for halo
uniform float tiles = 9.0;
uniform float glyph_strength = 0.0;
uniform float halo_strength = 0.35;
uniform float quality = 2.0;       // 0 low .. 3 ultra
uniform bool ghost = false;
uniform float light_angle = 0.0;   // counter-rotation for the light direction

float sd_round_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

varying vec4 v_color;

void vertex() {
	v_color = COLOR;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	float tile = floor(UV.x * tiles);
	vec2 luv = vec2(fract(UV.x * tiles), UV.y);
	float body_scale = 1.0 - 2.0 * pad;
	vec2 p = (luv - 0.5) * 2.0 / body_scale;  // -1..1 across the block body
	float r = radius * 2.0;
	float d = sd_round_box(p, vec2(1.0), r);
	float aa = max(fwidth(d), 0.002) * 1.2;
	float inside = 1.0 - smoothstep(-aa, aa, d);

	vec3 base = min(v_color.rgb, vec3(1.0));
	float energy = max(max(v_color.r, v_color.g), v_color.b) - 1.0;
	energy = max(energy, 0.0);

	// Light direction rotated so highlights stay screen-relative.
	float ca = cos(light_angle);
	float sa = sin(light_angle);
	vec2 lp = vec2(ca * p.x - sa * p.y, sa * p.x + ca * p.y);
	float gy = clamp(lp.y * 0.5 + 0.5, 0.0, 1.0);

	if (ghost) {
		float ring = smoothstep(-0.16, -0.07, d) * (1.0 - smoothstep(-0.03, aa, d));
		float fill = inside * 0.10;
		vec3 c = mix(base, vec3(1.0), 0.25);
		float a = clamp(ring * 0.75 + fill, 0.0, 1.0);
		COLOR = vec4(c, a * v_color.a);
	} else {
		float rim = smoothstep(-0.42, 0.0, d);
		// Body: soft vertical gradient (lit from above) with internal depth.
		vec3 body = base * mix(1.08, 0.5, gy);
		vec3 col = mix(body, base * 0.22 + vec3(0.02), glass * (1.0 - rim) * 0.78);
		// Inner glow from the core of the glass.
		col += base * inner_glow * 0.42 * (1.0 - smoothstep(0.0, 1.25, length(lp + vec2(0.0, 0.15))));
		// Thin luminous edge, brighter on the lit side.
		float edge = smoothstep(-0.2, -0.06, d) * (1.0 - smoothstep(-0.04, aa, d));
		col += mix(base, vec3(1.0), 0.55) * edge * edge_glow * (0.55 + 0.75 * (1.0 - gy));
		if (quality > 0.5) {
			// Directional specular highlight (top-left) and reflection streak.
			float hl = smoothstep(0.6, 0.0, length((lp - vec2(-0.42, -0.58)) * vec2(0.85, 1.9)));
			col += vec3(1.0) * hl * gloss * 0.42;
			float streak = smoothstep(0.1, 0.0, abs(lp.x + lp.y * 0.85 + 0.3)) * (1.0 - rim);
			col += vec3(1.0) * streak * gloss * 0.16 * glass;
			// Lower inner reflection.
			float low = smoothstep(0.25, 0.0, abs(d + 0.16)) * smoothstep(0.2, 0.9, gy);
			col += base * low * 0.22;
		}
		if (metallic > 0.0) {
			float brush = hash(vec2(floor(lp.y * 40.0), 3.0)) * 0.18 + 0.82;
			float band = 0.6 + 0.4 * sin(lp.y * 3.2 + lp.x * 1.4 + 1.2);
			col = mix(col, base * band * brush * 1.1 + vec3(0.08), metallic * 0.75);
		}
		if (frost > 0.0 && quality > 0.5) {
			float sparkle = step(0.985, hash(floor((p + 2.0) * 9.0)));
			col += vec3(1.0) * sparkle * frost * 0.5 * (1.0 - rim);
			col = mix(col, vec3(0.85, 0.95, 1.0), frost * 0.12 * rim);
		}
		if (tile > 0.5 && glyph_strength > 0.0) {
			float g = texture(TEXTURE, UV).a;
			col = mix(col, vec3(0.04, 0.05, 0.08), g * glyph_strength * 0.85);
		}
		col += base * energy * 1.15 + vec3(energy * 0.35);
		float halo = exp(-max(d, 0.0) * 7.0) * (1.0 - inside) * (halo_strength * edge_glow + energy * 0.8);
		vec3 out_col = col * inside + base * (1.0 - inside) * 1.4;
		float a = clamp(inside + halo, 0.0, 1.0);
		COLOR = vec4(out_col, a * v_color.a);
	}
}
