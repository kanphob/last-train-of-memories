shader_type spatial;
render_mode blend_mix, depth_prepass_alpha, diffuse_burley, specular_schlick_ggx, cull_disabled;

uniform vec4 base_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform bool use_base_texture = false;
uniform sampler2D base_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_alpha_texture = false;
uniform sampler2D alpha_texture : filter_linear_mipmap, repeat_enable;
uniform vec4 alpha_channel = vec4(1.0, 0.0, 0.0, 0.0);
uniform float alpha_bias : hint_range(-1.0, 1.0) = 0.0;
uniform float opacity_limit : hint_range(0.0, 1.0) = 0.9;
uniform bool use_normal_texture = false;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float normal_strength : hint_range(0.0, 1.0) = 0.3;
uniform float surface_roughness : hint_range(0.0, 1.0) = 0.8;
uniform float surface_specular : hint_range(0.0, 1.0) = 0.15;

void fragment() {
	vec4 base = base_color;
	if (use_base_texture) { base *= texture(base_texture, UV); }
	ALBEDO = base.rgb;
	float coverage = base.a;
	if (use_alpha_texture) { coverage *= dot(texture(alpha_texture, UV), alpha_channel); }
	ALPHA = clamp(coverage + alpha_bias, 0.0, opacity_limit);
	ROUGHNESS = surface_roughness;
	SPECULAR = surface_specular;
	if (use_normal_texture) {
		NORMAL_MAP = texture(normal_texture, UV).rgb;
		NORMAL_MAP_DEPTH = normal_strength;
	}
}
