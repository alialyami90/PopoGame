shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// Headlight haze: a cone that fades with distance and towards its silhouette.
uniform vec3 color : source_color = vec3(1.0, 0.88, 0.66); uniform float power = 0.0;
void fragment() {
	float edge = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 2.2); ALBEDO = color; ALPHA = edge * pow(1.0 - UV.y, 2.0) * smoothstep(0.0, 0.03, UV.y) * power * smoothstep(1.0, 6.0, -VERTEX.z);
}
