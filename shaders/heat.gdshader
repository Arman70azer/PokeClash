shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
// Air brûlant au-dessus de la lave (voir ExpeditionZone._build_lava), ou au loin sur le
// sable du désert : l'image en dessous
// ondule, ligne par ligne, d'un pixel à gauche ou à droite, comme la chaleur dans les
// jeux. Le décalage est entier (pas de flou), et seulement loin de la rive.

uniform sampler2D screen : hint_screen_texture, filter_nearest;
// Profondeur dans la lave (voir ExpeditionZone._shore_mask) et rectangle de la zone.
uniform sampler2D shore : filter_linear, repeat_disable;
uniform vec4 zone_rect = vec4(0.0, 0.0, 1.0, 1.0);
// Désert : pas de masque, l'air ondule au loin seulement (entre ces distances à la
// caméra, de plus en plus), au-dessus du sable surchauffé.
uniform bool use_shore = true;
uniform vec2 far_range = vec2(500.0, 660.0);

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = (floor(world_pos.xz) + 0.5 - zone_rect.xy) / zone_rect.zw;
	if (use_shore && texture(shore, uv).r < 0.5) {
		discard;
	}
	if (!use_shore) {
		// Les bandes qui ondulent se raréfient vers le premier plan.
		float far = smoothstep(far_range.x, far_range.y, -VERTEX.z);
		if (fract(sin(floor(FRAGCOORD.y / 2.0) * 12.9898) * 43758.5453) > far) {
			discard;
		}
	}
	// Une vague par bande de deux lignes de l'écran, qui monte lentement.
	float row = floor(FRAGCOORD.y / 2.0);
	float shift = floor(sin(row * 0.55 - TIME * 3.0 + floor(world_pos.x / 48.0) * 1.7) * 1.4 + 0.5);
	if (shift == 0.0) {
		discard;
	}
	ALBEDO = texture(screen, (FRAGCOORD.xy + vec2(shift, 0.0)) / VIEWPORT_SIZE).rgb;
}
