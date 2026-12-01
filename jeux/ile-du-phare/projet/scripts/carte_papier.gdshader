// La feuille de la carte : vieux papier un peu gondolé (elle ondule doucement), éclairée chaud comme par la lanterne
// (sinon, la nuit, on ne la lirait pas). Pas d'ombre, pas de reflet.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform sampler2D papier : source_color, filter_linear_mipmap;

void vertex() {
	float t = TIME;
	VERTEX.z += sin(UV.x * 3.1 + t * 0.8) * 0.006 + sin(UV.y * 2.3 + t * 0.6) * 0.004 - pow(abs(UV.x - 0.5) * 2.0, 2.0) * 0.012;
}

void fragment() {
	vec3 c = texture(papier, UV).rgb;
	// La lueur de la lanterne : plus claire en bas à gauche (côté lanterne), un peu plus sombre en haut à droite.
	float lueur = 0.85 + 0.2 * (1.0 - distance(UV, vec2(0.25, 0.8)));
	ALBEDO = c * lueur * vec3(1.0, 0.95, 0.86);
}
