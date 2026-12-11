shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// Brume (cimetière, mares de la jungle) : une nappe horizontale au ras du sol, en écharpes qui dérivent
// lentement, en deux paliers nets d'opacité (calés sur les pixels du monde). Plus épaisse
// au loin (en haut de l'écran) qu'au premier plan : la profondeur se lit dans la brume.

uniform float density = 0.5;
uniform float opacity = 0.17;
// La brume « respire » : elle s'épaissit et s'éclaircit lentement, par larges bandes.
uniform float breathe = 0.0;
uniform vec3 mist_color : source_color = vec3(0.6, 0.56, 0.84);
// Vitesse de dérive (x, z) en unités par seconde, et taille des écharpes.
uniform vec2 drift = vec2(3.0, 0.8);
uniform float scale = 46.0;
// Distances à la caméra entre lesquelles la brume s'épaissit.
uniform vec2 depth_range = vec2(220.0, 520.0);
// Plus épaisse au-dessus des mares (pool_mask : une case par texel, 1 sur l'eau et
// décroissant autour ; zone_rect : coin de la zone dans le monde (x, z) et sa taille).
uniform sampler2D pool_mask : filter_linear, repeat_disable;
uniform float pool_boost = 0.0;
uniform vec4 zone_rect = vec4(0.0, 0.0, 1.0, 1.0);

varying vec3 world_pos;

float mist_hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float mist_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mist_hash(i), mist_hash(i + vec2(1.0, 0.0)), f.x),
		mix(mist_hash(i + vec2(0.0, 1.0)), mist_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = floor(world_pos.xz) - drift * TIME;
	// Écharpes étirées en largeur, qui se déforment lentement.
	vec2 s = p / vec2(scale * 1.6, scale);
	float n = mist_noise(s) * 0.62 + mist_noise(s * 2.7 + vec2(3.1, TIME * 0.04)) * 0.38;
	float far = smoothstep(depth_range.x, depth_range.y, -VERTEX.z);
	float local = density * (1.0 + breathe * sin(TIME * 0.35 + floor(world_pos.x) * 0.006 + floor(world_pos.z) * 0.004));
	if (pool_boost > 0.0) {
		local += texture(pool_mask, (floor(world_pos.xz) + 0.5 - zone_rect.xy) / zone_rect.zw).r * pool_boost;
	}
	// Au loin, elle s'épaissit là où il y en a déjà (pas de voile loin des mares).
	float d = n + far * 0.28 * min(1.0, local * 2.0) - (1.0 - local);
	float level = d > 0.16 ? 2.0 : (d > 0.0 ? 1.0 : 0.0);
	if (level <= 0.0) {
		discard;
	}
	ALBEDO = mist_color;
	ALPHA = level * opacity;
}
