shader_type canvas_item;
render_mode unshaded;

uniform float realm = 0.0;
uniform float clock_seconds = 0.0;
uniform float dawn = 0.0;
uniform float changing = 0.0;
uniform float warning = 0.0;

void fragment() {
	vec2 edge = min(UV, 1.0 - UV);
	float narrow = min(edge.x, edge.y);
	float rim = 1.0 - smoothstep(0.0, 0.118, narrow);
	float corner = 1.0 - smoothstep(0.03, 0.151, length(edge * vec2(1.15, 0.86)));
	float beat = 0.5 + 0.5 * sin(clock_seconds * 1.7);
	float alpha = 0.0;
	if (realm > 2.5) {
		alpha = (0.44 + beat * 0.085) * (0.64 * rim + 0.36 * rim * rim);
	} else if (realm > 1.5) {
		alpha = (0.30 + beat * 0.065) * (rim * 0.86 + corner * 0.14);
	} else if (realm > 0.5) {
		alpha = corner * (0.19 + 0.072 * beat);
	}
	alpha *= 1.0 - 0.20 * warning * beat;
	float pulse_pos = 0.114 * changing;
	float wave = (1.0 - smoothstep(0.008, 0.024, abs(narrow - pulse_pos))) * changing * rim;
	alpha += wave * 0.28;
	vec3 gold = vec3(1.0, 0.78, 0.37);
	vec3 crimson = vec3(0.86, 0.22, 0.15);
	vec3 tone = mix(crimson, gold, smoothstep(0.0, 0.099, narrow));
	float ray = 0.0;
	float slant = UV.y + (1.0 - UV.x) * 0.69;
	for (int i = 0; i < 4; i++) {
		float axis = 0.023 + float(i) * 0.047 + sin(clock_seconds) * 0.003;
		ray += 1.0 - smoothstep(0.004, 0.021, abs(slant - axis));
	}
	ray *= smoothstep(0.69, 1.0, UV.x) * (1.0 - smoothstep(0.01, 0.125, UV.y));
	float morning = dawn * (0.20 * rim + 0.13 * ray * ray);
	tone = mix(tone, vec3(1.0, 0.91, 0.68), clamp(morning * 3.8, 0.0, 1.0));
	COLOR = vec4(tone, clamp(alpha + morning, 0.0, 0.66));
}
