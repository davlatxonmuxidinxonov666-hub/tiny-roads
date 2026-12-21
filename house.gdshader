shader_type spatial;
render_mode specular_disabled;
// Vertex-coloured house in one mesh; greyed out while not connected to the main house.

uniform float grey = 0.0;

void fragment() {
	vec3 c = COLOR.rgb;
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	ALBEDO = mix(c, vec3(0.92, 0.97, 1.06) * (l * 0.4 + 0.3), grey);
	ROUGHNESS = 1.0;
}
