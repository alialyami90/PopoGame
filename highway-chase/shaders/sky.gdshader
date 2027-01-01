shader_type sky;
// Hazy gradient sky, soft sun or moon, lit cloud layers, stars and a distant city on the horizon. Nothing here moves, so
// the reflections it feeds are only worked out once per look.
uniform vec3 top : source_color; uniform vec3 mid : source_color; uniform vec3 horizon : source_color; uniform vec3 ground : source_color;
uniform vec3 sun_color : source_color; uniform vec3 sun_dir; uniform float sun_size = 0.9994; uniform float sun_glow = 0.5; uniform float sun_power = 6.0;
uniform vec3 cloud_color : source_color; uniform vec3 cloud_shade : source_color; uniform float cloud_amount = 0.5;
uniform vec3 city_near : source_color; uniform vec3 city_far : source_color; uniform float city_lights = 0.0; uniform float stars = 0.0;
uniform sampler2D skyline : repeat_enable, filter_linear; uniform sampler2D clouds : repeat_enable, filter_linear_mipmap;
float cover(vec2 p) { p = mat2(vec2(0.5, 0.866), vec2(-0.866, 0.5)) * p; vec2 q = p + (textureLod(clouds, p * 0.37, 0.0).r - 0.5) * 0.09; return textureLod(clouds, q, 0.0).r * 0.75 + textureLod(clouds, q * 3.1 + 0.3, 0.0).r * 0.32 * textureLod(clouds, q, 1.0).r; }
void sky() {
	vec3 d = EYEDIR; float e = max(d.y, 0.0);
	vec3 c = mix(horizon, mid, smoothstep(0.0, 0.20, e)); c = mix(c, top, smoothstep(0.12, 0.70, e));
	float sd = max(dot(d, sun_dir), 0.0);
	c += sun_color * (pow(sd, 5.0) * 0.10 + pow(sd, 40.0) * 0.20 + pow(sd, 400.0) * 0.6) * sun_glow;
	if (stars > 0.0 && !AT_CUBEMAP_PASS) {
		vec2 p = d.xz / (d.y + 0.35) * 46.0; vec2 id = floor(p); float h = fract(sin(dot(id, vec2(12.99, 78.23))) * 43758.5); vec2 o = vec2(fract(h * 91.7), fract(h * 517.3)) * 0.6 + 0.2;
		c += vec3(0.85, 0.92, 1.0) * smoothstep(0.10, 0.0, length(fract(p) - o)) * step(0.80, h) * (0.2 + 1.3 * fract(h * 37.0)) * stars * smoothstep(0.06, 0.4, e);
	}
	c += sun_color * smoothstep(sun_size, sun_size + 0.00025, sd) * sun_power;
	if (d.y > 0.0) {
		vec2 uv = d.xz / (e + 0.14) * 0.085; float fade = smoothstep(0.015, 0.16, e) * cloud_amount; float n = cover(uv);
		float toward = n - cover(uv + normalize(sun_dir.xz + 0.0001) * 0.016); float den = smoothstep(0.10, 0.75, n);
		vec3 cc = mix(cloud_shade, cloud_color, clamp(0.55 + toward * 2.6, 0.0, 1.0)); cc += sun_color * pow(sd, 10.0) * (1.0 - den * 0.7) * 0.45 * sun_glow;
		c = mix(c, cc, den * fade);
	}
	float az = atan(d.x, -d.z) / TAU + 0.5;
	vec2 suv = vec2(az, 1.0 - clamp(d.y / 0.19, 0.0, 1.0)); vec3 s = textureLod(skyline, suv, 0.0).rgb;
	if (d.y > 0.0 && d.y < 0.188) {
		float lift = smoothstep(0.0, 0.10, d.y); vec3 haze = horizon + sun_color * pow(sd, 5.0) * 0.10 * sun_glow;
		c = mix(c, mix(haze, city_far, 0.35 + 0.65 * lift), s.g); c = mix(c, mix(haze, city_near, 0.30 + 0.70 * lift), s.r);
		c += vec3(1.0, 0.68, 0.34) * s.b * city_lights;
	}
	c = mix(c, ground, smoothstep(0.0, -0.06, d.y));
	COLOR = c;
}
