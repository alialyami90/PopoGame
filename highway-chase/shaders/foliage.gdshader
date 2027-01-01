shader_type spatial;
render_mode cull_disabled;
// Palms, shrubs and grass: cut-out leaves that sway and let the sun through.
#include "street.gdshaderinc"
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform float sway = 0.1; uniform float tip_u = 0.0;  // which end of the texture is free to move: 1 = along U, 0 = towards the top
uniform vec3 through : source_color = vec3(0.35, 0.36, 0.10);
varying vec3 street;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; float w = mix(1.0 - UV.y, UV.x, tip_u); w *= w * sway;
	float a = TIME * 1.7 + o.x * 0.31 + o.z * 0.23; vec3 p = VERTEX;
	p += vec3(sin(a + p.y), 0.35 * sin(a * 1.9 + p.x * 2.0), cos(a * 0.83 + p.z)) * w; VERTEX = p;
	street = street_light((MODEL_MATRIX * vec4(p, 1.0)).xyz, vec3(0.0, 1.0, 0.0));
}
void fragment() {
	vec4 t = texture(tex, UV); ALBEDO = t.rgb * COLOR.rgb; ALPHA = t.a; ALPHA_SCISSOR_THRESHOLD = 0.42;
	ROUGHNESS = 0.7; SPECULAR = 0.25; BACKLIGHT = through; EMISSION = ALBEDO * street * 0.8;
}
