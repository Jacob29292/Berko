// Ajouté par Navigx : contour d'encre autour des modèles (deuxième passe). Ne pas modifier.
shader_type spatial;
render_mode unshaded, cull_front;

uniform float epaisseur = 1.6; // en pixels
uniform vec4 couleur : source_color = vec4(0.08, 0.06, 0.08, 1.0);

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
	ALBEDO = couleur.rgb;
}
