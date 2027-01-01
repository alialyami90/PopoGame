shader_type canvas_item;
// Everything that happens to the finished picture, in one pass: speed blur, sun shafts, lens flare and the film-stock grade
// (faded colour, warm highlights, cool lifted shadows, grain). "retro" adds PS1-style pixels and dithering.
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform float saturation = 0.78; uniform float contrast = 1.08; uniform vec3 shadows = vec3(0.02, 0.03, 0.035); uniform vec3 highlights = vec3(1.03, 1.0, 0.93);
uniform float grain = 0.030; uniform float vignette = 0.24; uniform float retro = 0.0;
uniform vec2 heading = vec2(0.5, 0.4); uniform float speed = 0.0; uniform vec4 car_box = vec4(0.5, 0.7, 0.3, 0.2);  // where we are driving to; our car, kept sharp
uniform vec3 sun = vec3(0.5, 0.3, 0.0); uniform vec3 sun_tint : source_color = vec3(1.0, 0.8, 0.5); uniform float shafts = 0.0; uniform float hit = 0.0;
uniform bool rich = true;        // false on slow phones: no blur, shafts or flare
float bayer(vec2 p) { ivec2 i = ivec2(mod(p, 4.0)); const int m[16] = int[16](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5); return (float(m[i.y * 4 + i.x]) + 0.5) / 16.0 - 0.5; }
vec3 tap(vec2 uv) { return textureLod(screen, uv, 0.0).rgb; }
void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE; vec2 uv = SCREEN_UV; vec2 res = 240.0 * max(px.x, px.y) / px; vec2 cell = floor(uv * res); vec2 wide = vec2(px.y / px.x, 1.0);
	if (retro > 0.5) { uv = (cell + 0.5) / res; }
	vec2 at = retro > 0.5 ? cell : floor(SCREEN_UV / px); float ign = fract(52.9829189 * fract(dot(at, vec2(0.06711056, 0.00583715))));
	vec3 c = tap(uv);
	if (rich) {
		// speed blur: streams away from the vanishing point, stronger towards the frame edge, never over our own car
		vec2 away = uv - heading; float far = length(away * wide / max(wide.x, 1.0)); vec2 b = (uv - car_box.xy) / car_box.zw; float keep = smoothstep(0.85, 1.35, pow(pow(abs(b.x), 4.0) + pow(abs(b.y), 4.0), 0.25));
		float amt = (speed * smoothstep(0.10, 0.62, far) * keep + hit * 0.5 * smoothstep(0.1, 0.6, far)) * 0.050 * mix(0.35, 1.0, smoothstep(heading.y - 0.22, heading.y + 0.02, uv.y));
		if (amt > 0.001) {
			vec2 st = away * amt / 6.0; vec3 sum = vec3(0.0); 
			for (int i = 0; i < 6; i++) { vec2 q = uv - st * (float(i) + ign); float e = (float(i) - 2.5) * 0.14; sum += tap(q) * vec3(1.0 - e, 1.0, 1.0 + e); }
			c = sum / 6.0;  // the weights split red from blue a little, like a real lens
		}
		if (sun.z > 0.001) {
			vec2 to = sun.xy - uv; vec3 sh = vec3(0.0); vec2 stp = to * 0.9 / 8.0;
			for (int i = 0; i < 8; i++) { vec2 q = uv + stp * (float(i) + ign); vec3 k = tap(q); float l = max(k.r, max(k.g, k.b)); sh += k * smoothstep(0.72, 1.0, l) * (1.0 - float(i) * 0.08) * step(0.0, q.y); }
			float near = smoothstep(1.25, 0.0, length(to * wide / max(wide.x, 1.0))); c += sh / 8.0 * sun_tint * near * shafts * sun.z * (1.0 - c) * 1.2;
			// lens flare, only while the sun itself is really visible on the picture
			float see = smoothstep(0.80, 1.0, dot(tap(clamp(sun.xy, 0.01, 0.99)) + tap(clamp(sun.xy + px * 9.0, 0.01, 0.99)) + tap(clamp(sun.xy - px * 9.0, 0.01, 0.99)), vec3(0.1111))) * sun.z;
			vec2 mid = (sun.xy - 0.5) * wide; vec2 p = (SCREEN_UV - 0.5) * wide; vec3 fl = vec3(0.0);
			fl += vec3(0.9, 0.5, 0.25) * smoothstep(0.050, 0.040, length(p + mid * 0.45)) * 0.10; fl += vec3(0.4, 0.7, 0.6) * smoothstep(0.026, 0.020, length(p + mid * 0.85)) * 0.13;
			fl += vec3(0.8, 0.45, 0.6) * smoothstep(0.10, 0.085, length(p + mid * 1.35)) * 0.06; fl += sun_tint * exp(-abs(p.y - mid.y) * 130.0) * exp(-abs(p.x - mid.x) * 3.2) * 0.35;
			c += fl * see * shafts;
		}
	}
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(vec3(l), c, saturation); c = (c - 0.5) * contrast + 0.5; c = clamp(c, 0.0, 1.0);
	c = c * mix(vec3(1.0), highlights, smoothstep(0.2, 0.9, l)) + shadows * (1.0 - l) * (1.0 - l);
	vec2 q = SCREEN_UV - 0.5; c *= 1.0 - vignette * smoothstep(0.15, 0.75, dot(q, q) * 1.9);
	float n = fract(sin(dot(floor(SCREEN_UV / px) + fract(TIME) * 61.0, vec2(12.9898, 78.233))) * 43758.5453);
	c += (n - 0.5) * grain * (1.2 - l);
	if (retro > 0.5) { c = floor(c * 31.0 + 0.5 + bayer(cell)) / 31.0; }
	COLOR = vec4(c, 1.0);
}
