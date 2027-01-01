shader_type sky;
// Hazy gradient sky with a soft sun, thin cloud and a distant city painted on the horizon.
uniform vec3 top : source_color; uniform vec3 mid : source_color; uniform vec3 horizon : source_color;
uniform vec3 sun_color : source_color; uniform vec3 sun_dir; uniform float sun_size = 0.9994; uniform float sun_glow = 0.5;
uniform vec3 cloud_color : source_color; uniform float cloud_amount = 0.5;
uniform vec3 city_near : source_color; uniform vec3 city_far : source_color; uniform float city_lights = 0.0; uniform float stars = 0.0;
uniform sampler2D skyline : repeat_enable, filter_linear; uniform sampler2D clouds : repeat_enable, filter_linear;
void sky() {
	vec3 d = EYEDIR; float e = max(d.y, 0.0);
	vec3 c = mix(horizon, mid, smoothstep(0.0, 0.22, e)); c = mix(c, top, smoothstep(0.15, 0.75, e));
	float sd = max(dot(d, sun_dir), 0.0);
	vec2 cuv = d.xz / (e + 0.16) * 0.11;
	float cl = texture(clouds, cuv).r * smoothstep(0.02, 0.2, e) * cloud_amount;
	c = mix(c, cloud_color + sun_color * pow(sd, 8.0) * 0.35, cl);
	if (stars > 0.0) { vec3 q = floor(d * 190.0); float h = fract(sin(dot(q, vec3(12.99, 78.23, 37.72))) * 43758.5); c += step(0.9986, h) * stars * smoothstep(0.1, 0.5, e); }
	c += sun_color * (pow(sd, 6.0) * 0.22 + pow(sd, 48.0) * 0.45) * sun_glow;
	c += sun_color * smoothstep(sun_size, sun_size + 0.0003, sd) * 2.2 * step(0.001, sun_glow);
	float az = atan(d.x, -d.z) / TAU + 0.5;
	vec2 suv = vec2(az, 1.0 - clamp(d.y / 0.19, 0.0, 1.0)); vec3 s = textureLod(skyline, suv, 0.0).rgb;
	if (d.y > 0.0 && d.y < 0.188) {
		float lift = smoothstep(0.0, 0.10, d.y);
		c = mix(c, mix(horizon, city_far, 0.35 + 0.65 * lift), s.g);
		c = mix(c, mix(horizon, city_near, 0.30 + 0.70 * lift), s.r);
		c += vec3(1.0, 0.68, 0.34) * s.b * city_lights;
	}
	COLOR = c;
}
