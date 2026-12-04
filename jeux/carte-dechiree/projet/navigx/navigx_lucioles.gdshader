// Kit Navigx — lucioles et papillons de nuit autour d'une lanterne (NavigxVie.lucioles). Tout bouge ici, dans le
// shader (aucun calcul par image côté jeu) : chaque instance du MultiMesh tire sa trajectoire de son numéro.
//   papillon = 0 : lucioles (points vert-jaune qui s'allument et s'éteignent, vol lent dans un grand rayon) ;
//   papillon = 1 : papillons de nuit (petits, beiges, éclairés par la lanterne, vol nerveux tout près d'elle).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 couleur : source_color = vec4(0.8, 1.0, 0.42, 1.0);
uniform float rayon = 2.5;
uniform float haut = 1.4;
uniform float bas = 0.3;
uniform float papillon = 0.0;
uniform float taille = 0.05;

varying float lum;
varying float aile;

float h(float n) {
	return fract(sin(n * 127.1 + 311.7) * 43758.5453);
}

void vertex() {
	float id = float(INSTANCE_ID);
	float vit = mix(0.22 + 0.2 * h(id + 1.0), 1.6 + 1.2 * h(id + 1.0), papillon);
	float t = TIME * vit + h(id) * 50.0;
	// Trajectoire : deux cercles qui se croisent (une courbe qui ne se répète pas vite), un peu de tremblement.
	vec3 o = vec3(sin(t + h(id + 2.0) * 6.28) * cos(t * 0.71 + h(id + 3.0) * 6.28),
		0.0,
		cos(t * 0.93 + h(id + 4.0) * 6.28) * sin(t * 0.57 + h(id + 5.0) * 6.28)) * rayon * mix(0.45 + 0.55 * h(id + 8.0), 1.0, papillon);
	o += vec3(sin(TIME * 11.0 + id), sin(TIME * 13.0 + id * 2.0), cos(TIME * 9.0 + id)) * 0.04 * papillon;
	o.y = bas + haut * (0.5 + 0.5 * sin(t * 1.31 + h(id + 6.0) * 6.28));
	// Lucioles : elles s'allument 1 à 2 s puis s'éteignent ; papillons : toujours visibles.
	float b = sin(TIME * (0.7 + 0.6 * h(id + 7.0)) + h(id + 9.0) * 6.28);
	lum = mix(smoothstep(0.1, 0.8, b), 1.0, papillon);
	aile = abs(sin(TIME * 38.0 + id * 1.7));
	vec3 centre = (MODEL_MATRIX * vec4(o, 1.0)).xyz;
	vec3 dr = INV_VIEW_MATRIX[0].xyz;
	vec3 du = INV_VIEW_MATRIX[1].xyz;
	float lx = mix(1.0, 0.35 + 0.65 * aile, papillon);   // les ailes battent : la silhouette s'affine et s'élargit
	vec3 w = centre + (dr * VERTEX.x * lx + du * VERTEX.y) * taille;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}

void fragment() {
	vec2 q = UV - 0.5;
	if (papillon > 0.5) {
		// Deux ailes (deux taches) et un petit corps ; éclairé par la lanterne (teinte chaude, faible).
		float ailes = smoothstep(0.26, 0.18, length(vec2(abs(q.x) - 0.2, q.y * 1.3)));
		float corps = smoothstep(0.07, 0.03, abs(q.x)) * smoothstep(0.35, 0.25, abs(q.y));
		ALBEDO = couleur.rgb * max(ailes * 0.55, corps * 0.3);
	} else {
		float d = length(q) * 2.0;
		float a = pow(max(0.0, 1.0 - d), 2.2);
		ALBEDO = couleur.rgb * (a * 2.2 + smoothstep(0.25, 0.0, d) * 2.0) * lum;
	}
}
