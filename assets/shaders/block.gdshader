shader_type canvas_item;
// GRAVITY//SHIFT optical glass block.
//
// One quad per cell, batched per layer. Depth is faked with a signed distance
// field: the rounded-box SDF gives the silhouette, the bevel band and an
// approximate surface normal, which then drives diffuse light, polished bevel
// speculars, Fresnel edge reflections, a softbox highlight, internal caustics
// and subtle iridescence. See docs/VISUALS.md for the parameter guide.
//
// Per-cell data travels in the vertex colour so a whole layer stays one batch:
//   COLOR.rgb  crystal base colour
//   COLOR.a    <= 1: fade (spawn / dissolve)
//              >  1: fade = 1, energy = a - 1 (internal illumination: lock
//                    flash, impact, landing; in destruction mode: progress)
// Per-layer state (active piece, impact, destruction) uses uniforms on that
// layer's material; every material shares this one shader.

// --- Material (from ThemeDefinition) ---------------------------------------
uniform float glass_opacity : hint_range(0.3, 1.0) = 0.78;
uniform float bevel_width : hint_range(0.02, 0.5) = 0.17;
uniform float corner_radius : hint_range(0.0, 0.5) = 0.16;
uniform float glass_depth : hint_range(0.0, 1.0) = 0.7;
uniform float fresnel_strength : hint_range(0.0, 2.0) = 0.8;
uniform float specular_strength : hint_range(0.0, 2.0) = 0.75;
uniform float specular_softness : hint_range(0.0, 1.0) = 0.55;
uniform float iridescence_strength : hint_range(0.0, 1.0) = 0.25;
uniform float emission_strength : hint_range(0.0, 1.0) = 0.12;
uniform float frost_amount : hint_range(0.0, 1.0) = 0.0;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float shadow_strength : hint_range(0.0, 1.0) = 0.42;
uniform vec4 environment_tint : source_color = vec4(0.56, 0.85, 1.0, 1.0);
uniform vec4 environment_tint2 : source_color = vec4(0.71, 0.61, 1.0, 1.0);

// --- Shared environment -------------------------------------------------------
uniform vec2 light_direction = vec2(-0.55, -0.83); // towards the light (screen space)
uniform float light_angle = 0.0;       // counter-rotation of the cell's frame
uniform float reflection_offset = 0.0; // phase of the broad reflection bands
uniform float board_px = 576.0;        // board size, scales world-space bands
uniform float time_s = 0.0;            // presentation clock (pauses with the game)

// --- Layer state ----------------------------------------------------------------
uniform float active_piece_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float impact_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float motion : hint_range(0.0, 1.0) = 0.0;  // fast movement / soft drop
uniform float clear_intensity : hint_range(0.0, 1.0) = 0.0; // > 0.5: destruction mode
uniform bool ghost = false;

// --- Technical --------------------------------------------------------------------
uniform float quality = 2.0;   // 0 low, 1 medium, 2 high, 3 ultra
uniform float pad = 0.14;      // quad margin reserved for the contact shadow
uniform float tiles = 9.0;     // atlas tiles (plain + 8 accessibility glyphs)
uniform float glyph_strength = 0.0;

varying vec4 v_color;
varying vec2 v_world;

void vertex() {
	v_color = COLOR;
	v_world = VERTEX;
}

float sd_round_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

// Outward unit gradient of the rounded box SDF (the 2D surface normal).
vec2 sd_round_box_grad(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	vec2 g;
	if (q.x > 0.0 && q.y > 0.0) {
		g = normalize(q);
	} else {
		g = q.x > q.y ? vec2(1.0, 0.0) : vec2(0.0, 1.0);
	}
	return g * sign(p + 1e-5);
}

vec2 rot2(vec2 v, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(c * v.x - s * v.y, s * v.x + c * v.y);
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

// Distance to the nearest Voronoi edge: fracture lines for destruction.
float voronoi_edge(vec2 x) {
	vec2 n = floor(x);
	vec2 f = fract(x);
	vec2 mg = vec2(0.0);
	vec2 mr = vec2(0.0);
	float md = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = hash22(n + g);
			vec2 r = g + o - f;
			float d = dot(r, r);
			if (d < md) {
				md = d;
				mr = r;
				mg = g;
			}
		}
	}
	md = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = mg + vec2(float(i), float(j));
			vec2 o = hash22(n + g);
			vec2 r = g + o - f;
			if (dot(mr - r, mr - r) > 0.00001) {
				md = min(md, dot(0.5 * (mr + r), normalize(r - mr)));
			}
		}
	}
	return md;
}

void fragment() {
	float tile = floor(UV.x * tiles);
	vec2 luv = vec2(fract(UV.x * tiles), UV.y);
	float body_scale = 1.0 - 2.0 * pad;
	vec2 p = (luv - 0.5) * 2.0 / body_scale;      // -1..1 across the glass body
	float r = clamp(corner_radius * 2.0, 0.0, 0.98);
	float d = sd_round_box(p, vec2(1.0), r);
	float aa = max(fwidth(d), 0.004) * 1.1;
	float inside = 1.0 - smoothstep(-aa, aa, d);

	vec3 base = v_color.rgb;
	float fade = min(v_color.a, 1.0);
	float energy = max(v_color.a - 1.0, 0.0);
	vec3 hi = mix(base, vec3(1.0), 0.72);          // highlight tint
	vec3 deep = base * base * 0.6 + base * 0.04;   // optical absorption tint

	// Shared environment light, expressed in this cell's frame.
	vec2 L2 = rot2(normalize(light_direction), light_angle);
	vec2 g = sd_round_box_grad(p, vec2(1.0), r);
	float facing = dot(g, L2);                     // > 0: edge faces the light
	float bevel_t = clamp(-d / bevel_width, 0.0, 1.0);
	float slope = 1.0 - smoothstep(0.0, 1.0, bevel_t);  // 1 at the rim, 0 on the face
	vec3 N = normalize(vec3(g * slope * 1.7, 1.0));
	vec3 L = normalize(vec3(L2, 0.95));
	float ndl = dot(N, L);

	if (ghost) {
		// Holographic projection: thin rim, brighter interrupted corner
		// brackets, a whisper of fill. ~15-25% visual weight.
		float rim = (1.0 - smoothstep(0.0, 0.07, -d)) * inside;
		vec2 ap = abs(p);
		float corner = step(0.5, min(ap.x, ap.y));
		float dash = step(0.5, fract((p.x + p.y) * 2.5 + 0.25));
		float inner = smoothstep(0.0, 0.9, -d) * inside;
		vec3 c = mix(base, vec3(1.0), 0.45);
		// Hologram scanlines drifting slowly through the projection.
		float scan = 0.5 + 0.5 * sin(v_world.y / board_px * 180.0 - time_s * 2.0);
		float a = rim * mix(0.22 * dash, 0.7, corner) + inner * (0.08 + 0.04 * scan) + rim * 0.1;
		a += inside * (1.0 - smoothstep(0.0, 0.35, -d)) * 0.04 * (0.5 + 0.5 * facing);
		COLOR = vec4(c, clamp(a, 0.0, 1.0) * fade);
	} else {
		// Layer 1: coloured body with an internal gradient towards the light.
		float along = clamp(dot(p, L2) * 0.5 + 0.5, 0.0, 1.0); // 1 on the lit side
		vec3 body = mix(deep, base, 0.42 + 0.42 * along - 0.18 * glass_depth);
		float core = 1.0 - smoothstep(0.0, 1.35, length(p - L2 * 0.22));
		body += base * core * 0.16;
		// Layer 2: optical depth - edges are denser, the centre clearer.
		body = mix(body, deep * 0.75, slope * 0.6 * glass_depth);
		vec3 col = body * (0.78 + 0.32 * ndl);

		// Inset face: a fine groove where the bevel meets the face. Dark on the
		// lit side, catching transmitted light on the far side.
		float gd = abs(d + bevel_width * 1.04);
		float groove = 1.0 - smoothstep(0.0, 0.045, gd);
		col += hi * groove * 0.22 * clamp(-facing, 0.0, 1.0);
		col -= base * groove * 0.22 * clamp(facing, 0.0, 1.0);

		// Layer 3: polished bevel highlights (upper-left catches light).
		vec3 H = normalize(L + vec3(0.0, 0.0, 1.0));
		float shin = mix(80.0, 14.0, specular_softness);
		float spec_b = pow(max(dot(N, H), 0.0), shin) * slope;
		col += hi * spec_b * specular_strength * 1.15;
		float rim = (1.0 - smoothstep(0.0, 0.06, -d)) * inside;
		col += hi * rim * (0.12 + 0.55 * clamp(facing, 0.0, 1.0)) * fresnel_strength;
		col *= 1.0 - rim * 0.25 * clamp(-facing, 0.0, 1.0);  // lower-right rim darker

		// Layer 4: Fresnel - grazing angles reflect the cool environment.
		float fres = pow(1.0 - N.z, 1.4);
		vec3 env = mix(environment_tint.rgb, environment_tint2.rgb, 0.5 + 0.5 * g.x);
		col += env * fres * fresnel_strength * 0.55;

		// Internal caustic: light exiting through the far inner bevel.
		float caustic = (1.0 - smoothstep(0.0, 0.32, abs(d + bevel_width * 1.7)))
				* pow(clamp(-facing, 0.0, 1.0), 2.0);
		col += hi * caustic * (0.28 + 0.3 * glass_depth);
		// Light piping: total internal reflection makes the inside of the
		// bevel glow faintly all the way round, the hallmark of thick glass.
		float pipe = (1.0 - smoothstep(0.0, 0.2, abs(d + bevel_width * 1.25))) * (1.0 - slope);
		col += mix(base, hi, 0.35) * pipe * 0.16 * glass_depth;
		// Deep face: the centre reads as looking *into* the crystal.
		float face = smoothstep(0.0, 0.7, -d - bevel_width);
		col = mix(col, col * 0.86 + deep * 0.1, face * glass_depth * 0.5);

		if (quality > 0.5) {
			// Layer 5: softbox specular - a soft rounded bar, gently drifting
			// with a world-space phase so neighbouring blocks agree.
			float drift = sin(time_s * 0.21 + v_world.x / board_px * 2.2 + reflection_offset) * 0.05;
			vec2 sp = rot2(p - (L2 * 0.42 + vec2(drift, drift * 0.6)), -0.62);
			float soft = mix(0.06, 0.42, specular_softness);
			float sbox = sd_round_box(sp, vec2(0.5, 0.16), 0.15);
			float sb = 1.0 - smoothstep(-soft, soft, sbox);
			// A second, fainter window reflection gives the softbox real shape.
			float sbox2 = sd_round_box(sp - vec2(0.0, 0.34), vec2(0.36, 0.05), 0.05);
			sb += (1.0 - smoothstep(-soft * 0.6, soft * 0.6, sbox2)) * 0.4;
			col += vec3(1.0) * sb * specular_strength * (0.18 + 0.12 * active_piece_intensity) * (1.0 - slope);
			// Broad reflection bands sweeping slowly across the whole board.
			float bandp = dot(v_world, vec2(0.62, 0.42)) / board_px * 5.5 - time_s * 0.18 + reflection_offset;
			float band = smoothstep(0.82, 1.0, sin(bandp));
			col += env * band * 0.07 * (1.0 - slope * 0.5);
		}
		if (quality > 0.5 && iridescence_strength > 0.0) {
			// Layer 6: subtle thin-film iridescence along the bevel.
			float ang = atan(g.y, g.x);
			vec3 ir = 0.5 + 0.5 * cos(6.2832 * (vec3(0.0, 0.33, 0.67) + ang * 0.16 + d * 2.4 + time_s * 0.025));
			col += (ir - 0.5) * slope * (0.35 + fres) * iridescence_strength * 0.32;
		}
		if (frost_amount > 0.0) {
			float grain = hash12(floor((p + 3.0) * 34.0));
			col += vec3(0.85, 0.94, 1.0) * frost_amount * (grain * 0.06 + 0.05) * (1.0 - slope);
			if (quality > 1.5) {
				float sparkle = step(0.986, hash12(floor((p + 2.0) * 11.0)));
				col += vec3(1.0) * sparkle * frost_amount * 0.4 * (1.0 - slope);
			}
		}
		if (metallic > 0.0) {
			// Liquid metal: environment bands replace transmission.
			float m_band = 0.55 + 0.45 * sin(dot(p, vec2(0.6, 1.4)) * 2.2 + dot(v_world, vec2(0.3, 0.5)) / board_px * 4.0 + time_s * 0.12);
			vec3 metal = mix(base * 0.35, hi, m_band) + env * fres * 0.4 + vec3(1.0) * spec_b * 0.6;
			col = mix(col, metal, metallic * 0.85);
		}
		if (tile > 0.5 && glyph_strength > 0.0) {
			float glyph = texture(TEXTURE, UV).a;
			col = mix(col, vec3(0.03, 0.035, 0.05), glyph * glyph_strength * 0.85);
		}

		// Destruction mode: energy is progress 0..1 of the break-up.
		float destroying = step(0.5, clear_intensity);
		float prog = energy * destroying;
		float illum = energy * (1.0 - destroying);
		if (destroying > 0.5) {
			col += hi * prog * prog * 1.1 + base * prog * 0.35;
			if (quality > 0.5) {
				float edge = voronoi_edge(v_world / board_px * 34.0 + 3.0);
				float crack = 1.0 - smoothstep(0.0, 0.05, edge);
				col = mix(col, vec3(1.0), crack * smoothstep(0.25, 0.75, prog) * 0.85 * inside);
			}
		}
		// Layer 8: controlled emission + transient internal illumination.
		col += base * emission_strength * (0.55 + 0.45 * core);
		col += hi * illum * (0.35 + 0.35 * core) + base * illum * 0.25;
		col += hi * (motion * 0.12 + impact_intensity * 0.35) * core;
		col += hi * active_piece_intensity * 0.05 * core;

		// Alpha: denser at the polished edges, the face lets the arena through.
		float body_a = mix(glass_opacity, 0.98, slope * 0.85);
		body_a = min(1.0, body_a + illum * 0.25 + prog * 0.3 + metallic * 0.3);
		float a_body = body_a * inside;
		// Layer 7: contact shadow / occlusion, cast away from the light.
		float ds = sd_round_box(p + L2 * 0.08, vec2(1.0), r);
		float shadow = (1.0 - smoothstep(-0.04, 0.26, ds)) * shadow_strength * (1.0 - inside);
		shadow *= 1.0 - prog;
		float a_out = a_body + shadow * (1.0 - a_body);
		vec3 c_out = col * a_body / max(a_out, 0.0001);
		COLOR = vec4(c_out, a_out * fade);
	}
}
