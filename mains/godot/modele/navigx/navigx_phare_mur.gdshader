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
// Les ouvertures (porte, meurtrières) : (u centre, demi-largeur, y bas, y haut), u = longueur le long du mur (m).
uniform vec4 ouvertures[8];
uniform int nb_ouvertures = 0;
uniform float tour = 32.67;    // longueur du tour du mur (m), pour le raccord en u = 0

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
		// L'enduit chaulé est PEINT, pas taché : il couvre presque tout ; il s'écaille par éclats aux bords nets et
		// irréguliers, surtout près des arêtes des ouvertures, en bas, et sous les fenêtres ; des coulures verticales
		// descendent sous chaque ouverture. Bandes rouges franches.
		float pres_ouv = 0.0; float coul = 0.0;
		for (int i = 0; i < 8; i++) {
			if (i >= nb_ouvertures) break;
			vec4 o = ouvertures[i];
			float du = abs(mod(p.x - o.x + tour * 0.5, tour) - tour * 0.5);
			// Distance au bord du rectangle de l'ouverture (dehors).
			vec2 d = vec2(max(du - o.y, 0.0), max(max(o.z - p.y, p.y - o.w), 0.0));
			pres_ouv = max(pres_ouv, 1.0 - smoothstep(0.05, 0.7, length(d)));
			// Coulures : sous l'appui, dans la largeur de l'ouverture, sur 2,5 m.
			float sous = o.z - p.y;
			if (sous > 0.0 && du < o.y + 0.15) {
				float filet = smoothstep(0.55, 0.75, bruit(vec2(p.x * 7.0 + float(i) * 3.0, 0.5)));
				coul = max(coul, filet * (1.0 - smoothstep(0.0, 2.5 + bruit(vec2(p.x * 3.0, 1.0)) * 1.5, sous)));
			}
		}
		float bas = 1.0 - smoothstep(0.0, 1.4, p.y);
		// Revue DA 3 : semés partout, les éclats faisaient une tour criblée de trous. L'usure raconte une histoire : en bas
		// (embruns), autour des ouvertures, et quelques grandes zones battues par le vent ; ailleurs la peinture tient.
		float zone = smoothstep(0.55, 0.8, fbm(p * vec2(0.12, 0.09) + 3.0));
		float chance = bas * 0.5 + pres_ouv * 0.5 + zone * 0.45;
		// Forme des éclats : bruit déformé, coupé net (bord de 1 cm) ; un liseré sombre (l'épaisseur de l'enduit).
		vec2 q = p * vec2(2.2, 2.6) + vec2(bruit(p * 1.7), bruit(p * 1.7 + 5.0)) * 0.9;
		float n = fbm(q) * 0.75 + bruit(p * 9.0) * 0.25;
		float seuil = 0.8 - chance * 0.5;
		float eclat = smoothstep(seuil, seuil + 0.012, n);
		float lisere = smoothstep(seuil - 0.03, seuil, n) * (1.0 - eclat);
		vec3 c_enduit = chaux.rgb * (0.93 + 0.07 * fbm(p * vec2(3.0, 0.5)));
		c_enduit *= 1.0 - est_joint * 0.05;
		// Bandes rouges franches, bord à peine tremblé.
		float bord_bande = (bruit(vec2(p.x * 3.0, 1.0)) - 0.5) * 0.03;
		float dans_bande = step(1.0, mod(floor((p.y + bord_bande) / hauteur_bande), 2.0));
		// Le rouge est peint au pinceau : coups horizontaux, zones plus chaudes ou plus passées (soleil, sel).
		float coup = fbm(vec2(p.x * 0.9, p.y * 6.0)) * 0.6 + fbm(p * 0.35) * 0.4;
		vec3 peinture = rouge.rgb * (0.78 + 0.42 * coup);
		peinture = mix(peinture, peinture * vec3(1.15, 1.02, 0.9), smoothstep(0.5, 0.8, fbm(p * 0.22 + 7.0)));
		peinture = mix(peinture, vec3(0.62, 0.42, 0.38), smoothstep(0.62, 0.9, fbm(p * 0.5 + 2.0)) * 0.35);
		c_enduit = mix(c_enduit, peinture, 1.0 - dans_bande);
		// Coulures d'humidité et de rouille sous les ouvertures, et un léger salissement en bas.
		c_enduit = mix(c_enduit, c_enduit * vec3(0.72, 0.66, 0.58), coul * 0.6);
		c_enduit *= 1.0 - bas * 0.12;
		c_enduit *= 1.0 - lisere * 0.2;
		// Sous l'enduit : la pierre, claire et poussiéreuse (pas des trous noirs).
		c = mix(c_enduit, mix(c, mortier.rgb, 0.35) * 0.95, eclat);
	} else {
		// Dedans : grosses pierres brutes. Rangées de hauteur très variable, pierres de largeur très variable, certaines
		// pierres coupées en deux (deux petites l'une sur l'autre), teintes très différentes (gris, ocre, verdâtre),
		// chaque pierre bombée (relief par les normales), joints creux et sombres, coulures d'humidité, mousse par
		// plaques en bas, et une variation lente à grande échelle : rien ne se répète.
		float y_d = p.y + (bruit(vec2(p.x * 0.25, 4.0)) - 0.5) * 0.5;
		float bande = floor(y_d / 0.9);
		float hb = fract(y_d / 0.9);
		// Chaque bande de 0,9 m est coupée en 1, 2 ou 3 rangées de hauteurs inégales.
		float coupe1 = 0.35 + hasard(vec2(bande, 1.0)) * 0.3;
		float n_r = floor(hasard(vec2(bande, 2.0)) * 3.0);
		float rang2; float h0; float h1;
		if (n_r < 1.0) { rang2 = bande * 3.0; h0 = 0.0; h1 = 1.0; }
		else if (hb < coupe1) { rang2 = bande * 3.0 + 1.0; h0 = 0.0; h1 = coupe1; }
		else { rang2 = bande * 3.0 + 2.0; h0 = coupe1; h1 = 1.0; }
		float hr2 = (h1 - h0) * 0.9;
		float v2 = (hb - h0) / (h1 - h0);
		float l2 = 0.3 + hasard(vec2(rang2, 5.0)) * 0.9 + hr2 * 0.4;
		float u2 = p.x / l2 + hasard(vec2(rang2, 8.0)) * 9.0 + (bruit(vec2(p.y * 1.7, rang2)) - 0.5) * 0.5;
		float id2 = floor(u2);
		float fu2 = fract(u2);
		// Certaines pierres sont deux petites pierres superposées.
		if (hasard(vec2(id2, rang2 + 40.0)) > 0.72 && hr2 > 0.3) {
			float c2 = 0.4 + hasard(vec2(id2, rang2 + 41.0)) * 0.2;
			if (v2 < c2) { v2 = v2 / c2; hr2 *= c2; id2 += 0.5; } else { v2 = (v2 - c2) / (1.0 - c2); hr2 *= 1.0 - c2; id2 += 0.25; }
		}
		vec2 cle = vec2(id2, rang2);
		// Distance au bord de la pierre (en m), bords irréguliers : pierre taillée à la main.
		float bord_n = (bruit(p * 7.0 + cle) - 0.5) * 0.04;
		float j2 = min(min(fu2, 1.0 - fu2) * l2, min(v2, 1.0 - v2) * hr2) + bord_n;
		float joint2 = 1.0 - smoothstep(0.012, 0.03, j2);
		// Teinte de la pierre : grande variété.
		float t1 = hasard(cle + 3.1);
		vec3 teinte = mix(vec3(0.50, 0.47, 0.42), vec3(0.30, 0.29, 0.28), t1);
		teinte = mix(teinte, vec3(0.55, 0.44, 0.30), step(0.8, hasard(cle + 7.7)) * 0.75);     // ocre
		teinte = mix(teinte, vec3(0.33, 0.36, 0.30), step(0.86, hasard(cle + 9.3)) * 0.7);     // verdâtre
		teinte = mix(teinte, vec3(0.22, 0.21, 0.21), step(0.9, hasard(cle + 2.2)) * 0.8);      // presque noire
		teinte *= 0.75 + 0.45 * fbm(p * 4.0 + cle * 1.7);                                       // grain
		teinte *= 0.85 + 0.25 * bruit(p * 22.0 + cle);                                           // piqué
		// Bombé : plus clair au centre, plus sombre vers les bords (et en bas de chaque pierre).
		float bombe = smoothstep(0.0, 0.12, j2);
		teinte *= 0.62 + 0.38 * bombe;
		teinte *= 0.88 + 0.12 * smoothstep(0.0, 1.0, v2);
		vec3 ci = mix(teinte, mortier.rgb * 0.35, joint2);
		// Variation lente (zones plus sombres / plus claires sur plusieurs mètres).
		ci *= 0.7 + 0.5 * fbm(p * 0.08 + 11.0);
		ci = mix(ci, ci * vec3(1.08, 0.98, 0.86), fbm(p * 0.05 + 3.0));
		// Coulures d'humidité (sous les meurtrières et au hasard), plus marquées dans les joints.
		float coulure = smoothstep(0.6, 0.78, bruit(vec2(p.x * 1.3, 0.0))) * smoothstep(0.3, 0.9, fbm(vec2(p.x * 2.0, p.y * 0.18)));
		ci *= 1.0 - coulure * (0.4 + joint2 * 0.2);
		// Mousse par plaques en bas (et un peu dans les joints jusqu'à 3 m).
		float plaque = smoothstep(0.42, 0.62, fbm(p * vec2(0.9, 1.4) + 5.0));
		float mousse = (1.0 - smoothstep(0.0, 1.5, p.y + (fbm(p * 1.3) - 0.5) * 1.0)) * plaque;
		mousse += joint2 * 0.5 * (1.0 - smoothstep(0.0, 3.0, p.y)) * plaque;
		ci = mix(ci, vec3(0.2, 0.3, 0.14) * (0.8 + 0.4 * bruit(p * 15.0)), clamp(mousse, 0.0, 0.9));
		c = ci;
		// Relief : les normales suivent le bombé de chaque pierre et le creux des joints.
		float relief = bombe * 0.05 + (bruit(p * 9.0 + cle) - 0.5) * 0.012 - joint2 * 0.015;
		vec3 dpdx = dFdx(VERTEX); vec3 dpdy = dFdy(VERTEX);
		float bx = dFdx(relief); float by = dFdy(relief);
		vec3 r1 = cross(dpdy, NORMAL); vec3 r2 = cross(NORMAL, dpdx);
		float det = dot(dpdx, r1);
		vec3 grad = sign(det) * (bx * r1 + by * r2);
		NORMAL = normalize(abs(det) * NORMAL - grad * 1.6);
		ROUGHNESS = 0.95;
	}
	ALBEDO = c;
	// Un peu de lumière renvoyée dehors : au clair de lune, le rouge reste rouge (bible §5).
	if (dehors > 0.5) { ROUGHNESS = 0.92; EMISSION = c * 0.09; }
}
