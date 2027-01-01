// Shared by everything that stands beside the road: street lamps as cheap per-vertex light.
// gfx.gd moves the eight nearest lamps along with the player.
uniform vec3 lamp_pos[8];
uniform vec3 lamp_col : source_color = vec3(1.0, 0.66, 0.34);
uniform float night = 0.0;
vec3 street_light(vec3 p, vec3 n) {
	if (night < 0.01) { return vec3(0.0); }
	float e = 0.0;
	for (int i = 0; i < 8; i++) {
		vec3 l = lamp_pos[i] - p; float d2 = dot(l, l) + 4.0;
		e += (dot(n, l) / sqrt(d2) * 0.6 + 0.4) * 230.0 / (d2 + 40.0) * smoothstep(3600.0, 900.0, d2);
	}
	return lamp_col * max(e, 0.0) * night;
}
