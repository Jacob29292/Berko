// Le mur du phare : des pierres petites et variées, des joints de mortier, un enduit chaulé usé par endroits
// (les pierres apparaissent dessous), et des bandes rouges PEINTES sur l'enduit, au coup de pinceau.
// UV : x = longueur le long du mur (m), y = hauteur (m). COLOR.r = 1 dehors, 0 dedans (dedans : pierre nue).
shader_type spatial;

uniform vec4 pierre_a : source_color = vec4(0.52, 0.5, 0.46, 1.0);
uniform vec4 pierre_b : source_color = vec4(0.42, 0.4, 0.37, 1.0);
uniform vec4 mortier : source_color = vec4(0.7, 0.67, 0.6, 1.0);
uniform vec4 chaux : source_color = vec4(0.88, 0.86, 0.8, 1.0);
uniform vec4 rouge : source_color = vec4(0.6, 0.16, 0.13, 1.0);
uniform float hauteur_bande = 2.2;

varying float dehors;

float hasard(vec2 p) {
	vec3 a = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}

float bruit(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hasard(i), hasard(i + vec2(1, 0)), u.x), mix(hasard(i + vec2(0, 1)), hasard(i + vec2(1, 1)), u.x), u.y);
}

float fbm(vec2 p) {
	return bruit(p) * 0.5 + bruit(p * 2.1 + 7.3) * 0.3 + bruit(p * 4.7 + 1.9) * 0.2;
}

void vertex() {
	dehors = COLOR.r;
}

void fragment() {
	vec2 p = UV;
	// Rangées de hauteur variable (0,16 à 0,28 m), pierres de largeur variable dans chaque rangée.
	float h_rang = 0.22;
	float rang = floor(p.y / h_rang);
	float hr = 0.16 + hasard(vec2(rang, 3.0)) * 0.12;
	float v = fract(p.y / h_rang);
	float largeur = 0.24 + hasard(vec2(rang, 9.0)) * 0.22;
	float u = p.x / largeur + hasard(vec2(rang, 1.0)) * 7.0 + (bruit(vec2(p.y * 3.0, rang)) - 0.5) * 0.4;
	float pierre = floor(u);
	float fu = fract(u);
	// Les joints : un peu irréguliers (la pierre n'est pas taillée au cordeau).
	float joint_u = min(fu, 1.0 - fu) * largeur;
	float joint_v = min(v, 1.0 - v) * h_rang;
	float bord = 0.012 + bruit(p * 9.0) * 0.012;
	float est_joint = 1.0 - smoothstep(bord, bord + 0.008, min(joint_u, joint_v));
	vec3 c_pierre = mix(pierre_a.rgb, pierre_b.rgb, hasard(vec2(pierre, rang)));
	c_pierre *= 0.88 + 0.24 * fbm(p * 6.0 + vec2(pierre * 3.1, rang));
	// Ombre au bord de chaque pierre (relief simple).
	c_pierre *= 0.82 + 0.18 * smoothstep(0.0, 0.05, min(joint_u, joint_v));
	vec3 c = mix(c_pierre, mortier.rgb * 0.8, est_joint);

	if (dehors > 0.5) {
		// L'enduit chaulé : il couvre presque tout, sauf là où il est tombé (taches irrégulières), plus usé en bas.
		float usure = fbm(p * vec2(0.6, 0.9) + 3.0) + (1.0 - smoothstep(0.0, 1.6, p.y)) * 0.25 + bruit(p * 7.0) * 0.12;
		float enduit = 1.0 - smoothstep(0.7, 0.74, usure);
		// L'enduit garde la trace des joints sous lui (léger creux) et des coulures verticales.
		vec3 c_enduit = chaux.rgb * (0.9 + 0.1 * fbm(p * vec2(4.0, 0.6)));
		c_enduit *= 1.0 - est_joint * 0.08;
		c_enduit *= 1.0 - smoothstep(0.55, 0.85, bruit(vec2(p.x * 5.0, p.y * 0.4))) * 0.08;
		// Bandes rouges peintes sur l'enduit, au bord tremblé.
		float bord_bande = (bruit(vec2(p.x * 4.0, 1.0)) - 0.5) * 0.08;
		float dans_bande = step(1.0, mod(floor((p.y + bord_bande) / hauteur_bande), 2.0));
		vec3 peinture = rouge.rgb * (0.85 + 0.2 * fbm(p * vec2(3.0, 0.8)));
		c_enduit = mix(c_enduit, peinture, (1.0 - dans_bande) * (1.0 - smoothstep(0.64, 0.7, usure)));
		c = mix(c, c_enduit, enduit);
	} else {
		c *= 0.8;
	}
	ALBEDO = c;
	ROUGHNESS = 0.92;
}
