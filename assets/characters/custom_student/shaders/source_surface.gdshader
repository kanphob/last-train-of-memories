shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

uniform vec4 base_color : source_color = vec4(1.0);
uniform bool use_base_texture = false;
uniform sampler2D base_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_makeup_texture = false;
uniform sampler2D makeup_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform float makeup_strength : hint_range(0.0, 1.0) = 1.0;
uniform bool use_normal_texture = false;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float normal_strength : hint_range(0.0, 1.0) = 0.3;
uniform bool use_specular_texture = false;
uniform sampler2D specular_texture : filter_linear_mipmap, repeat_enable;
uniform bool use_gloss_texture = false;
uniform sampler2D gloss_texture : filter_linear_mipmap, repeat_enable;
uniform float surface_roughness : hint_range(0.0, 1.0) = 0.75;
uniform float surface_specular : hint_range(0.0, 1.0) = 0.25;
uniform bool use_hair_colors = false;
uniform vec4 hair_root : source_color = vec4(0.008, 0.008, 0.01, 1.0);
uniform vec4 hair_tip : source_color = vec4(0.03, 0.03, 0.035, 1.0);
uniform float hair_rolloff = 1.0;
uniform float hair_fiber_detail : hint_range(0.0, 1.0) = 0.0;
uniform vec3 lab_hair_sway = vec3(0.0);

void vertex() {
	VERTEX += lab_hair_sway * UV2.y;
}

void fragment() {
	vec4 base = base_color;
	if (use_base_texture) { base *= texture(base_texture, UV); }
	ALBEDO = base.rgb;
	if (use_hair_colors) {
		float t = clamp(UV.y, 0.0, 1.0);
		float blend = hair_rolloff > 1.01 ? (1.0 - pow(1.0 - t, hair_rolloff)) : smoothstep(0.0, 1.0, t);
		ALBEDO = mix(hair_root.rgb, hair_tip.rgb, blend);
		if (hair_fiber_detail > 0.0) {
			float ridge = pow(max(0.0, 1.0 - abs(UV.x - 0.5) * 2.0), 1.4);
			float fibers = 0.5 + 0.5 * sin(UV.x * 24.0 + UV.y * 3.2 + UV2.x * 15.0);
			float strand = mix(0.89, 1.07, UV2.x);
			ALBEDO *= mix(1.0, (0.90 + ridge * 0.12 + fibers * 0.045) * strand, hair_fiber_detail);
		}
	}
	if (use_makeup_texture) {
		vec4 makeup = texture(makeup_texture, UV);
		ALBEDO = mix(ALBEDO, makeup.rgb, makeup.a * makeup_strength);
	}
	ROUGHNESS = surface_roughness;
	if (use_gloss_texture) { ROUGHNESS = clamp(0.93 - texture(gloss_texture, UV).r * 0.58, 0.35, 0.93); }
	SPECULAR = surface_specular;
	if (use_specular_texture) { SPECULAR *= texture(specular_texture, UV).r; }
	if (use_normal_texture) {
		NORMAL_MAP = texture(normal_texture, UV).rgb;
		NORMAL_MAP_DEPTH = normal_strength;
	}
}
