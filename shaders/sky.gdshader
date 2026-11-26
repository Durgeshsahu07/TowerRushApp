shader_type canvas_item;
render_mode unshaded;

uniform vec4 tint_top : source_color = vec4(0.20, 0.43, 0.66, 1.0);
uniform vec4 tint_middle : source_color = vec4(0.33, 0.63, 0.74, 1.0);
uniform vec4 tint_bottom : source_color = vec4(0.76, 0.82, 0.74, 1.0);
uniform vec4 nebula_tint : source_color = vec4(0.50, 0.31, 0.92, 1.0);
uniform float nebula_strength = 0.0;
uniform float drift = 0.0;
uniform float cloud_strength = 1.0;
uniform float cloud_drift = 0.0;

float cloud(vec2 point) {
	float outline = min(length(point - vec2(-0.12, 0.025)) - 0.105,
		min(length(point - vec2(0.0, -0.025)) - 0.142, length(point - vec2(0.15, 0.018)) - 0.113));
	float edge = 1.0 - smoothstep(-0.016, 0.023, outline);
	float lit_top = 1.0 - smoothstep(-0.13, 0.09, point.y);
	float rim = (1.0 - smoothstep(0.004, 0.032, abs(outline))) * lit_top;
	return edge * lit_top * 0.34 + rim * 0.075;
}

void fragment() {
	vec2 p = UV;
	vec3 sky = mix(tint_top.rgb, tint_middle.rgb, smoothstep(0.03, 0.65, p.y));
	sky = mix(sky, tint_bottom.rgb, smoothstep(0.60, 1.03, p.y));
	if (cloud_strength > 0.001) {
		vec2 space = vec2(p.x, p.y * 1.77);
		float high_cloud = cloud(space - vec2(1.03 + cloud_drift, 0.44));
		float low_cloud = cloud((space - vec2(0.015 + cloud_drift * 0.6, 0.97)) * 1.55);
		sky = mix(sky, vec3(0.88, 0.96, 1.0), (high_cloud + low_cloud * 0.53) * cloud_strength);
	}
	if (nebula_strength > 0.001) {
		float bend = p.y - 0.58 + 0.19 * sin(p.x * 5.0 + drift);
		float veil = exp(-bend * bend * 27.0);
		float wisps = sin(p.x * 15.0 + p.y * 26.0 + 1.8 * sin(p.y * 11.0 - drift));
		float dust = sin(p.x * 37.0 - p.y * 42.0 + drift * 0.7);
		sky += nebula_tint.rgb * veil * (0.12 + 0.045 * wisps + 0.025 * dust) * nebula_strength;
	}
	float dither = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) / 255.0;
	COLOR = vec4(sky + dither, 1.0);
}
