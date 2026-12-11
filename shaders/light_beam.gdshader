shader_type spatial;
// Faisceau du phare (voir world/lighthouse_light.gd) : lumière ajoutée, qui pâlit par
// paliers du phare vers le large, en trame de Bayer pour rester net au pixel.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec3 beam_color : source_color = vec3(1.0, 0.94, 0.66);
// Intensité au pied du faisceau.
uniform float strength : hint_range(0.0, 1.0) = 0.35;
// Nombre de paliers le long du faisceau.
uniform float steps = 4.0;

void fragment() {
	// UV.x : 0 à la lanterne, 1 au bout ; UV.y : d'un bord à l'autre.
	float along = 1.0 - UV.x;
	float across = 1.0 - abs(UV.y * 2.0 - 1.0);
	float level = ceil(along * min(1.0, across * 3.0) * steps) / steps;
	const float bayer[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	ivec2 b = ivec2(mod(FRAGCOORD.xy, 4.0));
	if ((bayer[b.y * 4 + b.x] + 0.5) / 16.0 > level) {
		discard;
	}
	ALBEDO = beam_color * strength;
}
