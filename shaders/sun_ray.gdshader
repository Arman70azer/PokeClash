shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Rayon de soleil qui traverse le feuillage (forêt) : une colonne de lumière oblique,
// ajoutée à ce qui est derrière, en deux paliers nets (cœur, bord), qui s'estompe vers le
// feuillage et vers le sol ; des poussières y scintillent en descendant. Avec `pool`, la
// tache de lumière que le rayon pose au sol (un ovale à plat). Calé sur les pixels :
// `size` est la taille du quadrilatère en unités (un pixel par unité).

uniform vec2 size = vec2(14.0, 96.0);
uniform float strength = 0.14;
uniform float phase = 0.0;
// Décalage du haut du rayon vers la gauche, par unité de hauteur (soleil en haut à gauche).
uniform float slant = 0.45;
uniform vec3 light_color : source_color = vec3(1.0, 0.94, 0.68);
uniform bool pool = false;

float ray_hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void vertex() {
	if (!pool) {
		VERTEX.x -= (VERTEX.y + size.y * 0.5) * slant;
	}
}

void fragment() {
	vec2 px = floor(UV * size);
	vec2 q = (px + 0.5) / size;
	// Le rayon respire lentement, chacun à son rythme.
	float breath = 0.75 + 0.25 * sin(TIME * 0.45 + phase);
	float level = 0.0;
	if (pool) {
		float r = length((q - 0.5) * 2.0);
		level = r < 0.55 ? 1.0 : (r < 1.0 ? 0.5 : 0.0);
	} else {
		// Bords qui ondulent d'un pixel, au gré du feuillage.
		float wobble = (ray_hash(vec2(floor(px.y / 6.0), floor(TIME * 1.5 + phase))) - 0.5) * 2.0 / size.x;
		float d = abs(q.x - 0.5 + wobble) * 2.0;
		float across = d < 0.45 ? 1.0 : (d < 0.9 ? 0.5 : 0.0);
		float along = smoothstep(0.0, 0.4, q.y) * (1.0 - smoothstep(0.82, 1.0, q.y));
		level = across * floor(along * 3.0 + 0.5) / 3.0;
		// Poussières qui descendent lentement dans la lumière.
		vec2 cell = vec2(px.x, floor(px.y - TIME * 5.0 - phase * 10.0));
		if (across > 0.0 && along > 0.2 && ray_hash(cell + phase) > 0.985) {
			level += 2.5;
		}
	}
	if (level <= 0.0) {
		discard;
	}
	ALBEDO = light_color;
	ALPHA = clamp(level * strength * breath, 0.0, 1.0);
}
