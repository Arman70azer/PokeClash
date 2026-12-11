shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_opaque;
// Eau animée d'une zone d'expédition (voir ExpeditionZone._build_water), dessinée en
// pixels (un texel par unité, comme les tuiles) avec les seules couleurs des tuiles d'eau
// de la zone :
// - deux couches de la tuile d'eau glissent pixel par pixel en sens contraires ; les reflets
//   clairs de l'une passent sur l'autre, comme l'eau animée des jeux ;
// - l'eau claire des rives forme une bande qui ondule le long de la côte ;
// - mares (pond) : marée lente, l'eau monte sur la rive puis se retire, et laisse le sol
//   mouillé ; de rares ronds dans l'eau ;
// - mer (sea) : ressac, les vagues montent sur le sable avec un liseré d'écume puis
//   refluent, en laissant le sable mouillé ; les vagues ne touchent pas la côte partout en
//   même temps.

// Une case par texel de la zone : profondeur dans l'eau, de 0 sur la terre à 1 à quelques
// cases du bord ; entre deux cases, filtrée (la côte s'arrondit).
uniform sampler2D shore : filter_linear, repeat_disable;
// Une case par texel : 1 sur les pontons (jamais recouverts).
uniform sampler2D docks : filter_nearest, repeat_disable;
// Coin de la zone dans le monde (x, z) et sa taille, en unités.
uniform vec4 zone_rect = vec4(0.0, 0.0, 1.0, 1.0);
// Tuile d'eau et tuile d'eau claire (motif entier), et leur taille en pixels.
uniform sampler2D deep_tex : source_color, filter_nearest, repeat_enable;
uniform vec2 deep_size = vec2(16.0);
uniform sampler2D shallow_tex : source_color, filter_nearest, repeat_enable;
uniform vec2 shallow_size = vec2(16.0);
uniform bool has_shallow = false;
// 0 : mare (marée lente) ; 1 : mer (ressac et écume).
uniform int kind = 0;
// Valeur du masque sur la ligne de rive (au milieu, entre une case d'eau et une de terre).
uniform float edge = 0.125;

#include "res://shaders/clouds.gdshaderinc"
varying vec3 world_pos;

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

float luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

// Une tuile animée : deux couches qui glissent pixel par pixel ; les pixels nettement plus
// clairs de la seconde (les reflets) passent sur la première.
vec3 water(sampler2D tex, vec2 size, vec2 local, float t) {
	vec3 a = texture(tex, mod(local + floor(vec2(t * 2.0, t * 1.0)), size) / size).rgb;
	vec3 b = texture(tex, mod(local + vec2(7.0, 3.0) + floor(vec2(-t * 1.5, t * 2.5)), size) / size).rgb;
	return luma(b) > luma(a) + 0.06 ? b : a;
}

void fragment() {
	vec2 p = floor(world_pos.xz);
	vec2 local = p - zone_rect.xy;
	vec2 uv = (local + 0.5) / zone_rect.zw;
	if (texture(docks, uv).r > 0.5) {
		discard;
	}
	float t = TIME;
	// Côte un peu irrégulière (bruit à grande échelle : formes arrondies, pas de grain).
	float m = texture(shore, uv).r + (noise(p / 12.0) - 0.5) * 0.03;
	// Jusqu'où l'eau monte sur la rive en ce moment (0 : la ligne de rive ; 1 : au plus
	// haut) ; le sol reste mouillé jusqu'au plus haut.
	float rise;
	if (kind == 1) {
		// Ressac : la vague monte vite et reflue lentement ; d'un endroit de la côte à
		// l'autre, elle arrive un peu plus tôt ou plus tard.
		float phase = fract(t / 5.0 + noise(p / 48.0) * 1.5);
		rise = phase < 0.3 ? smoothstep(0.0, 1.0, phase / 0.3) : 1.0 - smoothstep(0.0, 1.0, (phase - 0.3) / 0.7);
	} else {
		// Marée : montée et descente lentes.
		rise = 0.5 + 0.5 * sin(t * 0.3);
	}
	float amplitude = kind == 1 ? 0.085 : 0.07;
	float level = edge - amplitude * rise;
	if (m < level) {
		// Sol mouillé par l'eau, qui sèche en s'éloignant ; au-delà, le sol tel quel.
		if (m > edge - amplitude) {
			ALBEDO = vec3(0.0);
			ALPHA = kind == 1 ? 0.16 : 0.12;
		} else {
			discard;
		}
	} else {
		vec3 color = water(deep_tex, deep_size, local, t);
		// Bande d'eau claire le long de la rive, qui ondule.
		float band = edge + 0.11 + 0.025 * sin(t * 0.6 + p.x / 14.0 + p.y / 17.0);
		if (has_shallow && m < band) {
			color = water(shallow_tex, shallow_size, local, t);
		}
		if (kind == 1) {
			// Écume : un liseré clair au bord de la vague, plus épais quand elle monte.
			float foam = 0.01 + 0.014 * rise;
			if (m < level + foam) {
				color = mix(water(shallow_tex, shallow_size, local, t), vec3(0.92, 0.96, 0.95), 0.7);
			}
		} else {
			// De rares ronds dans l'eau : un cercle qui s'élargit puis disparaît.
			vec2 cell = floor(p / 24.0);
			float r = hash(cell + 5.0);
			if (r < 0.25 && m > edge + 0.12) {
				float phase = fract(t * 0.2 + r * 7.0);
				vec2 center = cell * 24.0 + 6.0 + vec2(hash(cell + 13.0), hash(cell + 29.0)) * 12.0;
				float d = length(p + 0.5 - center);
				if (phase < 0.7 && abs(d - phase * 9.0) < 0.6) {
					color = mix(color, vec3(0.85, 0.95, 0.9), 0.35);
				}
			}
		}
		ALBEDO = color * cloud_shade(world_pos.xz, t);
		ALPHA = 1.0;
	}
}
