shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform float scanline_intensity : hint_range(0.0, 0.25) = 0.09;
uniform float rgb_shift_intensity : hint_range(0.0, 0.003) = 0.0008;
uniform float vignette_intensity : hint_range(0.0, 0.5) = 0.14;
uniform float phosphor_glow_intensity : hint_range(0.0, 0.3) = 0.08;
uniform float screen_curvature : hint_range(0.0, 0.03) = 0.008;
uniform float flicker_intensity : hint_range(0.0, 0.03) = 0.008;

const vec3 LUMA_WEIGHTS = vec3(0.2126, 0.7152, 0.0722);


void fragment() {
	vec2 centered_uv = SCREEN_UV * 2.0 - 1.0;
	float radius_squared = dot(centered_uv, centered_uv);
	vec2 curved_uv = centered_uv * (1.0 - screen_curvature * radius_squared);
	vec2 half_texel = SCREEN_PIXEL_SIZE * 0.5;
	vec2 uv = clamp(curved_uv * 0.5 + 0.5, half_texel, vec2(1.0) - half_texel);

	float edge_factor = smoothstep(0.12, 1.8, radius_squared);
	float channel_offset = rgb_shift_intensity * edge_factor;
	vec2 red_uv = clamp(uv + vec2(channel_offset, 0.0), half_texel, vec2(1.0) - half_texel);
	vec2 blue_uv = clamp(uv - vec2(channel_offset, 0.0), half_texel, vec2(1.0) - half_texel);
	vec4 center_sample = texture(screen_texture, uv);
	vec3 color;
	color.r = texture(screen_texture, red_uv).r;
	color.g = center_sample.g;
	color.b = texture(screen_texture, blue_uv).b;

	vec2 texel = SCREEN_PIXEL_SIZE;
	vec3 glow_neighbors = texture(screen_texture, clamp(uv + vec2(texel.x, 0.0), half_texel, vec2(1.0) - half_texel)).rgb;
	glow_neighbors += texture(screen_texture, clamp(uv - vec2(texel.x, 0.0), half_texel, vec2(1.0) - half_texel)).rgb;
	glow_neighbors += texture(screen_texture, clamp(uv + vec2(0.0, texel.y), half_texel, vec2(1.0) - half_texel)).rgb;
	glow_neighbors += texture(screen_texture, clamp(uv - vec2(0.0, texel.y), half_texel, vec2(1.0) - half_texel)).rgb;
	float neighbor_luma = dot(glow_neighbors * 0.25, LUMA_WEIGHTS);
	float current_luma = dot(color, LUMA_WEIGHTS);
	float halo = max(neighbor_luma - 0.68, 0.0);
	color += vec3(halo * phosphor_glow_intensity * 0.5);
	color += color * max(current_luma - 0.58, 0.0) * phosphor_glow_intensity * 0.08;

	float scanline = mod(floor(uv.y / SCREEN_PIXEL_SIZE.y), 2.0);
	color *= 1.0 - scanline * scanline_intensity;
	float vignette = smoothstep(0.3, 1.4, radius_squared);
	color *= 1.0 - vignette * vignette_intensity;
	color *= 1.0 + sin(TIME * 17.0) * flicker_intensity;

	COLOR = vec4(color, center_sample.a);
}
