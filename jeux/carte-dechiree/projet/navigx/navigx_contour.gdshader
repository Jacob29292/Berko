// Ajouté par Navigx : contour d'encre autour des modèles (deuxième passe). Ne pas modifier.
shader_type spatial;
render_mode unshaded, cull_front;

uniform float epaisseur = 1.6; // en pixels
uniform vec4 couleur : source_color = vec4(0.08, 0.06, 0.08, 1.0);

// Estompé en trame (NavigxStyle.estomper) : on voit à travers sans les défauts du vrai transparent.
uniform float fondu = 0.0;
bool estompe(vec2 px) {
	if (fondu <= 0.0) return false;
	int x = int(mod(px.x, 4.0));
	int y = int(mod(px.y, 4.0));
	int bayer[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return fondu * 16.0 > float(bayer[y * 4 + x]) + 0.5;
}

void vertex() {
	// Épaisseur en pixels à l'écran, qui s'amincit au loin (sinon les objets lointains deviennent des taches).
	vec4 cs = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	vec3 n = (PROJECTION_MATRIX * vec4(normalize(MODELVIEW_NORMAL_MATRIX * NORMAL), 0.0)).xyz;
	vec2 dir = length(n.xy) > 0.0001 ? normalize(n.xy) : vec2(0.0);
	float px = epaisseur * mix(1.0, 0.35, clamp(cs.w / 45.0, 0.0, 1.0));
	cs.xy += dir * px * 2.0 / VIEWPORT_SIZE * cs.w;
	POSITION = cs;
}

void fragment() {
	if (estompe(FRAGCOORD.xy)) discard;
	ALBEDO = couleur.rgb;
}
