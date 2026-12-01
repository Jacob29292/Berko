// Le shader « peint » commun à tout ce qui est construit en code (kit bois, kit pierre, meubles, objets).
// Règles de la bible artistique (§6) :
//   - bords éclaircis : les arêtes biseautées (COLOR.a = 1) s'usent et accrochent la lumière ;
//   - creux assombris : l'occlusion est peinte dans les sommets (bas de chaque pièce plus foncé) + SSAO ;
//   - variation de teinte par pièce : la couleur de chaque planche / pierre est dans COLOR.rgb (sRGB) × couleur ;
//   - coups de pinceau légers : variations douces à grande échelle, jamais de bruit fin façon photo ;
//   - veinage doux pour le bois, mousse par plaques sur le dessus des pierres.
shader_type spatial;

uniform vec4 couleur : source_color = vec4(1.0);
uniform float usure = 1.0;        // force de l'éclaircissement des arêtes
uniform float veinage = 0.0;      // 1 = bois
uniform float mousse = 0.0;       // 1 = pierre (mousse sur les dessus)
uniform float pinceau = 1.0;
uniform float rebond = 0.07;     // un peu de lumière « renvoyée » : la nuit, la matière garde sa couleur (bible §5)

varying vec3 p_monde;
varying vec3 n_monde;
varying vec3 axe;                 // le grand axe de la pièce (pour le veinage)

float hasard(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float bruit(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hasard(i), hasard(i + vec3(1, 0, 0)), f.x), mix(hasard(i + vec3(0, 1, 0)), hasard(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hasard(i + vec3(0, 0, 1)), hasard(i + vec3(1, 0, 1)), f.x), mix(hasard(i + vec3(0, 1, 1)), hasard(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	p_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n_monde = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// Le veinage suit la verticale pour les murs, l'horizontale ailleurs : on prend l'axe monde le moins aligné avec la normale.
	vec3 an = abs(n_monde);
	axe = an.y > 0.7 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec3 sommet = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	vec3 c = couleur.rgb * sommet;
	// Coups de pinceau : grandes taches douces de lumière et de chaleur.
	float b1 = bruit(p_monde * 0.7);
	float b2 = bruit(p_monde * 2.3 + 4.1);
	c *= 1.0 + ((b1 - 0.5) * 0.22 + (b2 - 0.5) * 0.1) * pinceau;
	c = mix(c, c * vec3(1.07, 1.0, 0.9), smoothstep(0.55, 0.85, bruit(p_monde * 0.3 + 9.0)) * pinceau);
	// Veinage du bois : longues traînées dans le sens de la pièce.
	if (veinage > 0.0) {
		vec3 q = p_monde * (vec3(14.0) - axe * 13.2);
		float v = bruit(q) * 0.65 + bruit(q * 2.7) * 0.35;
		c *= 1.0 - veinage * 0.16 * smoothstep(0.35, 0.8, v);
	}
	// Dessous dans l'ombre, dessus un peu plus clairs (lumière peinte).
	c *= 0.8 + 0.2 * smoothstep(-1.0, 0.6, n_monde.y);
	// Arêtes usées : plus claires (bois poli, pierre émoussée), irrégulières.
	float arete = COLOR.a;
	c = mix(c, c * 1.45 + vec3(0.025, 0.02, 0.015), arete * usure * (0.45 + 0.55 * bruit(p_monde * 6.0)));
	// Mousse par plaques sur les dessus des pierres.
	// Mousse en petites plaques irrégulières (pas un aplat vert sur les grandes dalles), plus dense vers les bords.
	float plaques = bruit(p_monde * 2.8 + 9.0) * 0.65 + bruit(p_monde * 7.0) * 0.35;
	float m = mousse * smoothstep(0.55, 0.9, n_monde.y) * smoothstep(0.6, 0.78, plaques + COLOR.a * 0.15);
	c = mix(c, vec3(0.22, 0.31, 0.15) * (0.8 + 0.4 * b2), m * 0.7);
	ALBEDO = c;
	EMISSION = c * rebond;
	ROUGHNESS = 0.9;
	SPECULAR = 0.3;
}
