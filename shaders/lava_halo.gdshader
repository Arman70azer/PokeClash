shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Halo de la lave : une lueur orangée dans l'air au-dessus de la lave et de ses rives
// (une nappe horizontale à quelques unités du sol), ajoutée à tout ce qui est dessous :
// sol, décors, personnages. En paliers tramés, qui vacillent avec la lave.
// glow_mask : une case par texel, 1 sur la lave et décroissant autour ; glow_rect : coin
// de la zone dans le monde (x, z) et sa taille, en unités.

uniform sampler2D glow_mask : filter_linear, repeat_disable;
uniform vec4 glow_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform float strength = 0.12;
uniform vec3 glow_color : source_color = vec3(1.0, 0.42, 0.12);

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = floor(world_pos.xz);
	float g = texture(glow_mask, (p + 0.5 - glow_rect.xy) / glow_rect.zw).r;
	g *= 0.8 + 0.2 * sin(TIME * 2.3 + p.x * 0.03 + p.y * 0.05);
	const float bayer[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	ivec2 b = ivec2(mod(p, 4.0));
	float level = floor(g * 3.0 + bayer[b.y * 4 + b.x] / 16.0) / 3.0;
	if (level <= 0.0) {
		discard;
	}
	ALBEDO = glow_color;
	ALPHA = level * strength;
}
