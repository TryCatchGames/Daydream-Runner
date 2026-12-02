shader_type canvas_item;
render_mode blend_mix;

uniform vec4 flash_tint : source_color = vec4(1.0, 1.0, 1.0, 0.0);

void fragment() {
	vec4 original = texture(TEXTURE, UV) * COLOR;
	vec3 flashed = mix(original.rgb, flash_tint.rgb, flash_tint.a);
	COLOR = vec4(flashed, original.a);
}
