shader_type spatial;
render_mode unshaded, skip_vertex_transform, cull_disabled, depth_draw_never, shadows_disabled;
// Smoke and dust. Each sprite carries a fake rounded surface, so the sun, sky and police lights shape it like real smoke.
uniform sampler2D atlas : filter_linear_mipmap, repeat_disable;
uniform vec3 sun_dir; uniform vec3 sun_col : source_color; uniform vec3 sky_col : source_color; uniform vec3 flash_pos; uniform vec3 flash_col : source_color; uniform float flash = 0.0;
varying vec4 tone; varying vec2 rot; varying vec3 flashed; varying float ground; varying vec3 sun_v; varying vec3 sun_c;
void vertex() {
	// INSTANCE_CUSTOM: x = spin, y = atlas cell, z = road height below
	vec3 c = MODEL_MATRIX[3].xyz; float size = length(MODEL_MATRIX[0].xyz); rot = vec2(cos(INSTANCE_CUSTOM.x), sin(INSTANCE_CUSTOM.x));
	vec2 q = mat2(rot, vec2(-rot.y, rot.x)) * VERTEX.xy; vec3 v = (VIEW_MATRIX * vec4(c, 1.0)).xyz; v.xy += q * size; VERTEX = v;
	tone = COLOR; tone.a *= smoothstep(1.2, 4.5, -v.z); ground = (INV_VIEW_MATRIX * vec4(v, 1.0)).y - INSTANCE_CUSTOM.z; ground /= max(size * 0.3, 0.15);
	float cell = floor(INSTANCE_CUSTOM.y + 0.5); UV = (UV + vec2(mod(cell, 2.0), floor(cell * 0.5))) * 0.5;
	vec3 f = flash_pos - c; flashed = flash_col * flash * 9.0 / (4.0 + dot(f, f)); sun_v = (VIEW_MATRIX * vec4(sun_dir, 0.0)).xyz;
}
void fragment() {
	vec4 t = texture(atlas, UV); vec2 n = t.rg * 2.0 - 1.0; n = mat2(rot, vec2(-rot.y, rot.x)) * n; vec3 N = normalize(vec3(n, 0.55));
	float wrap = clamp(dot(N, sun_v) * 0.6 + 0.4, 0.0, 1.0); float through = pow(clamp(-sun_v.z, 0.0, 1.0), 3.0) * (1.0 - t.a) * 1.2;
	ALBEDO = tone.rgb * t.b * (sky_col * (0.75 + 0.35 * n.y) + sun_col * (wrap + through) + flashed); ALPHA = t.a * tone.a * clamp(ground, 0.0, 1.0);
}
