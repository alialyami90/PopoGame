shader_type spatial;
// One texture set per car: albedo (sRGB) and mask/roughness/metal.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D mrm_tex : hint_default_white, filter_linear_mipmap;
uniform vec3 paint : source_color = vec3(1.0);
uniform float tint = 0.0;
uniform float hurt = 0.0;
void fragment() {
	vec3 a = texture(albedo_tex, UV).rgb;
	vec3 m = texture(mrm_tex, UV).rgb;
	a = mix(a, a * paint * 1.25, m.r * tint);
	a *= 1.0 - 0.45 * hurt * m.r;
	ALBEDO = a;
	ROUGHNESS = clamp(m.g + hurt * 0.3, 0.05, 1.0);
	METALLIC = m.b;
	SPECULAR = m.g < 0.12 ? 0.2 : 0.5;
}
