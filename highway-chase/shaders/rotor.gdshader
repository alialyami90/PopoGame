shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// Motion-blurred rotor disc: faint streaks sweeping round, darkest at the tips.
uniform vec3 tint : source_color = vec3(0.10, 0.10, 0.10);
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x) / 6.28318;
	float streak = pow(0.5 + 0.5 * cos((a * 4.0 - TIME * 2.3) * 6.28318), 3.0);
	float tip = smoothstep(0.90, 0.97, r) * 0.22;
	ALBEDO = tint;
	ALPHA = (0.10 + 0.20 * streak + tip) * smoothstep(0.05, 0.2, r) * (1.0 - smoothstep(0.985, 1.0, r));
}
