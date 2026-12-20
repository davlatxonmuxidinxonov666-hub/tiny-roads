shader_type spatial;
// Kenney building texture, made lighter (cream walls) and greyed out while the
// house is not connected to the main house.

uniform sampler2D tex : source_color;
uniform float lighten = 0.55;
uniform float grey = 0.0;
uniform vec3 cream : source_color = vec3(0.98, 0.95, 0.88);

void fragment() {
	vec3 c = texture(tex, UV).rgb;
	c = mix(c, cream, lighten);
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(c, vec3(l * 0.72), grey);
	ALBEDO = c;
	ROUGHNESS = 0.9;
}
