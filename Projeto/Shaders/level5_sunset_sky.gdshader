shader_type canvas_item;

uniform vec3 sky_key : source_color = vec3(0.462745, 0.725490, 0.890196);
uniform vec3 sky_top : source_color = vec3(0.24, 0.15, 0.30);
uniform vec3 sky_upper : source_color = vec3(0.48, 0.20, 0.36);
uniform vec3 sky_middle : source_color = vec3(0.78, 0.28, 0.45);
uniform vec3 sky_horizon : source_color = vec3(1.0, 0.43, 0.31);

void fragment() {
	vec4 source = texture(TEXTURE, UV);
	float y = UV.y;
	vec3 gradient;

	if (y < 0.18) {
		gradient = mix(sky_top, sky_upper, smoothstep(0.0, 0.18, y));
	} else if (y < 0.34) {
		gradient = mix(sky_upper, sky_middle, smoothstep(0.18, 0.34, y));
	} else {
		gradient = mix(sky_middle, sky_horizon, smoothstep(0.34, 0.48, y));
	}

	float sky_weight = 1.0 - smoothstep(0.02, 0.12, distance(source.rgb, sky_key));
	vec3 warm_clouds = source.rgb * vec3(1.02, 0.97, 0.96);
	COLOR = vec4(mix(warm_clouds, gradient, sky_weight), source.a);
}
