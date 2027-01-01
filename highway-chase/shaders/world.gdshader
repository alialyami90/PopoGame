shader_type spatial;
// Walls, ground, buildings and roadside metal. Streaks along the road with speed, lit by the street lamps at night.
#include "street.gdshaderinc"
uniform sampler2D tex : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lit_tex : source_color, hint_default_black, filter_linear_mipmap, repeat_enable;
uniform sampler2D glass_tex : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform float rough = 0.9; uniform float metal = 0.0; uniform float spec = 0.35;
uniform float lit = 0.0;            // window lights
uniform vec2 along = vec2(0.0);     // texture distance per metre of road, for motion streaks
uniform float streak = 0.0;         // metres travelled while the "shutter" is open
uniform float detail = 0.0;         // finer second layer, for the ground
varying vec3 street;
void vertex() {
	street = street_light((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, normalize(mat3(MODEL_MATRIX) * NORMAL));
}
void fragment() {
	vec3 a;
	if (streak > 0.05 && along != vec2(0.0)) {
		float j = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) - 0.5; vec2 st = along * streak * 0.25; a = vec3(0.0);
		for (int i = 0; i < 4; i++) { a += texture(tex, UV + st * (float(i) - 1.5 + j)).rgb; }
		a *= 0.25;
	} else { a = texture(tex, UV).rgb; }
	if (detail > 0.0) {
		float near = detail * smoothstep(90.0, 8.0, -VERTEX.z);
		a *= mix(1.0, texture(tex, UV * 7.3).g * 4.2, near); a *= 0.55 + texture(tex, UV * 0.13).g * 1.3;
	}
	a *= COLOR.rgb; float g = texture(glass_tex, UV).r;
	ALBEDO = mix(a, a * 0.55, g); ROUGHNESS = mix(rough, 0.08, g); METALLIC = mix(metal, 0.25, g); SPECULAR = mix(spec, 0.75, g);
	EMISSION = a * street + texture(lit_tex, UV).rgb * lit;
}
