shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

uniform vec4 base_color : source_color = vec4(1.0);
uniform sampler2D base_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_base_texture = false;
// Optional UV-aligned cosmetics. Disabled by default for all existing materials.
uniform bool use_makeup_texture = false;
uniform sampler2D makeup_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform float makeup_strength : hint_range(0.0, 1.0) = 1.0;
uniform bool double_sided = false;
uniform float alpha_cutoff : hint_range(0.0, 1.0) = 0.0;
uniform vec4 shadow_tint : source_color = vec4(0.65, 0.68, 0.76, 1.0);
uniform float shade_threshold : hint_range(0.0, 1.0) = 0.45;
uniform float shade_softness : hint_range(0.01, 0.5) = 0.18;
uniform float shadow_floor : hint_range(0.0, 1.0) = 0.35;
uniform float roughness : hint_range(0.0, 1.0) = 0.8;
uniform float highlight_strength : hint_range(0.0, 1.0) = 0.12;
uniform float highlight_power : hint_range(2.0, 128.0) = 32.0;

void fragment() {
	ALBEDO = base_color.rgb;
	if (!double_sided && !FRONT_FACING) { discard; }
	if (use_base_texture) {
		vec4 texel = texture(base_texture, UV);
		if (texel.a * base_color.a < alpha_cutoff) { discard; }
		ALBEDO *= texel.rgb;
	}
	if (use_makeup_texture) {
		vec4 makeup = texture(makeup_texture, UV);
		ALBEDO = mix(ALBEDO, makeup.rgb, makeup.a * makeup_strength);
	}
	ROUGHNESS = roughness;
}

void light() {
	float ndl = max(dot(NORMAL, LIGHT), 0.0);
	float band = smoothstep(shade_threshold - shade_softness, shade_threshold + shade_softness, ndl);
	vec3 shade = mix(shadow_tint.rgb * shadow_floor, vec3(1.0), band);
	DIFFUSE_LIGHT += shade * ALBEDO * LIGHT_COLOR * ATTENUATION / PI;
	vec3 half_vector = normalize(LIGHT + VIEW);
	float shine = pow(max(dot(NORMAL, half_vector), 0.0), highlight_power);
	SPECULAR_LIGHT += shine * highlight_strength * LIGHT_COLOR * ATTENUATION * ndl;
}
