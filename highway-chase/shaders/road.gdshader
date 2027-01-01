shader_type spatial;
// The tarmac. Works in road coordinates: metres along (s) and metres out from the median (m), both taken from the UVs.
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float streak = 0.0;      // metres travelled while the "shutter" is open
uniform float wet = 0.0; uniform float gloss = 0.0; uniform float mirage = 0.0; uniform vec3 mirage_col : source_color = vec3(0.8);
uniform float night = 0.0; uniform vec3 lamp_col : source_color = vec3(1.0, 0.66, 0.34);
uniform float town = 1.0;
uniform vec3 spot_pos[6]; uniform vec3 spot_col[6];  // tail lights and police lights near the player
varying vec3 wpos; varying vec3 wt; varying vec3 wf;
const float LAMP_H = 10.0; const float LAMP_M = 2.95; const float GAP = 48.0;
float hash(float n) { return fract(sin(mod(n, 971.0) * 12.9898) * 43758.5453); }
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wt = mat3(MODEL_MATRIX) * TANGENT; wf = mat3(MODEL_MATRIX) * BINORMAL;
}
void fragment() {
	float s = -UV.y * 24.0; float m = UV.x * 15.5 + 0.4; float far = -VERTEX.z;
	float ign = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	vec3 a = vec3(0.0); float st = streak / 24.0 * 0.25;
	if (streak > 0.05) { for (int i = 0; i < 4; i++) { a += texture(tex, UV + vec2(0.0, st * (float(i) - 2.0 + ign))).rgb; } a *= 0.25; }
	else { a = texture(tex, UV).rgb; }
	vec4 d = texture(detail, UV); vec2 broad = texture(detail, UV * vec2(1.0, 0.31) + vec2(0.0, 0.37)).ba;
	a *= tint; a *= 0.93 + 0.14 * broad.x;
	float w = clamp(smoothstep(0.15, 1.15, d.a * 0.6 + broad.y * 0.75) * 0.70 + 0.30, 0.0, 1.0) * wet;
	float near = smoothstep(70.0, 6.0, far); vec2 bump = (d.rg - 0.5) * 2.0 * near * mix(0.32, 0.07, w);
	vec3 T = normalize(wt); vec3 F = normalize(wf); vec3 N = normalize(vec3(0.0, 1.0, 0.0) - T * bump.x + F * bump.y);
	vec3 V = normalize((INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz - wpos); float nv = max(dot(N, V), 0.0);
	float r = mix(d.b, mix(d.b * 0.60, 0.17, smoothstep(0.10, 1.0, w)), w); r = mix(r, r * 0.72, gloss);
	float fres = 0.03 + 0.97 * pow(1.0 - nv, 5.0); vec3 glow = vec3(0.0); a *= 1.0 - 0.35 * w;
	if (night > 0.01) {
		// pools of light under every lamp pair, for the whole length of the road
		float ds = (fract(s / GAP + 0.5) - 0.5) * GAP; float q = m - LAMP_M; float q2 = m + LAMP_M; float e = 0.0;
		float i1 = 100.0 / (q * q + ds * ds + 100.0); float i2 = 100.0 / (q2 * q2 + ds * ds + 100.0); e = i1 * i1 + i2 * i2 * 0.6; 
		glow += a * lamp_col * e * 2.1 * night;
		// and their reflection, smeared towards the viewer by the wet surface
		vec3 R = reflect(-V, N); float ry = max(R.y, 0.015); float t = LAMP_H / ry; float hm = abs(m + dot(R, T) * t) - LAMP_M; float hs = s + dot(R, F) * t; float hd = (fract(hs / GAP + 0.5) - 0.5) * GAP;
		float al = r * r; float ww = 0.40 + t * al * 0.45; float wl = 1.5 + t * al * 7.0; float sp = exp(-hm * hm / (ww * ww) - hd * hd / (wl * wl)) * min(1.0, 9.0 / (ww * wl) + 0.006);
		glow += lamp_col * sp * (fres * 9.0 + 0.10) * (0.08 + w) * smoothstep(420.0, 120.0, far) * night;
		// lit shop fronts and windows beyond the shoulder, drawn out into long streaks
		float ro = dot(R, T); if (ro > 0.01) {
			float tb = (30.0 - m) / ro; float hb = s + dot(R, F) * tb; float id = floor(hb / 3.0); float fb = fract(hb / 3.0); float hh = R.y * tb;
			float on = step(0.60, hash(id)) * smoothstep(0.0, 0.3, fb) * smoothstep(1.0, 0.7, fb) * smoothstep(16.0, 3.0, hh) * town * smoothstep(300.0, 60.0, tb);
			glow += mix(vec3(1.0, 0.55, 0.2), mix(vec3(0.2, 0.8, 0.75), vec3(1.0, 0.25, 0.3), hash(id + 3.0)), step(0.8, hash(id + 9.0))) * on * fres * (0.1 + w) * 1.6 * night;
		}
		// lane reflectors wink back in the headlights
		float x = m - 7.3; float e1 = min(abs(x - 1.85), abs(x + 1.85)); float es = abs(fract(s / 12.0 + 0.36) - 0.5) * 12.0; float fx = max(fwidth(m), 0.05); float fs = max(fwidth(s), 0.06);
		glow += vec3(1.0, 0.86, 0.6) * smoothstep(fx * 1.6, 0.0, e1) * smoothstep(fs * 1.6, 0.0, es) * smoothstep(6.0, 16.0, far) * smoothstep(110.0, 30.0, far) * 2.2 * night;
	}
	for (int i = 0; i < 6; i++) {
		vec3 L = spot_pos[i] - wpos; float d2 = dot(L, L); if (d2 > 900.0) { continue; }
		vec3 l = L / sqrt(d2); float nh = max(dot(N, normalize(l + V)), 0.0); float p = 2.0 / (r * r * r * r + 0.0004);
		glow += spot_col[i] * (a * max(l.y, 0.0) * 2.6 / (1.0 + d2) + pow(nh, min(p, 900.0)) * (fres + 0.05) * (0.1 + w) * 2.5 / (1.0 + d2 * 0.05)) * smoothstep(900.0, 300.0, d2);
	}
	if (mirage > 0.0) {  // hot road: the far tarmac mirrors the sky in thin, broken strips
		float g = smoothstep(0.050, 0.016, V.y + (d.a - 0.5) * 0.010) * smoothstep(0.25, 0.7, texture(detail, vec2(0.3, s / 210.0)).a) * mirage;
		a *= 1.0 - g * 0.8; glow += mirage_col * g * 0.55;
	}
	ALBEDO = a; ROUGHNESS = r; SPECULAR = 0.45; EMISSION = glow;
	NORMAL = normalize((VIEW_MATRIX * vec4(N, 0.0)).xyz);
}
