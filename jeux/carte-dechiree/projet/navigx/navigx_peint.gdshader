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
uniform float rebond = 0.07;
instance uniform float fondu = 0.0;   // 0..1 : fondu tramé (le chapeau du gardien quand la caméra est tout près)
instance uniform float lisere_lune = 0.0;   // personnages (NavigxLumiere.contour_personnages) : terme de bord des lumières
uniform float mousse_pied = 0.0;   // 1 = mousse au pied de la pierre (bas du bloc, côté sol), par plaques     // un peu de lumière « renvoyée » : la nuit, la matière garde sa couleur (bible §5)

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
	if (fondu > 0.0) {
		// Trame 4×4 (Bayer) : l'objet s'efface par points, sans transparence (pas de tri, pas de vue en coupe).
		int bx = int(mod(FRAGCOORD.x, 4.0)); int by = int(mod(FRAGCOORD.y, 4.0));
		float bayer[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
		if ((bayer[by * 4 + bx] + 0.5) / 16.0 < fondu) { discard; }
	}
	vec3 sommet = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	vec3 c = couleur.rgb * sommet;
	// Coups de pinceau : grandes taches douces de lumière et de chaleur.
	float b1 = bruit(p_monde * 0.7);
	float b2 = bruit(p_monde * 2.3 + 4.1);
	c *= 1.0 + ((b1 - 0.5) * 0.22 + (b2 - 0.5) * 0.1) * pinceau;
	c = mix(c, c * vec3(1.07, 1.0, 0.9), smoothstep(0.55, 0.85, bruit(p_monde * 0.3 + 9.0)) * pinceau);
	// Veinage du bois : longues traînées dans le sens de la pièce.
	// 2e passe (détail de près, vu à 1 m) : si la pièce porte son fil (UV posés par KitBois.boite), on peint de vraies
	// lignes de veinage qui ondulent, des nœuds (les lignes les contournent) et des cernes au bout des planches.
	// Tout reste doux et à l'échelle du pinceau : pas de bruit fin « photo » qui ferait plastique.
	bool a_fil = UV2.y > 0.5 && (fwidth(UV.x) + fwidth(UV.y)) > 1e-6;
	if (veinage > 0.0 && a_fil) {
		// La graine mêle celle de la pièce et la place du nœud dans le monde (les blocs partagent le même maillage).
		float graine = UV2.x * 97.0 + dot(NODE_POSITION_WORLD, vec3(1.71, 3.13, 2.37));
		float trapue = step(2.5, UV2.y);
		if (UV2.y > 1.5 && UV2.y < 2.5) {
			// Bout de planche : cernes autour d'un cœur hors de la pièce, et un bois plus sombre (il boit l'humidité).
			vec2 cc = UV + vec2(0.3 + fract(graine) * 0.4, -0.2 - fract(graine * 1.7) * 0.4);
			float rr = length(cc) * 26.0 + bruit(vec3(UV * 5.0, graine)) * 1.3;
			float cer = 1.0 - smoothstep(0.06, 0.22, abs(fract(rr) - 0.5));
			c *= (1.0 - veinage * 0.16 * cer) * 0.86;
		} else {
			float g = UV.x;
			float a = UV.y + fract(graine) * 3.0;
			// Les lignes ondulent et s'écartent inégalement (fil irrégulier, pas des rayures de pyjama).
			float ond = bruit(vec3(g * 0.6, a * 2.0, graine)) * 3.5 + bruit(vec3(g * 2.0, a * 5.0, graine + 2.0)) * 1.6 + bruit(vec3(g * 0.2, a * 0.7, graine + 3.0)) * 2.5;
			// Un nœud sur une planche sur deux.
			vec2 kn = vec2((fract(graine * 3.1) - 0.5) * 1.4, fract(graine * 5.3) * 0.18 + fract(graine) * 3.0 - 0.05);
			float e = length(vec2((g - kn.x) * 0.8, (a - kn.y) * 2.2));
			float a_noeud = step(fract(graine * 7.7), 0.5) * (1.0 - trapue);
			float x = a * 17.0 + ond + a_noeud * 2.0 * exp(-e * 16.0);
			float epais = 0.03 + 0.08 * bruit(vec3(g * 3.0, a * 3.0, graine + 5.0));
			float ligne = 1.0 - smoothstep(epais, epais + 0.1, abs(fract(x) - 0.5));
			float force = smoothstep(0.2, 0.7, bruit(vec3(g * 1.4, a * 6.0, graine + 7.0)));
			c *= 1.0 - veinage * (0.2 - 0.1 * trapue) * ligne * force;
			c *= 1.0 - veinage * 0.07 * smoothstep(0.55, 0.85, bruit(vec3(g * 0.5, a * 11.0, graine + 1.0)));
			float coeur = a_noeud * (1.0 - smoothstep(0.016, 0.03, e));
			float halo = a_noeud * (1.0 - smoothstep(0.03, 0.06, e));
			c *= 1.0 - veinage * (0.18 * halo + 0.4 * coeur);
		}
	} else if (veinage > 0.0) {
		vec3 q = p_monde * (vec3(14.0) - axe * 13.2);
		float v = bruit(q) * 0.65 + bruit(q * 2.7) * 0.35;
		c *= 1.0 - veinage * 0.16 * smoothstep(0.35, 0.8, v);
	}
	// La pierre (2e passe) : quelques fissures fines par endroits et de petits trous épars, peints (pas de grain fin).
	if (mousse > 0.0 && veinage <= 0.0) {
		float zone = smoothstep(0.5, 0.7, bruit(p_monde * 0.9 + 21.0));
		float r1 = abs(bruit(p_monde * 3.2 + 5.0) - 0.5);
		c *= 1.0 - mousse * 0.32 * (1.0 - smoothstep(0.008, 0.028, r1)) * zone;
		vec3 cel = floor(p_monde * 7.0); vec3 fr = fract(p_monde * 7.0);
		vec3 ctr = vec3(hasard(cel + 1.0), hasard(cel + 2.0), hasard(cel + 3.0)) * 0.6 + 0.2;
		float dd = length(fr - ctr);
		c *= 1.0 - mousse * 0.32 * step(0.74, hasard(cel + 13.0)) * (1.0 - smoothstep(0.06, 0.12, dd));
	}
	// Dessous dans l'ombre, dessus un peu plus clairs (lumière peinte).
	c *= 0.8 + 0.2 * smoothstep(-1.0, 0.6, n_monde.y);
	// Arêtes usées : plus claires (bois poli, pierre émoussée), irrégulières.
	float arete = COLOR.a;
	c = mix(c, c * 1.45 + vec3(0.025, 0.02, 0.015), arete * usure * (0.45 + 0.55 * bruit(p_monde * 6.0)));
	// Éclats sur les arêtes (2e passe) : par endroits la surface a sauté ; on voit la matière fraîche, plus claire,
	// cernée d'un fin bord sombre.
	float be = bruit(p_monde * 26.0 + 31.0);
	c = mix(c, c * 1.2 + vec3(0.03, 0.022, 0.01), arete * smoothstep(0.78, 0.81, be) * 0.6);
	c *= 1.0 - 0.15 * arete * (smoothstep(0.75, 0.78, be) - smoothstep(0.78, 0.81, be));
	// Mousse par plaques sur les dessus des pierres.
	// Mousse en petites plaques irrégulières (pas un aplat vert sur les grandes dalles), plus dense vers les bords.
	float plaques = bruit(p_monde * 2.8 + 9.0) * 0.65 + bruit(p_monde * 7.0) * 0.35;
	float m = mousse * smoothstep(0.55, 0.9, n_monde.y) * smoothstep(0.6, 0.78, plaques + COLOR.a * 0.15);
	c = mix(c, vec3(0.22, 0.31, 0.15) * (0.8 + 0.4 * b2), m * 0.7);
	if (mousse_pied > 0.0) {
		float bas_bloc = 1.0 - smoothstep(NODE_POSITION_WORLD.y - 0.4, NODE_POSITION_WORLD.y + 0.2, p_monde.y);
		float pl = bruit(p_monde * 3.5 + 2.0) * 0.6 + bruit(p_monde * 9.0) * 0.4;
		float mp = mousse_pied * bas_bloc * smoothstep(0.38, 0.58, pl + bas_bloc * 0.3);
		c = mix(c, vec3(0.2, 0.29, 0.13) * (0.75 + 0.5 * b2), mp * 0.8);
	}
	ALBEDO = c;
	RIM = lisere_lune;
	RIM_TINT = 0.0;
	EMISSION = c * rebond;
	ROUGHNESS = 0.9;
	SPECULAR = 0.3;
}
