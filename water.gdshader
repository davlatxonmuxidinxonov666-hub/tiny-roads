shader_type spatial;
render_mode unshaded, shadows_disabled;
// Calm toon sea: turquoise shallows, a foam line at the beach, soft moving ripples.

uniform vec3 deep_color : source_color = vec3(0.09, 0.47, 0.68);
uniform vec3 mid_color : source_color = vec3(0.17, 0.65, 0.78);
uniform vec3 shallow_color : source_color = vec3(0.5, 0.88, 0.85);
uniform vec3 foam_color : source_color = vec3(1.0, 1.0, 1.0);
uniform vec2 island_half = vec2(6.6, 6.6);
uniform float corner = 1.1;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	vec2 q = abs(p) - island_half + corner;
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - corner;
	d += sin(p.x * 1.3 + TIME * 0.9) * 0.06 + sin(p.y * 1.1 - TIME * 0.7) * 0.06;
	vec3 col = mix(shallow_color, mid_color, smoothstep(0.2, 2.2, d));
	col = mix(col, deep_color, smoothstep(1.8, 7.0, d));

	float r = sin(p.x * 0.9 + sin(p.y * 0.7 + TIME * 0.35) * 1.6)
		+ sin(p.y * 1.7 - TIME * 0.5 + sin(p.x * 0.6) * 1.8);
	col += vec3(0.05, 0.08, 0.08) * smoothstep(1.55, 1.9, r);

	float ring = 0.75 + sin(TIME * 0.8) * 0.15;
	float foam = 1.0 - smoothstep(0.14, 0.2, d);
	foam += (1.0 - smoothstep(0.03, 0.08, abs(d - ring))) * 0.45;
	ALBEDO = mix(col, foam_color, clamp(foam, 0.0, 1.0));
}
