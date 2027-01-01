shader_type spatial;
render_mode unshaded, skip_vertex_transform, cull_disabled, depth_draw_never, shadows_disabled, blend_add;
// Sparks and wind streaks: thin quads stretched along their own flight, always turned to the camera.
uniform float gain = 1.0;
varying vec4 tone;
void vertex() {
	vec3 c = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz; vec3 dir = (VIEW_MATRIX * vec4(MODEL_MATRIX[1].xyz, 0.0)).xyz;
	vec3 side = normalize(cross(dir, c) + vec3(0.00001)); VERTEX = c + dir * VERTEX.y + side * VERTEX.x * length(MODEL_MATRIX[0].xyz); tone = COLOR;
}
void fragment() {
	vec2 q = abs(UV - 0.5) * 2.0; float a = (1.0 - q.x * q.x) * (1.0 - q.y) * tone.a; ALBEDO = tone.rgb * gain; ALPHA = a;
}
