shader_type canvas_item;

uniform sampler2D full_texture : source_color, filter_nearest, repeat_disable;
uniform float progress : hint_range(0.0, 1.0) = 0.0;

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	bool filled = progress >= 1.0 || (progress > 0.0 && UV.y >= 1.0 - progress);
	// Seleciona o RGBA inteiro, inclusive os pixels transparentes do centro.
	vec4 pixel = filled ? texture(full_texture, UV) : texture(TEXTURE, UV);
	COLOR = pixel * tint;
}
