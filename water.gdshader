shader_type spatial;
render_mode cull_disabled, shadows_disabled;

uniform vec3 deep_color : source_color = vec3(0.1, 0.33, 0.45);
uniform vec3 shallow_color : source_color = vec3(0.3, 0.62, 0.64);
uniform vec3 foam_color : source_color = vec3(1.0, 1.0, 1.0);
uniform vec2 island_half = vec2(6.6, 6.6);

varying vec3 world_pos;

float wave(vec2 p, float t) {
	return sin(p.x * 0.55 + t * 1.1) * 0.07
		+ sin(p.y * 0.75 - t * 0.85) * 0.06
		+ sin((p.x + p.y) * 1.4 + t * 1.6) * 0.025;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = wave(world_pos.xz, TIME);
	float e = 0.15;
	float hx = wave(world_pos.xz + vec2(e, 0.0), TIME);
	float hz = wave(world_pos.xz + vec2(0.0, e), TIME);
	VERTEX.y += h;
	NORMAL = normalize(vec3(h - hx, e, h - hz));
}

void fragment() {
	vec2 q = abs(world_pos.xz) - island_half;
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
	float shore = clamp(1.0 - d / 3.5, 0.0, 1.0);
	vec3 col = mix(deep_color, shallow_color, shore * shore);

	// Rings of foam rolling towards the beach.
	float rings = smoothstep(0.86, 1.0, sin(d * 2.6 + TIME * 1.8) * 0.5 + 0.5);
	float foam = rings * smoothstep(2.6, 0.3, d) * 0.45;
	foam += smoothstep(0.45, 0.0, d);


	ALBEDO = mix(col, foam_color, clamp(foam, 0.0, 1.0));
	ROUGHNESS = 0.35;
	SPECULAR = 0.35;
}
