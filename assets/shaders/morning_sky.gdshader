shader_type sky;

uniform vec3 zenith_color : source_color = vec3(0.40, 0.67, 0.89);
uniform vec3 horizon_color : source_color = vec3(0.85, 0.93, 0.98);
uniform vec3 cloud_color : source_color = vec3(1.0, 0.97, 0.92);
uniform float cloud_speed : hint_range(0.0, 0.05) = 0.008;
uniform float cloud_cover : hint_range(0.0, 1.0) = 0.55;
uniform vec2 wind_direction = vec2(0.8, 0.25);

float hash(vec2 p) {
	// Polynomial hash avoids sin/large-multiplier precision seams on D3D12.
	vec3 p3 = fract(vec3(p.x, p.y, p.x) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	vec2 blend = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), blend.x),
		mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0)), blend.x), blend.y);
}

void sky() {
	float height = clamp(EYEDIR.y, 0.0, 1.0);
	vec3 sky_color = mix(horizon_color, zenith_color, pow(height, 0.45));
	if (AT_CUBEMAP_PASS) {
		// Keep radiance filtering cheap; cloud motion does not drive ambient light.
		COLOR = sky_color;
	} else {
		vec2 p = EYEDIR.xz / max(EYEDIR.y + 0.25, 0.25) * 2.4 + wind_direction * TIME * cloud_speed;
		float shape = noise(p) * 0.58 + noise(p * 2.1 + 7.3) * 0.28 + noise(p * 4.3) * 0.14;
		float cloud = smoothstep(cloud_cover - 0.12, cloud_cover + 0.13, shape);
		cloud *= smoothstep(0.02, 0.2, height) * 0.88;
		COLOR = mix(sky_color, cloud_color, cloud);
		if (LIGHT0_ENABLED) {
			float sun = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0);
			COLOR += vec3(1.0, 0.85, 0.65) * pow(sun, 180.0) * 0.12;
		}
	}
}
