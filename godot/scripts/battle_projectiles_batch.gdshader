shader_type canvas_item;
render_mode unshaded;

varying vec4 tint;

void vertex() {
	float tile = round(INSTANCE_CUSTOM.r * 255.0);
	vec2 atlas_cell = vec2(mod(tile, 8.0), floor(tile / 8.0));
	vec2 cell_size = vec2(112.0, 80.0);
	UV = (atlas_cell * cell_size + vec2(0.5) + UV * (cell_size - vec2(1.0))) * TEXTURE_PIXEL_SIZE;
	tint = COLOR;
	if (INSTANCE_CUSTOM.g > 0.75) {
		tint.rgb *= vec3(1.22, 1.08, 0.80);
	} else if (INSTANCE_CUSTOM.g > 0.25) {
		tint.rgb *= vec3(0.92, 1.15, 1.0);
	}
}

void fragment() {
	COLOR = texture(TEXTURE, UV) * tint;
}
