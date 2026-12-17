shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform vec4 base_color : source_color = vec4(1.0);
uniform sampler2D surface_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform float texture_strength : hint_range(0.0,1.0) = 0.28;
uniform float world_scale = 1.0;
varying vec3 world_position;
varying vec3 world_normal;
void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	vec3 weights = pow(abs(normalize(world_normal)), vec3(5.0));
	weights /= max(0.001, weights.x+weights.y+weights.z);
	vec3 at = world_position * world_scale;
	vec3 sample_color = texture(surface_texture, at.yz).rgb * weights.x;
	sample_color += texture(surface_texture, at.xz).rgb * weights.y;
	sample_color += texture(surface_texture, at.xy).rgb * weights.z;
	float luminance = dot(sample_color, vec3(0.2126,0.7152,0.0722));
	vec3 variation = mix(vec3(luminance), sample_color, 0.4);
	ALBEDO = base_color.rgb * mix(vec3(1.0), variation * 1.4, texture_strength);
	ROUGHNESS = 0.88;
	SPECULAR = 0.15;
}
