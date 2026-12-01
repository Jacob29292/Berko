// Kit Navigx — lumière de contour (rim) bleu lune : une 2e passe additive sur les personnages et créatures, pour qu'ils
// se détachent du fond la nuit. Plus forte sur le côté tourné vers la lune. Voir NavigxLumiere.contour.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, fog_disabled;

uniform vec4 couleur : source_color = vec4(0.55, 0.7, 1.0, 1.0);
uniform float force = 0.55;
uniform vec3 vers_lune = vec3(0.3, 0.8, 0.5);   // direction monde vers la lune
uniform float finesse = 5.0;                     // plus grand = liseré plus fin

void fragment() {
	float f = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), finesse);
	vec3 n_monde = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float cote = 0.35 + 0.65 * clamp(dot(n_monde, normalize(vers_lune)) * 0.5 + 0.5, 0.0, 1.0);
	// Seulement les bords de côté de la silhouette (pas le dessus des épaules ni du chapeau, qui « blanchissaient »).
	float bord = smoothstep(0.35, 0.85, abs(normalize(NORMAL).x));
	ALBEDO = couleur.rgb * f * force * cote * bord;
}
