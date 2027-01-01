shader_type spatial;
// One texture set per car: albedo (sRGB) and mask/roughness/metal. Paint and glass also reflect the road they drive on:
// building fronts at the roadside and the street lamps overhead slide across the body with real speed.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D mrm_tex : hint_default_white, filter_linear_mipmap;
uniform vec3 paint : source_color = vec3(1.0);
uniform float tint = 0.0; uniform float hurt = 0.0;
uniform vec4 pose = vec4(0.0, 0.0, 1.0, 0.0);   // metres along the road, metres across, cos and sin of the road heading
uniform float night = 0.0; uniform float town = 1.0; uniform vec3 wall_col : source_color = vec3(0.4); uniform vec3 lamp_col : source_color = vec3(1.0, 0.66, 0.34);
varying vec3 wpos; varying vec3 rel;
float hash(float n) { return fract(sin(mod(n, 971.0) * 12.9898) * 43758.5453); }
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; rel = wpos - MODEL_MATRIX[3].xyz; }
void fragment() {
	vec3 a = texture(albedo_tex, UV).rgb; vec3 m = texture(mrm_tex, UV).rgb;
	a = mix(a, a * paint * 1.25, m.r * tint); a *= 1.0 - 0.45 * hurt * m.r;
	bool glass = m.g < 0.12; float r = glass ? 0.05 : mix(m.g, m.g * 0.55, m.r); r = clamp(r + hurt * 0.3, 0.05, 1.0);
	vec3 N = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz); vec3 V = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 R = reflect(-V, N); float f = pow(1.0 - clamp(dot(N, V), 0.0, 1.0), 5.0);
	vec3 right = vec3(pose.z, 0.0, pose.w); vec3 fwd = vec3(pose.w, 0.0, -pose.z);
	float rx = dot(R, right); float rs = dot(R, fwd); float x = pose.y + dot(rel, right); float s = pose.x + dot(rel, fwd);
	// building fronts, 18 m beyond either edge of the road
	float side = rx > 0.0 ? 1.0 : -1.0; float t = (rx > 0.0 ? 24.0 - x : x + 40.0) / max(abs(rx), 0.02); float hs = s + rs * t; float hh = rel.y + R.y * t;
	float id = floor(hs / 17.0); float tall = (hash(id + side * 31.0) - 0.25) * 34.0 * town; float soft = 0.6 + t * (0.02 + r * 0.25);
	float gap = smoothstep(0.0, 0.10, fract(hs / 17.0)) * smoothstep(1.0, 0.90, fract(hs / 17.0));
	float cover = smoothstep(-soft, soft, tall - hh) * gap * step(0.0, R.y) * smoothstep(260.0, 90.0, t);
	vec3 refl = wall_col * (0.55 + 0.6 * hash(id + 7.0));
	refl += vec3(1.0, 0.72, 0.38) * night * 1.1 * step(0.62, hash(floor(hs / 2.4) * 3.1 + floor(hh / 3.4) * 17.0)) * smoothstep(0.5, 0.1, r);
	// lamps pass overhead every 48 m
	float tl = 9.0 / max(R.y, 0.03); float lm = abs(x + 7.3 + rx * tl) - 2.95; float ls = (fract((s + rs * tl) / 48.0 + 0.5) - 0.5) * 48.0; float w = 0.55 + tl * r * 0.5;
	float lamp = exp(-(lm * lm + ls * ls * 0.35) / (w * w)) * step(0.03, R.y) * min(1.0, 2.0 / w);
	float k = mix(glass ? 0.16 : 0.06, 1.0, f) * smoothstep(0.75, 0.15, r);
	ALBEDO = a; ROUGHNESS = r; METALLIC = m.b; SPECULAR = (glass ? 0.55 : 0.5) * (1.0 - 0.75 * cover);
	EMISSION = refl * cover * k + lamp_col * lamp * night * (0.25 + 5.0 * k) * smoothstep(0.8, 0.2, r);
}
