// Partie commune aux matériaux des modèles 3D de la carte (zones et objets).
// Rendu façon DS : pas d'éclairage, texture nette, multipliée par les couleurs de
// sommets du modèle (ombrage peint).
//
// Fondu de niveau : la géométrie comprise dans la boîte fade_min..fade_max (repère du
// monde) disparaît selon fade_amount (0 = visible, 1 = effacée), par une trame de
// pixels, pour dégager la vue quand un personnage descend sous un niveau.

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_enable;
// Opacité du matériau d'origine (réglage « d » du .mtl), utilisée par les ombres
// dont la texture est opaque.
uniform float opacity = 1.0;
uniform vec3 fade_min = vec3(1.0e9);
uniform vec3 fade_max = vec3(-1.0e9);
uniform float fade_amount : hint_range(0.0, 1.0) = 0.0;
// Boîtes (repère du monde) où la géométrie est cachée net : une porte peinte sur une
// façade et ce qui se trouve juste derrière, remplacés par le battant animé et un
// renfoncement sombre (voir PanelDoor). Une boîte par porte du modèle.
const int MAX_HIDDEN = 8;
uniform int hide_count = 0;
uniform vec3 hide_min[MAX_HIDDEN];
uniform vec3 hide_max[MAX_HIDDEN];
// Défilement de la texture, en répétitions par seconde (eau qui coule d'une fontaine).
uniform vec2 uv_scroll = vec2(0.0);
// Décalage fixe de la texture : choisit une image d'une bande d'animation (écran du PC).
uniform vec2 uv_offset = vec2(0.0);
// Retouche des couleurs d'une zone (voir MapZone) : saturation, contraste, luminosité.
uniform float saturation = 1.0;
uniform float contrast = 1.0;
uniform float brightness = 1.0;
// Part de l'ombrage peint dans les couleurs de sommets (1 = tel quel, 0 = ignoré) : les
// intérieurs l'ont très marqué, les villes pas du tout.
uniform float vertex_shading = 1.0;
// Recoloration (hautes herbes d'une zone d'expédition) : la couleur prend la teinte de
// tint_color en gardant sa luminosité, dans la proportion tint_amount (0 = telle quelle).
uniform vec3 tint_color : source_color = vec3(1.0);
uniform float tint_amount : hint_range(0.0, 1.0) = 0.0;
// Neige au sol (sol d'une zone d'expédition froide) : part du sol couverte, de 0 à 1.
// Des plaques dessinées par un bruit sur la position dans le monde (un texel par unité,
// comme les tuiles), au bord bleuté, et quelques flocons épars entre elles.
// Sur une paroi de falaise : un bourrelet qui pend du haut, des coulures, des plaques
// accrochées et une congère au pied (la neige tombée du dessus).
uniform float snow_amount : hint_range(0.0, 1.0) = 0.0;
// Volcan : les fissures de magma des textures (orange vif) pulsent ; la lave éclaire ce
// qui l'entoure (glow_mask : une case par texel, 1 sur la lave et décroissant autour ;
// glow_rect : coin de la zone dans le monde (x, z) et sa taille, en unités).
uniform float magma_pulse = 0.0;
uniform float lava_glow = 0.0;
uniform sampler2D glow_mask : filter_linear, repeat_disable;
uniform vec4 glow_rect = vec4(0.0, 0.0, 1.0, 1.0);
// Vent (décors qui plient, hautes herbes d'une zone d'expédition) : de combien le haut
// du modèle s'écarte, en unités ; hauteurs (repère du modèle) de son pied, qui ne bouge
// pas, et de son sommet au-dessus du pied. Le balancement suit des rafales qui
// traversent la zone : les modèles voisins plient ensemble.
uniform float wind_strength = 0.0;
uniform float wind_base = 0.0;
uniform float wind_height = 1.0;
#include "res://shaders/clouds.gdshaderinc"
varying vec3 world_pos;
// Parois de falaise (UV2 des sommets, voir ExpeditionZone) : x = hauteur du haut de la
// paroi dans le monde, y = hauteur de son pied + WALL_MARK (0 hors des parois).
varying vec2 wall_info;

void vertex() {
	if (wind_strength > 0.0) {
		vec2 root = MODEL_MATRIX[3].xz;
		float h = clamp((VERTEX.y - wind_base) / wind_height, 0.0, 1.0);
		float gust = 0.5 + 0.5 * sin(root.x * 0.01 + root.y * 0.004 - TIME * 1.2);
		float sway = 0.35 * sin(TIME * 1.8 + root.x * 0.05 + root.y * 0.03) + 0.65 * gust;
		VERTEX.x += wind_strength * h * h * sway;
		VERTEX.z += wind_strength * h * h * sway * 0.25;
	}
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wall_info = UV2;
	UV += uv_scroll * TIME + uv_offset;
}

vec3 grade(vec3 c) {
	float luma = dot(c, vec3(0.299, 0.587, 0.114));
	if (tint_amount > 0.0) {
		float tint_luma = max(dot(tint_color, vec3(0.299, 0.587, 0.114)), 0.01);
		c = mix(c, tint_color * (luma / tint_luma), tint_amount);
		luma = dot(c, vec3(0.299, 0.587, 0.114));
	}
	c = mix(vec3(luma), c, saturation);
	c = (c - 0.5) * contrast + 0.5;
	return clamp(c * brightness, 0.0, 1.0);
}

float snow_hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float snow_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(snow_hash(i), snow_hash(i + vec2(1.0, 0.0)), f.x),
		mix(snow_hash(i + vec2(0.0, 1.0)), snow_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Neige qui scintille au soleil : de-ci de-là, une petite étoile (un pixel, puis une croix
// de cinq) s'allume un instant sur la neige, chacune à son rythme.
uniform float snow_sparkle : hint_range(0.0, 1.0) = 0.0;
const float SPARKLE_CELL = 6.0;
const vec3 SPARKLE_BLUE = vec3(0.56, 0.72, 1.0);

vec3 sparkle(vec3 snow, vec2 p) {
	if (snow_sparkle <= 0.0) {
		return snow;
	}
	vec2 cell = floor(p / SPARKLE_CELL);
	float beat = floor(TIME * 2.0 + snow_hash(cell + 51.0) * 40.0);
	if (snow_hash(cell + vec2(beat * 0.37, 3.1)) < 1.0 - 0.03 * snow_sparkle) {
		return snow;
	}
	vec2 center = cell * SPARKLE_CELL + 1.0 + floor(snow_hash(cell + vec2(beat, 8.3)) * (SPARKLE_CELL - 2.0));
	vec2 d = abs(p - center);
	// Première moitié du battement : le cœur seul ; seconde moitié : la croix.
	bool wide = fract(TIME * 2.0 + snow_hash(cell + 51.0) * 40.0) > 0.5;
	// Sur la neige blanche, l'étoile se lit par son contour bleuté.
	if (d.x + d.y < 0.5) {
		return wide ? vec3(1.0) : SPARKLE_BLUE;
	}
	if (wide && d.x + d.y < 1.5) {
		return SPARKLE_BLUE;
	}
	return snow;
}

// Éclats du soleil sur l'eau (port) : de-ci de-là, un reflet blanc s'allume un instant,
// un pixel puis un trait de trois, et suit le courant.
uniform float water_glint : hint_range(0.0, 1.0) = 0.0;
const vec2 GLINT_CELL = vec2(12.0, 8.0);

vec3 glint(vec3 water, vec2 p) {
	if (water_glint <= 0.0) {
		return water;
	}
	p = floor(p - vec2(TIME * 3.0, TIME * 1.2));
	vec2 cell = floor(p / GLINT_CELL);
	float seed = snow_hash(cell + 17.0) * 30.0;
	float beat = floor(TIME * 1.5 + seed);
	if (snow_hash(cell + vec2(beat * 0.41, 7.7)) < 1.0 - 0.05 * water_glint) {
		return water;
	}
	vec2 center = cell * GLINT_CELL + 2.0 + floor(vec2(snow_hash(cell + vec2(beat, 2.9)), snow_hash(cell + vec2(4.1, beat))) * (GLINT_CELL - 4.0));
	vec2 d = abs(p - center);
	bool wide = fract(TIME * 1.5 + seed) > 0.45;
	if (d.y < 0.5 && d.x < (wide ? 1.5 : 0.5)) {
		return mix(water, vec3(1.0), 0.85);
	}
	return water;
}

// Petites bosses de neige, une case sur deux : un sourire bleuté de cinq pixels (‿), comme
// le relief des tuiles de neige des jeux Pokémon.
const vec2 BUMP_CELL = vec2(14.0, 10.0);
const vec3 BUMP_SHADE = vec3(0.8, 0.87, 0.98);

vec3 snow_bump(vec3 snow, vec2 p) {
	vec2 cell = floor(p / BUMP_CELL);
	float h = snow_hash(cell + 5.3);
	if (h < 0.5) {
		return snow;
	}
	vec2 o = cell * BUMP_CELL + floor(vec2(3.0 + snow_hash(cell + 9.1) * (BUMP_CELL.x - 6.0), 2.0 + fract(h * 7.3) * (BUMP_CELL.y - 4.0)));
	vec2 d = p - o;
	if ((d.y == 0.0 && abs(d.x) == 2.0) || (d.y == 1.0 && abs(d.x) <= 1.0)) {
		return BUMP_SHADE * (snow / vec3(0.92, 0.95, 1.0));
	}
	return snow;
}

vec3 snow_cover(vec3 c, vec3 pos) {
	if (snow_amount <= 0.0) {
		return c;
	}
	vec2 p = floor(pos.xz);
	float n = snow_noise(p / 56.0) * 0.6 + snow_noise(p / 19.0) * 0.3 + snow_noise(p / 7.0) * 0.1;
	float t = n - (1.0 - snow_amount);
	if (t < 0.0) {
		// Hors des plaques : un flocon de-ci de-là.
		return snow_hash(p + 17.0) > 0.985 ? vec3(0.93, 0.96, 1.0) : c;
	}
	// Le dessin du sol transparaît à peine sous la neige (une neige lisse, comme dans les
	// jeux Pokémon), bordée d'une ligne bleutée.
	float luma = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 snow = t < 0.03 ? vec3(0.74, 0.82, 0.94) : vec3(0.92, 0.95, 1.0);
	snow = clamp(snow * (0.95 + 0.08 * luma), 0.0, 1.0);
	if (t < 0.06) {
		return snow;
	}
	return sparkle(snow_bump(snow, p), p);
}

const float WALL_MARK = 10000.0;
const vec3 SNOW_WHITE = vec3(0.92, 0.95, 1.0);
const vec3 SNOW_SHADE = vec3(0.74, 0.82, 0.94);

// Neige sur une paroi verticale (`normal` : normale de la face dans le monde, `shade` :
// ombrage peint de la face).
vec3 snow_wall(vec3 c, vec3 pos, vec3 normal, float shade) {
	float along = floor(abs(normal.x) > abs(normal.z) ? pos.z : pos.x);
	float from_top = wall_info.x - pos.y;
	float above_ground = pos.y - (wall_info.y - WALL_MARK);
	// Corniche de neige, comme sur les falaises enneigées des jeux Pokémon : une bordure
	// pleine au bas ondulé en marches d'un pixel, soulignée d'une ligne bleutée.
	float lip = floor(3.0 + 3.0 * snow_amount * snow_noise(vec2(along / 6.0, 3.0)) + 0.5);
	if (from_top < lip) {
		return clamp(SNOW_WHITE * shade, 0.0, 1.0);
	}
	if (from_top < lip + 1.0) {
		return clamp(SNOW_SHADE * shade, 0.0, 1.0);
	}
	// Congère au pied : la neige tombée s'entasse contre la paroi, son haut bleuté.
	float drift = floor((2.0 + 5.0 * snow_noise(vec2(along / 9.0, 13.0))) * snow_amount + 0.5);
	if (above_ground < drift) {
		return clamp((above_ground < drift - 1.0 ? SNOW_WHITE : SNOW_SHADE) * shade, 0.0, 1.0);
	}
	return c;
}

// Neige d'une surface de la zone : plaques au sol et sur les dessus, neige sur les parois.
vec3 snow_surface(vec3 c, vec3 pos, vec3 normal, float shade) {
	if (snow_amount <= 0.0) {
		return c;
	}
	if (wall_info.y > WALL_MARK * 0.5 && abs(normal.y) < 0.5) {
		return snow_wall(c, pos, normal, shade);
	}
	return snow_cover(c, pos);
}

// Fissures de magma qui pulsent, chacune à son rythme.
vec3 magma(vec3 c, vec3 pos) {
	bool hot = c.r > 0.75 && c.g > 0.25 && c.b < 0.4 && c.r - c.b > 0.5;
	if (magma_pulse <= 0.0 || !hot) {
		return c;
	}
	float phase = snow_hash(floor(pos.xz / 24.0) + floor(pos.y / 24.0)) * 6.283;
	float k = 0.5 + 0.5 * sin(TIME * 2.2 + phase);
	return c * (0.65 + 0.55 * k * magma_pulse);
}

// Lueur de la lave proche, qui vacille, en paliers tramés (rendu en pixels).
vec3 lava_light(vec3 c, vec3 pos) {
	if (lava_glow <= 0.0) {
		return c;
	}
	float g = texture(glow_mask, (pos.xz - glow_rect.xy) / glow_rect.zw).r;
	g *= 0.82 + 0.18 * sin(TIME * 3.1 + pos.x * 0.05 + pos.z * 0.07);
	const float bayer[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	ivec2 b = ivec2(mod(floor(pos.xz), 4.0));
	g = floor(g * g * 4.0 + bayer[b.y * 4 + b.x] / 16.0) / 4.0;
	return c + vec3(1.0, 0.36, 0.08) * g * lava_glow;
}

// Vrai si le pixel doit être effacé : caché par une porte, ou par le fondu de niveau.
bool faded(vec2 frag) {
	for (int i = 0; i < hide_count; i++) {
		if (all(greaterThanEqual(world_pos, hide_min[i])) && all(lessThanEqual(world_pos, hide_max[i]))) {
			return true;
		}
	}
	if (fade_amount <= 0.0 || any(lessThan(world_pos, fade_min)) || any(greaterThan(world_pos, fade_max))) {
		return false;
	}
	// Trame de Bayer 4x4 : chaque pixel s'efface à son tour quand fade_amount augmente.
	const float bayer[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	ivec2 p = ivec2(mod(frag, 4.0));
	return (bayer[p.y * 4 + p.x] + 0.5) / 16.0 < fade_amount;
}
