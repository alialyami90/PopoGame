shader_type canvas_item;
// Film-stock grade: faded colour, warm highlights, cool lifted shadows, grain. "retro" adds PS1-style pixels and dithering.
uniform sampler2D screen : hint_screen_texture, filter_nearest, repeat_disable;
uniform float saturation = 0.78; uniform float contrast = 1.08; uniform vec3 shadows = vec3(0.02, 0.03, 0.035); uniform vec3 highlights = vec3(1.03, 1.0, 0.93);
uniform float grain = 0.035; uniform float vignette = 0.28; uniform float retro = 0.0;
float bayer(vec2 p) { ivec2 i = ivec2(mod(p, 4.0)); const int m[16] = int[16](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5); return (float(m[i.y * 4 + i.x]) + 0.5) / 16.0 - 0.5; }
void fragment() {
	vec2 uv = SCREEN_UV; vec2 res = 240.0 * max(SCREEN_PIXEL_SIZE.x, SCREEN_PIXEL_SIZE.y) / SCREEN_PIXEL_SIZE; vec2 cell = floor(uv * res);
	if (retro > 0.5) { uv = (cell + 0.5) / res; }
	vec3 c = textureLod(screen, uv, 0.0).rgb;
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(vec3(l), c, saturation); c = (c - 0.5) * contrast + 0.5; c = clamp(c, 0.0, 1.0);
	c = c * mix(vec3(1.0), highlights, smoothstep(0.2, 0.9, l)) + shadows * (1.0 - l) * (1.0 - l);
	vec2 q = SCREEN_UV - 0.5; c *= 1.0 - vignette * smoothstep(0.15, 0.75, dot(q, q) * 1.9);
	float n = fract(sin(dot(floor(SCREEN_UV / SCREEN_PIXEL_SIZE) + fract(TIME) * 61.0, vec2(12.9898, 78.233))) * 43758.5453);
	c += (n - 0.5) * grain;
	if (retro > 0.5) { c = floor(c * 31.0 + 0.5 + bayer(cell)) / 31.0; }
	COLOR = vec4(c, 1.0);
}
