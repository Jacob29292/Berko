// Ajouté par Navigx : le ciel du jeu, aux couleurs du style. Ne pas modifier.
// Dégradé + halo du soleil ; la nuit : grosse lune lumineuse, étoiles, nuages peints éclairés par la lune.
shader_type sky;

uniform vec4 haut : source_color = vec4(0.45, 0.68, 0.95, 1.0);
uniform vec4 horizon : source_color = vec4(0.82, 0.9, 1.0, 1.0);
uniform vec4 sol : source_color = vec4(0.42, 0.42, 0.4, 1.0);
uniform vec4 soleil : source_color = vec4(1.0, 0.95, 0.85, 1.0);
uniform float nuit = 0.0;
uniform float nuages = 0.5;
uniform float taille_astre = 1.0;

float hasard(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float bruit(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hasard(i), hasard(i + vec2(1.0, 0.0)), u.x), mix(hasard(i + vec2(0.0, 1.0)), hasard(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * bruit(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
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
		// Nuages peints : bandes douces, éclairées du côté de l'astre.
		vec2 q = d.xz / (d.y + 0.15) * 1.6 + vec2(TIME * 0.004, 0.0);
		float n = fbm(q);
		float masque = smoothstep(0.55 - nuages * 0.25, 0.8, n) * smoothstep(0.0, 0.12, d.y);
		vec3 teinte_nuage = mix(horizon.rgb * 1.15, soleil.rgb, 0.25 + 0.5 * pow(s, 4.0));
		teinte_nuage = mix(teinte_nuage, haut.rgb * 1.6 + vec3(0.05), nuit * 0.5);
		c = mix(c, teinte_nuage, masque * 0.75);
	}
	if (LIGHT0_ENABLED) {
		if (nuit > 0.5) {
			// La lune : un gros disque doux et un large halo.
			float rayon = 0.9993 - 0.0006 * taille_astre;
			float disque = smoothstep(rayon, rayon + 0.0002, s);
			float tache = fbm(d.xz * 300.0) * 0.25;
			c = mix(c, soleil.rgb * (1.25 - tache), disque);
			c += soleil.rgb * (pow(s, 40.0) * 0.35 + pow(s, 6.0) * 0.12);
		} else {
			c += soleil.rgb * (pow(s, 6.0) * 0.35 + pow(s, 900.0) * 1.5);
		}
	}
	COLOR = c;
}
