shader_type spatial;
render_mode unshaded, cull_disabled;
// Surface opaque d'un modèle 3D de la carte (sol, murs, toits, arbres).

#include "res://shaders/map_zone.gdshaderinc"

void fragment() {
	vec4 c = texture(albedo_tex, UV) * mix(vec4(1.0), COLOR, vertex_shading);
	if (c.a < 0.5 || faded(FRAGCOORD.xy)) {
		discard;
	}
	vec3 col = lava_light(magma(c.rgb, world_pos), world_pos);
	if (snow_amount > 0.0) {
		// Normale de la face, dans le monde, d'après les dérivées de la position.
		vec3 normal = normalize(cross(dFdx(world_pos), dFdy(world_pos)));
		col = snow_surface(col, world_pos, normal, mix(1.0, COLOR.r, vertex_shading));
	}
	col = glint(col, world_pos.xz);
	float shade = cloud_shade(world_pos.xz, TIME);
	// Sur la neige, l'ombre est bleutée (comme dans les jeux Pokémon), pas grise.
	vec3 tint = snow_amount > 0.0 ? vec3(shade - (1.0 - shade) * 0.3, shade, min(1.0, shade + (1.0 - shade) * 0.5)) : vec3(shade);
	ALBEDO = grade(col) * tint;
}
