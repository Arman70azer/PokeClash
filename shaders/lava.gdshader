shader_type spatial;
render_mode unshaded, cull_disabled;
// Nappe de lave d'une zone d'expédition (voir ExpeditionZone), dessinée comme une tuile de
// pixel art (un texel par unité) : des aplats et des formes nettes plutôt que du bruit.
// - Des plaques de croûte (cellules de Voronoï) dérivent lentement ; chacune a un liseré
//   clair en haut à gauche et sombre en bas à droite, comme un relief dessiné.
// - Entre elles, la lave en fusion : un aplat rouge sombre, des courants en vagues
//   régulières ; les joints entre les plaques sont rouges, orange là où ils s'ouvrent. De rares bulles crèvent la surface.
// - Près de la rive, les plaques se serrent jusqu'à couvrir la lave ; plus au large,
//   certaines fondent. La rive, irrégulière, laisse voir le sol et a un bord de croûte.

// Une case par texel de la zone : profondeur dans la lave, de 0 hors d'elle à 1 à
// quelques cases de la rive (voir ExpeditionZone._shore_mask).
uniform sampler2D shore : filter_linear, repeat_disable;
// Coin de la zone dans le monde (x, z) et sa taille, en unités.
uniform vec4 zone_rect = vec4(0.0, 0.0, 1.0, 1.0);
// Vitesse de l'animation.
uniform float speed = 0.6;

varying vec3 world_pos;

// Taille d'une plaque, en pixels.
const float PLATE = 22.0;
// Lave en fusion : fond, courants, liseré chaud, cœur des bulles.
const vec3 MOLTEN[4] = vec3[4](vec3(0.40, 0.08, 0.04), vec3(0.56, 0.14, 0.04), vec3(0.74, 0.27, 0.06), vec3(0.88, 0.45, 0.12));
// Croûte : ombre, aplat, lumière (proches du basalte du sol).
const vec3 CRUST[3] = vec3[3](vec3(0.07, 0.05, 0.06), vec3(0.12, 0.09, 0.09), vec3(0.18, 0.13, 0.12));

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Centre de la plaque de la cellule `c`, qui oscille un peu sur place.
vec2 plate_center(vec2 c, float t) {
	vec2 h = vec2(hash(c), hash(c + 17.0));
	return 0.5 + 0.32 * sin(t * 0.25 + 6.2831 * h);
}

// Voronoï : distance au bord de la plaque (en cellules), cellule, et vecteur du point au
// centre de sa plaque.
float plates(vec2 x, float t, out vec2 cell, out vec2 to_center) {
	vec2 n = floor(x);
	vec2 f = fract(x);
	vec2 mg = vec2(0.0);
	vec2 mr = vec2(0.0);
	float md = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 r = g + plate_center(n + g, t) - f;
			float d = dot(r, r);
			if (d < md) {
				md = d;
				mr = r;
				mg = g;
			}
		}
	}
	md = 8.0;
	for (int j = -2; j <= 2; j++) {
		for (int i = -2; i <= 2; i++) {
			vec2 g = mg + vec2(float(i), float(j));
			vec2 r = g + plate_center(n + g, t) - f;
			if (dot(mr - r, mr - r) > 0.00001) {
				md = min(md, dot(0.5 * (mr + r), normalize(r - mr)));
			}
		}
	}
	cell = n + mg;
	to_center = mr;
	return md;
}

void fragment() {
	vec2 p = floor(world_pos.xz);
	float t = TIME * speed;
	vec2 uv = (p + 0.5 - zone_rect.xy) / zone_rect.zw;
	// Profondeur dans la lave (1 au large, 0 hors d'elle), aux contours irréguliers mais
	// arrondis (un seul bruit, à grande échelle).
	float inner = texture(shore, uv).r + (noise(p / 14.0) - 0.5) * 0.5;
	if (inner < 0.3) {
		discard;
	}
	// Les plaques dérivent avec le courant, pixel par pixel.
	vec2 drift = floor(vec2(t * 1.6, t * 0.7));
	vec2 cell;
	vec2 to_center;
	float edge = plates((p - drift) / PLATE, t, cell, to_center) * PLATE;
	// Au large, des plaques ont fondu et les joints s'élargissent.
	float open = clamp((inner - 0.65) * 1.2, 0.0, 0.3);
	float seam = mix(1.0, 2.5, clamp((inner - 0.5) * 2.0, 0.0, 1.0));
	bool melted = hash(cell + 41.0) < open;
	vec3 color;
	if (inner < 0.36) {
		// Bord de la rive : croûte sombre.
		color = CRUST[0];
	} else if (!melted && edge > seam) {
		// Plaque : aplat, liseré clair du côté haut-gauche, sombre du côté bas-droite.
		color = CRUST[1];
		if (edge < seam + 1.5) {
			color = dot(to_center, vec2(1.0, 1.0)) > 0.0 ? CRUST[2] : CRUST[0];
		}
	} else {
		// Lave en fusion : aplat, courants en vagues régulières qui glissent.
		color = MOLTEN[0];
		float wave = p.y + 3.0 * sin(p.x / 9.0 + t * 0.4) - t * 2.0;
		float band = mod(wave + floor(p.x / 24.0) * 5.0, 11.0);
		if (band < 1.0) {
			color = MOLTEN[1];
		}
		// Joints entre les plaques : rouge, orange seulement là où ils s'élargissent.
		if (!melted) {
			color = seam > 2.0 && edge > seam - 1.0 ? MOLTEN[2] : MOLTEN[1];
		}
		// De rares bulles : un anneau qui grandit puis disparaît.
		vec2 bubble_cell = floor(p / 20.0);
		float r = hash(bubble_cell + 3.0);
		if (r < 0.1) {
			float phase = fract(t * 0.15 + r * 9.0);
			vec2 center = bubble_cell * 20.0 + 6.0 + vec2(hash(bubble_cell + 11.0), hash(bubble_cell + 23.0)) * 8.0;
			float d = length(p + 0.5 - center);
			float radius = 1.0 + phase * 2.5;
			if (phase < 0.85 && abs(d - radius) < 0.6) {
				color = MOLTEN[3];
			}
		}
	}
	ALBEDO = color;
}
