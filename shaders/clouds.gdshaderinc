// Ombres de nuages qui glissent sur une zone (sol, eau, décors), poussées par le vent.
// De grandes formes arrondies au bord net, calées sur la grille des pixels (un texel par
// unité), qui assombrissent d'une seule valeur : pas de dégradé ni de grain.

// De combien une ombre assombrit (0 : aucune ombre).
uniform float cloud_amount = 0.0;

float cloud_hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float cloud_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(cloud_hash(i), cloud_hash(i + vec2(1.0, 0.0)), f.x),
		mix(cloud_hash(i + vec2(0.0, 1.0)), cloud_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Sous-bois (forêt) : l'ombre du feuillage des arbres tombe sur le sol autour d'eux
// (canopy_mask : une case par texel, 1 sous les arbres et décroissant autour ;
// canopy_rect : coin de la zone dans le monde (x, z) et sa taille, en unités). Son bord
// dessine des touffes de feuilles qui bougent avec le vent, et des taches de soleil
// passent entre les feuilles et tremblent. Un seul niveau d'ombre, calé sur les pixels.
uniform float canopy_amount = 0.0;
uniform sampler2D canopy_mask : filter_linear, repeat_disable;
uniform vec4 canopy_rect = vec4(0.0, 0.0, 1.0, 1.0);
// Trouées : part de l'ombre percée de petites taches de lumière entre les feuilles (0 :
// ombre pleine). Une ombre trouée se lit comme du feuillage, pas comme une flaque.
uniform float canopy_holes = 0.0;

float canopy_shade(vec2 xz, float time) {
	if (canopy_amount <= 0.0) {
		return 1.0;
	}
	vec2 p = floor(xz);
	// Le soleil est haut, un peu derrière les arbres : l'ombre déborde vers le bas de
	// l'écran.
	float m = texture(canopy_mask, (p + vec2(-3.0, -9.0) + 0.5 - canopy_rect.xy) / canopy_rect.zw).r;
	if (m <= 0.0) {
		return 1.0;
	}
	// Les touffes de feuilles se balancent : le motif oscille de quelques pixels, plus
	// fort au passage d'une rafale (comme les arbres, voir map_zone.gdshaderinc).
	float gust = 0.5 + 0.5 * sin(p.x * 0.01 + p.y * 0.004 - time * 1.2);
	vec2 sway = vec2(sin(time * 1.8 + p.x * 0.05 + p.y * 0.03), cos(time * 1.3 + p.y * 0.05)) * (0.8 + 1.6 * gust);
	vec2 q = floor(p + sway);
	float leaves = cloud_noise(q / 11.0) * 0.78 + cloud_noise(q / 6.0 + 5.3) * 0.22;
	if (m + (leaves - 0.5) * 0.55 < 0.5) {
		return 1.0;
	}
	if (canopy_holes > 0.0 && cloud_noise(q / 3.0 + 23.1) > 0.85 - canopy_holes * 0.6) {
		return 1.0;
	}
	// Taches de soleil : petites, rares, et elles scintillent une à une.
	float fleck = cloud_noise(q / 3.0 + 11.7);
	float blink = cloud_hash(floor(q / 6.0) + floor(time * 0.6));
	if (fleck > 0.83 && blink > 0.35 && m < 0.95) {
		return 1.0 + canopy_amount * 0.35;
	}
	return 1.0 - canopy_amount;
}

// Ombres portées (désert) : le soleil, haut en haut à gauche, projette l'ombre des
// plateaux sur le sable, vers le bas à droite de l'écran, d'autant plus loin qu'ils sont
// hauts. cast_mask : une case par texel, hauteur du plateau / cast_scale (0 : sol) ;
// cast_rect : coin de la zone dans le monde (x, z) et sa taille ; cast_dir : direction
// de l'ombre au sol, en unités par unité de hauteur.
uniform float cast_amount = 0.0;
uniform sampler2D cast_mask : filter_nearest, repeat_disable;
uniform vec4 cast_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec2 cast_dir = vec2(0.45, 0.6);
uniform float cast_scale = 64.0;

float cast_shade(vec2 xz) {
	if (cast_amount <= 0.0) {
		return 1.0;
	}
	vec2 p = floor(xz) + 0.5;
	float reach = length(cast_dir) * cast_scale;
	vec2 dir = normalize(cast_dir);
	// On remonte vers le soleil : un plateau assez haut à cette distance fait de l'ombre.
	for (float t = 1.0; t <= reach; t += 1.0) {
		vec2 q = p - dir * t;
		float h = texture(cast_mask, (q - cast_rect.xy) / cast_rect.zw).r * cast_scale;
		if (h * length(cast_dir) >= t) {
			return 1.0 - cast_amount;
		}
	}
	return 1.0;
}

// Facteur de luminosité au point (x, z) du monde : 1 au soleil, 1 - cloud_amount sous un
// nuage (et l'ombre du feuillage en sous-bois, celle des plateaux au désert).
float cloud_shade(vec2 xz, float time) {
	float leaf = canopy_shade(xz, time) * cast_shade(xz);
	if (cloud_amount <= 0.0) {
		return leaf;
	}
	vec2 p = floor(xz) / 220.0 + vec2(time * 0.035, time * 0.015);
	float n = cloud_noise(p) * 0.65 + cloud_noise(p * 2.3 + 7.1) * 0.35;
	return (n > 0.6 ? 1.0 - cloud_amount : 1.0) * leaf;
}
