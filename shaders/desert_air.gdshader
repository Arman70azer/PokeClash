shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// Air du désert, en nappe au ras du sable : de loin en loin, une bouffée de vent (ligne
// ondulée claire) file sur le sable ; au loin, des mirages miroitent (taches
// bleu pâle du ciel, en lignes qui scintillent). En paliers nets, calés sur les pixels.

uniform vec3 sand_color : source_color = vec3(1.0, 0.97, 0.88);
uniform float sand_opacity = 0.6;
// Vitesse des bouffées (unités par seconde, vers la droite) et chance qu'une case en lâche une.
uniform float wind_speed = 60.0;
uniform float sand_amount = 0.5;
uniform vec3 mirage_color : source_color = vec3(0.78, 0.88, 0.98);
uniform float mirage_opacity = 0.3;
uniform vec2 far_range = vec2(500.0, 660.0);

// Taille des cases du sol (une bouffée au plus par case et par cycle) et part du cycle
// où la bouffée est visible.
const vec2 GUST_CELL = vec2(180.0, 48.0);
// Épaisseur d'une ligne de la bouffée (unités, environ deux pixels à l'écran).
const float GUST_ROW = 3.0;
const float GUST_LIFE = 0.6;

varying vec3 world_pos;

float air_hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float air_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(air_hash(i), air_hash(i + vec2(1.0, 0.0)), f.x),
		mix(air_hash(i + vec2(0.0, 1.0)), air_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = floor(world_pos.xz);
	// Mirages : loin seulement, des nappes qui scintillent ligne par ligne.
	float far = smoothstep(far_range.x, far_range.y, -VERTEX.z);
	bool mirage = false;
	if (far > 0.0) {
		float m = air_noise(p / vec2(90.0, 30.0) + vec2(TIME * 0.02, 0.0));
		bool row_on = air_hash(vec2(floor(p.y / 2.0), floor(TIME * 4.0))) > 0.35;
		mirage = m > 1.0 - 0.45 * far && row_on;
	}
	if (mirage) {
		ALBEDO = mirage_color;
		ALPHA = mirage_opacity * far;
	} else {
		// Bouffées de vent : de loin en loin, une ligne ondulée (en marches d'un pixel,
		// comme les coups de vent des jeux Pokémon) traverse le sable puis s'efface. Le sol
		// est découpé en cases ; à chaque cycle (de durée propre à chaque case), une case a
		// `sand_amount` chances sur une d'en lâcher une, à un endroit tiré au hasard.
		bool hit = false;
		bool tail = false;
		vec2 cell = floor(p / GUST_CELL);
		for (int k = 0; k < 3; k++) {
			vec2 c = cell - vec2(float(k), 0.0);
			float period = 4.0 + 5.0 * air_hash(c + 7.1);
			float t = TIME / period + air_hash(c);
			float cycle = floor(t);
			float life = fract(t) / GUST_LIFE;
			if (life > 1.0 || air_hash(c + vec2(cycle * 1.37, 0.5)) > sand_amount) {
				continue;
			}
			vec2 seed = c + vec2(cycle * 0.73, 3.3);
			vec2 start = floor(c * GUST_CELL + vec2(air_hash(seed), 0.15 + 0.7 * air_hash(seed + 2.6)) * GUST_CELL);
			float head = floor(start.x + life * period * GUST_LIFE * wind_speed);
			// Elle s'allonge puis raccourcit.
			float len = floor((22.0 + 22.0 * air_hash(seed + 5.1)) * min(1.0, 2.5 * sin(3.14159 * life)));
			float along = head - p.x;
			if (along < 0.0 || along > len) {
				continue;
			}
			float wave = floor(sin((p.x - head) * 0.2 + cycle) * 1.2 + 0.5);
			if (floor(p.y / GUST_ROW) != floor(start.y / GUST_ROW) + wave) {
				continue;
			}
			// Queue en pointillé, tête pleine.
			tail = along > len * 0.55;
			if (tail && mod(p.x, 2.0) < 1.0) {
				continue;
			}
			hit = true;
		}
		if (!hit) {
			discard;
		}
		ALBEDO = sand_color;
		ALPHA = sand_opacity * (tail ? 0.6 : 1.0);
	}
}
