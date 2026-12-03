shader_type canvas_item;

uniform vec4 guard_uv;
uniform vec2 texture_uv_pixel;
uniform vec2 leg_volume = vec2(0.10, 0.07);

void fragment() {
	vec2 local = (UV - guard_uv.xy) / guard_uv.zw;
	// Follow each painted leg from the shorts to the ankle.
	float rear_center = mix(0.36, 0.215, smoothstep(0.58, 0.89, local.y));
	float lead_center = mix(0.56, 0.60, smoothstep(0.58, 0.89, local.y));
	float center = local.x < 0.46 ? rear_center : lead_center;
	float distance_from_leg = local.x - center;
	float thigh = smoothstep(0.57, 0.65, local.y) * (1.0 - smoothstep(0.70, 0.74, local.y));
	float calf = smoothstep(0.74, 0.79, local.y) * (1.0 - smoothstep(0.86, 0.91, local.y));
	float leg_mask = 1.0 - smoothstep(0.068, 0.095, abs(distance_from_leg));
	float stretch = (leg_volume.x * thigh + leg_volume.y * calf) * leg_mask;
	vec2 sample_uv = UV - vec2(guard_uv.z * distance_from_leg * stretch, 0.0);
	sample_uv.x = clamp(sample_uv.x, guard_uv.x + texture_uv_pixel.x * 0.5,
		guard_uv.x + guard_uv.z - texture_uv_pixel.x * 0.5);
	COLOR = texture(TEXTURE, sample_uv);
}
