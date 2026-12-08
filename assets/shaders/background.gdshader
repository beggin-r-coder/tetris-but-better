shader_type canvas_item;
// Studio atmosphere: a near-black gradient lit by two very soft, slowly
// drifting area lights (cyan and violet), faint light shafts, sparse floating
// dust and a vignette. Deliberately quiet: it frames the glass, never competes.

uniform vec4 color_top : source_color = vec4(0.02, 0.024, 0.035, 1.0);
uniform vec4 color_bottom : source_color = vec4(0.04, 0.047, 0.08, 1.0);
uniform vec4 accent : source_color = vec4(0.5, 0.89, 0.94, 1.0);
uniform vec4 accent2 : source_color = vec4(0.66, 0.55, 0.98, 1.0);
uniform float time_s = 0.0;
uniform float pulse = 0.0;          // 0..1 gravity shift energy
uniform vec2 pulse_center = vec2(0.5, 0.45);
uniform float aspect = 0.5625;      // width / height
uniform float detail = 1.0;         // 0 = static gradient, 1 = lights, 2 = + shafts & dust
uniform float intensity = 0.0;      // musical intensity, slightly lifts the lights

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 uv = UV;
	vec2 q = (uv - 0.5) * vec2(aspect, 1.0);
	vec3 col = mix(color_top.rgb, color_bottom.rgb, smoothstep(0.0, 1.0, uv.y));
	if (detail > 0.0) {
		float boost = 1.0 + intensity * 0.3;
		// Two large area lights drifting on very slow orbits.
		vec2 c1 = vec2(-0.32 + 0.05 * sin(time_s * 0.05), -0.36 + 0.04 * cos(time_s * 0.04));
		vec2 c2 = vec2(0.34 + 0.05 * cos(time_s * 0.045), 0.32 + 0.05 * sin(time_s * 0.035));
		col += accent.rgb * exp(-dot(q - c1, q - c1) * 5.0) * 0.05 * boost;
		col += accent2.rgb * exp(-dot(q - c2, q - c2) * 4.0) * 0.05 * boost;
		// Soft pool of light behind the arena.
		vec2 ca = q - vec2(0.0, -0.05);
		col += mix(accent.rgb, accent2.rgb, 0.4) * exp(-dot(ca, ca) * 6.0) * 0.022;
		if (detail > 1.0) {
			// Light shafts falling from the upper left, barely visible.
			float sh = dot(q, normalize(vec2(0.86, -0.5)));
			float shafts = 0.5 + 0.5 * sin(sh * 22.0 + time_s * 0.06) * sin(sh * 9.0 - time_s * 0.04);
			shafts *= smoothstep(0.65, -0.3, uv.y + uv.x * 0.4) * 0.5;
			col += vec3(0.75, 0.88, 1.0) * shafts * 0.012;
			// Sparse dust motes drifting upward, twinkling slowly.
			vec2 dg = vec2(uv.x * aspect * 34.0, uv.y * 34.0 + time_s * 0.35);
			vec2 cell = floor(dg);
			float h = hash12(cell);
			if (h > 0.93) {
				vec2 o = vec2(hash12(cell + 7.1), hash12(cell + 3.7)) * 0.8 + 0.1;
				float dist = length(fract(dg) - o);
				float tw = 0.5 + 0.5 * sin(time_s * (0.6 + h * 1.4) + h * 40.0);
				col += mix(accent.rgb, vec3(1.0), 0.6) * smoothstep(0.08, 0.0, dist) * tw * 0.12;
			}
		}
		// Gravity shift: a broad, soft wash rather than a ring.
		if (pulse > 0.0) {
			vec2 pc = (uv - pulse_center) * vec2(aspect, 1.0);
			float rad = length(pc);
			float ring = exp(-pow((rad - (1.0 - pulse) * 0.8) * 7.0, 2.0)) * pulse;
			col += mix(accent.rgb, accent2.rgb, 0.5) * ring * 0.06;
			col += accent.rgb * pulse * 0.015;
		}
	}
	// Fine dithering hides gradient banding on 8-bit panels.
	col += (hash12(FRAGCOORD.xy) - 0.5) / 255.0;
	vec2 v = (uv - 0.5) * vec2(1.0, 0.9);
	col *= 1.0 - dot(v, v) * 0.6;
	COLOR = vec4(col, 1.0);
}
