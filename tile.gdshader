shader_type spatial;
render_mode specular_disabled;
// One draw call per tile: the grass, the road, curbs and dashes are all painted here.
// Vertices with COLOR.a = 0 are the top of the tile; the rest use their own colour.

uniform vec4 arms = vec4(0.0);          // road to north, east, south, west
uniform float lit = 0.0;                // 0 = not connected, 1 = connected to the main house
uniform float plaza = 0.0;              // 1 = main house tile
uniform vec3 grass : source_color = vec3(0.5, 0.77, 0.33);
uniform vec3 road_dry : source_color = vec3(0.43, 0.47, 0.56);
uniform vec3 road_lit : source_color = vec3(1.0, 0.74, 0.24);
uniform vec3 curb_dry : source_color = vec3(0.86, 0.88, 0.9);
uniform vec3 curb_lit : source_color = vec3(1.0, 0.96, 0.82);

varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

float seg(vec2 p, vec2 dir, float on) {
	return length(p - dir * clamp(dot(p, dir), 0.0, 1.2)) + (1.0 - on) * 9.0;
}

// 1 on a dash of the centre line of one arm.
float dash(vec2 p, vec2 dir, float on, float from) {
	float along = dot(p, dir);
	float side = abs(dot(p, vec2(-dir.y, dir.x)));
	return on * step(from, along) * step(abs(fract(along * 2.0) - 0.5), 0.27) * (1.0 - smoothstep(0.025, 0.04, side));
}

void fragment() {
	vec3 col = COLOR.rgb;
	if (COLOR.a < 0.5) {
		vec2 p = lp.xz;
		float n = arms.x + arms.y + arms.z + arms.w;
		bool bend = n > 1.5 && n < 2.5 && arms.x * arms.z + arms.y * arms.w < 0.5;
		float d;
		float line = 0.0;
		if (bend) {
			vec2 q = p - vec2(arms.y - arms.w, arms.z - arms.x);
			d = abs(length(q) - 1.0);
			float s = atan(abs(q.y), abs(q.x)) / 0.5236;
			line = step(abs(fract(s) - 0.5), 0.27) * (1.0 - smoothstep(0.025, 0.04, d));
		} else {
			d = min(min(seg(p, vec2(0.0, -1.0), arms.x), seg(p, vec2(1.0, 0.0), arms.y)),
				min(seg(p, vec2(0.0, 1.0), arms.z), seg(p, vec2(-1.0, 0.0), arms.w)));
			float from = (n > 1.5 && n < 2.5) ? 0.0 : 0.5;
			line = dash(p, vec2(0.0, -1.0), arms.x, from) + dash(p, vec2(1.0, 0.0), arms.y, from)
				+ dash(p, vec2(0.0, 1.0), arms.z, from) + dash(p, vec2(-1.0, 0.0), arms.w, from);
		}
		float aa = max(fwidth(d), 0.004);
		vec2 e = abs(p);
		col = grass * (1.0 - 0.1 * smoothstep(0.955, 0.985, max(e.x, e.y)));
		col = mix(col, road_lit, lit * 0.35 * smoothstep(0.78, 0.44, d));
		if (plaza > 0.5) {
			float r = length(p);
			float ra = max(fwidth(r), 0.004);
			col = mix(col, road_lit, 1.0 - smoothstep(0.93 - ra, 0.93 + ra, r));
			col = mix(col, vec3(0.93, 0.82, 0.6), 1.0 - smoothstep(0.85 - ra, 0.85 + ra, r));
		}
		vec3 curb = mix(curb_dry, curb_lit, lit);
		vec3 road = mix(road_dry, road_lit, lit);
		col = mix(col, curb, 1.0 - smoothstep(0.43 - aa, 0.43 + aa, d));
		col = mix(col, road, 1.0 - smoothstep(0.365 - aa, 0.365 + aa, d));
		col = mix(col, vec3(1.0, 0.99, 0.95), clamp(line, 0.0, 1.0) * 0.9);
	}
	ALBEDO = col;
	ROUGHNESS = 1.0;
}
