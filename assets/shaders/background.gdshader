shader_type canvas_item;
// Animated backdrop: theme gradient, receding perspective grid, slow neon
// light sweeps in the corners, vignette and a gravity-shift pulse.

uniform vec4 color_top : source_color = vec4(0.03, 0.035, 0.05, 1.0);
uniform vec4 color_bottom : source_color = vec4(0.07, 0.08, 0.15, 1.0);
uniform vec4 accent : source_color = vec4(0.47, 0.91, 1.0, 1.0);
uniform vec4 accent2 : source_color = vec4(1.0, 0.24, 0.65, 1.0);
uniform float time_s = 0.0;
uniform float pulse = 0.0;          // 0..1 gravity shift energy
uniform vec2 pulse_center = vec2(0.5, 0.45);
uniform float aspect = 0.5625;      // width / height
uniform float detail = 1.0;         // 0 = static gradient only
uniform float intensity = 0.0;      // musical intensity, brightens accents

float line_mask(float x, float w) {
	return smoothstep(w, 0.0, abs(x));
}

void fragment() {
	vec2 uv = UV;
	vec3 col = mix(color_top.rgb, color_bottom.rgb, smoothstep(0.0, 1.0, uv.y));
	if (detail > 0.0) {
		// Perspective floor grid in the lower third.
		float horizon = 0.72;
		if (uv.y > horizon) {
			float depth = (uv.y - horizon) / (1.0 - horizon);
			float z = 1.0 / max(depth, 0.02);
			float gx = (uv.x - 0.5) * z * aspect * 2.2;
			float gz = z * 0.9 + time_s * 0.15;
			float lines = max(line_mask(fract(gx) - 0.5, 0.02 * z) * 0.0 + line_mask(abs(fract(gx + 0.5) - 0.5) - 0.5, 0.035 * z),
				line_mask(abs(fract(gz) - 0.5) - 0.5, 0.05 * z));
			float fade = smoothstep(0.0, 0.6, depth) * (1.0 - smoothstep(0.85, 1.0, depth) * 0.3);
			col += mix(accent.rgb, accent2.rgb, uv.x) * lines * fade * 0.07;
		}
		// Diagonal neon sweeps (corners), drifting slowly.
		float diag = uv.x * aspect * 1.0 + uv.y;
		float s1 = line_mask(diag - (1.28 + 0.03 * sin(time_s * 0.35)), 0.006) * smoothstep(0.55, 1.0, uv.y);
		float s1g = line_mask(diag - (1.28 + 0.03 * sin(time_s * 0.35)), 0.08) * smoothstep(0.55, 1.0, uv.y);
		float s2 = line_mask(diag - (0.18 + 0.03 * cos(time_s * 0.3)), 0.005) * (1.0 - smoothstep(0.0, 0.4, uv.y));
		float s2g = line_mask(diag - (0.18 + 0.03 * cos(time_s * 0.3)), 0.07) * (1.0 - smoothstep(0.0, 0.4, uv.y));
		float boost = 1.0 + intensity * 0.6;
		col += accent2.rgb * (s1 * 0.55 + s1g * 0.12) * boost;
		col += accent.rgb * (s2 * 0.35 + s2g * 0.08) * boost;
		// Soft ambient glow behind the arena.
		vec2 c = (uv - vec2(0.5, 0.45)) * vec2(aspect, 1.0);
		col += accent.rgb * 0.035 * exp(-dot(c, c) * 9.0) * boost;
		// Gravity pulse ring.
		if (pulse > 0.0) {
			vec2 pc = (uv - pulse_center) * vec2(aspect, 1.0);
			float rad = length(pc);
			float ring_r = (1.0 - pulse) * 0.9;
			float ring = line_mask(rad - ring_r, 0.06) * pulse;
			col += mix(accent.rgb, accent2.rgb, 0.5) * ring * 0.18;
			col += accent.rgb * pulse * 0.03;
		}
	}
	// Vignette.
	vec2 v = (uv - 0.5) * vec2(1.0, 0.9);
	col *= 1.0 - dot(v, v) * 0.55;
	COLOR = vec4(col, 1.0);
}
