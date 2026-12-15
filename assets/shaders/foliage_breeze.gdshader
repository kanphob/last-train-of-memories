shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 base_color : source_color = vec4(0.9, 0.7, 0.8, 1.0);
uniform float breeze_strength : hint_range(0.0, 0.08) = 0.018;
uniform float breeze_speed : hint_range(0.0, 3.0) = 0.8;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float phase = TIME * breeze_speed + dot(origin.xz, vec2(0.23, 0.31));
	float top_weight = smoothstep(-0.5, 0.5, VERTEX.y);
	VERTEX.x += sin(phase) * breeze_strength * top_weight;
	VERTEX.z += sin(phase * 0.73 + 1.2) * breeze_strength * 0.6 * top_weight;
}

void fragment() {
	ALBEDO = base_color.rgb;
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
}
