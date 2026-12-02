// Ajouté par Navigx : le ciel du jeu, aux couleurs du style. Ne pas modifier.
// Dégradé + halo du soleil ; la nuit : grosse lune lumineuse, étoiles, nuages peints éclairés par la lune.
shader_type sky;

uniform vec4 haut : source_color = vec4(0.45, 0.68, 0.95, 1.0);
uniform vec4 horizon : source_color = vec4(0.82, 0.9, 1.0, 1.0);
uniform vec4 sol : source_color = vec4(0.42, 0.42, 0.4, 1.0);
uniform vec4 soleil : source_color = vec4(1.0, 0.95, 0.85, 1.0);
uniform float nuit = 0.0;
uniform float nuages = 0.5;
uniform vec4 faisceau_couleur : source_color = vec4(1.0, 0.86, 0.6, 1.0);
uniform vec2 faisceau_dir = vec2(0.0, 1.0);   // direction horizontale du faisceau du phare (NavigxLumiere.faisceau)
uniform float faisceau_force = 0.0;
uniform float taille_astre = 1.0;

// Hasard sans sinus (même résultat sur toutes les cartes graphiques).
float hasard(vec2 p) {
	vec3 a = fract(vec3(p.xyx) * 0.1031);
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}

vec2 hasard2(vec2 p) {
	vec3 a = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	a += dot(a, a.yzx + 33.33);
	return fract((a.xx + a.yz) * a.zy) * 2.0 - 1.0;
}

// Bruit à gradients : nuages doux, sans cases visibles.
float bruit(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float a = dot(hasard2(i), f);
	float b = dot(hasard2(i + vec2(1.0, 0.0)), f - vec2(1.0, 0.0));
	float c = dot(hasard2(i + vec2(0.0, 1.0)), f - vec2(0.0, 1.0));
	float d = dot(hasard2(i + vec2(1.0, 1.0)), f - vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y) * 0.5 + 0.5;
}

float fbm(vec2 p) {
	const mat2 tourne = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * bruit(p);
		p = tourne * p * 2.03 + 1.7;
		a *= 0.5;
	}
	return clamp((v / 0.9375 - 0.5) * 1.8 + 0.5, 0.0, 1.0); // le bruit à gradients reste près de 0,5 : on l'étire
}

void sky() {
	vec3 d = EYEDIR;
	vec3 c = d.y > 0.0 ? mix(horizon.rgb, haut.rgb, pow(clamp(d.y, 0.0, 1.0), 0.5))
	                   : mix(horizon.rgb, sol.rgb, clamp(-d.y * 5.0, 0.0, 1.0));
	float s = LIGHT0_ENABLED ? clamp(dot(d, LIGHT0_DIRECTION), 0.0, 1.0) : 0.0;
	if (d.y > 0.0) {
		// Étoiles (la nuit seulement), plus nombreuses en haut du ciel.
		vec2 g = d.xz / (d.y + 0.3) * 120.0;
		float e = hasard(floor(g));
		float etoile = step(0.985, e) * smoothstep(0.5, 0.0, length(fract(g) - 0.5)) * (0.5 + 0.5 * sin(TIME * (1.0 + e * 3.0) + e * 40.0));
		c += vec3(0.9, 0.95, 1.0) * etoile * nuit * smoothstep(0.0, 0.25, d.y) * (1.0 - pow(s, 30.0));
		// La voie lactée : une large bande douce et granuleuse en travers du ciel, plus d'étoiles fines dedans.
		vec3 axe_vl = normalize(vec3(0.55, 0.25, -0.8));
		float bande = 1.0 - smoothstep(0.0, 0.32, abs(dot(d, axe_vl)));
		float voile = fbm(d.xz / (d.y + 0.4) * 4.0 + 3.0);
		float poussiere = bande * (0.35 + 0.65 * voile) * smoothstep(0.05, 0.35, d.y);
		c += vec3(0.55, 0.62, 0.85) * poussiere * 0.16 * nuit;
		vec2 g2 = d.xz / (d.y + 0.3) * 260.0;
		float e2 = hasard(floor(g2) + 7.0);
		c += vec3(0.85, 0.9, 1.0) * step(0.97, e2) * smoothstep(0.5, 0.1, length(fract(g2) - 0.5)) * bande * nuit * 0.6;
		// Nuages peints : bandes douces, éclairées du côté de l'astre.
		vec2 q = d.xz / (d.y + 0.15) * 1.6 + vec2(TIME * 0.004, 0.0);
		float n = fbm(q);
		float masque = smoothstep(0.55 - nuages * 0.25, 0.8, n) * smoothstep(0.0, 0.12, d.y);
		vec3 teinte_nuage = mix(horizon.rgb * 1.15, soleil.rgb, 0.25 + 0.5 * pow(s, 4.0));
		teinte_nuage = mix(teinte_nuage, haut.rgb * 1.6 + vec3(0.05), nuit * 0.5);
		// Le bord des nuages proches de la lune s'éclaire d'un liseré argenté.
		float lisere = smoothstep(0.5 - nuages * 0.25, 0.62, n) * (1.0 - smoothstep(0.62, 0.78, n)) * pow(s, 12.0);
		teinte_nuage += soleil.rgb * lisere * 0.6 * nuit;
		c = mix(c, teinte_nuage, masque * 0.75);
		// Le faisceau du phare éclaire un peu le dessous des nuages bas quand il passe.
		if (faisceau_force > 0.0) {
			float axe = abs(dot(normalize(d.xz), normalize(faisceau_dir)));
			float bas = 1.0 - smoothstep(0.05, 0.35, d.y);
			c += faisceau_couleur.rgb * masque * smoothstep(0.93, 0.995, axe) * bas * faisceau_force * 0.35;
		}
	}
	// Un voile de brume au ras de l'horizon : le ciel rejoint la couleur de la mer lointaine (dans la brume) sans
	// ligne nette entre les deux.
	if (d.y > -0.02) {
		c = mix(c, horizon.rgb, (1.0 - smoothstep(-0.02, 0.1, d.y)) * 0.85);
	}
	if (LIGHT0_ENABLED) {
		if (nuit > 0.5) {
			// La lune : un gros disque doux et un large halo.
			float rayon = 0.9993 - 0.0006 * taille_astre;
			float disque = smoothstep(rayon - 0.0001, rayon + 0.0003, s);   // bord large : pas de pointillés
			// Un disque uni et doux (des taches sombres + le halo de lumière le découpaient en formes bizarres).
			// Quelques « mers » plus sombres, très douces (pas de taches nettes).
			vec3 lat = normalize(cross(LIGHT0_DIRECTION, vec3(0.0, 1.0, 0.0)));
			vec3 vert = cross(lat, LIGHT0_DIRECTION);
			vec2 sur_lune = vec2(dot(d - LIGHT0_DIRECTION, lat), dot(d - LIGHT0_DIRECTION, vert)) * 1400.0;
			float mers = smoothstep(0.45, 0.75, fbm(sur_lune * 1.2 + 4.0)) * 0.18;
			c = mix(c, soleil.rgb * (0.95 - mers), disque);
			c += soleil.rgb * (pow(s, 40.0) * 0.2 + pow(s, 6.0) * 0.1) * (1.0 - disque);
		} else {
			c += soleil.rgb * (pow(s, 6.0) * 0.35 + pow(s, 900.0) * 1.5);
		}
	}
	COLOR = c;
}
