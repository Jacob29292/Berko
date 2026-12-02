// Terrain d'île peint par zones (aplats larges, 3 valeurs par zone, bords irréguliers), calculé au pixel : ni les chemins
// ni les falaises ne suivent la grille du maillage. COLOR.r = plage, COLOR.g = place pavée.
shader_type spatial;
render_mode specular_disabled;

uniform vec4 segments[32];      // chemins : xz de départ, xz d'arrivée
uniform int nb_segments = 0;
varying vec3 pm;
varying vec3 nm;

#include "res://iles/herbe_couleur.gdshaderinc"

void vertex() {
	pm = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	nm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec2 p = pm.xz;
	float moyen = br3(p * 0.09 + 11.0);      // taches de 10 m
	float fin = br3(p * 0.9 + 5.0);      // coups de pinceau d'un mètre
	vec3 c = herbe_couleur(p, pm.y);
	c *= 0.80 + 0.36 * smoothstep(0.38, 0.60, fin);
	c = mix(c, c * vec3(1.35, 1.22, 0.8), smoothstep(0.60, 0.64, br3(vec2(p.x * 1.6, p.y * 3.4) + 40.0)) * 0.6);      // touches claires
	// lande : taches de bruyère
	float lande = smoothstep(0.63, 0.7, br3(p * 0.05 + 71.0)) * smoothstep(9.0, 14.0, pm.y);
	vec3 bruyere = mix(vec3(0.17, 0.15, 0.07), vec3(0.34, 0.15, 0.26), smoothstep(0.42, 0.62, br3(p * 0.8 + 13.0)));      // bruyère : touffes mauves sur brun-vert
	c = mix(c, bruyere, lande * 0.75);
	// terre nue sur les talus raides
	float raide = 1.0 - smoothstep(0.80, 0.9, nm.y + (fin - 0.5) * 0.08);
	c = mix(c, vec3(0.21, 0.16, 0.1), raide * 0.55);
	// chemins : bord mordu par l'herbe, milieu tassé plus clair, ornières
	float d = 1e6;
	for (int k = 0; k < nb_segments; k++) {
		vec2 a = segments[k].xy, b = segments[k].zw;
		float t = clamp(dot(p - a, b - a) / dot(b - a, b - a), 0.0, 1.0);
		d = min(d, distance(p, a + (b - a) * t));
	}
	float bord = d + (moyen - 0.5) * 1.1 + (fin - 0.5) * 0.9;
	float ch = 1.0 - smoothstep(1.55, 1.9, bord);
	vec3 terre = mix(vec3(0.33, 0.24, 0.15), vec3(0.46, 0.36, 0.23), smoothstep(0.3, 0.7, br3(p * 0.5 + 2.0)));
	terre *= 1.0 - 0.1 * (1.0 - smoothstep(0.1, 0.45, abs(bord - 0.8)));
	c = mix(c, c * 0.8, (1.0 - smoothstep(1.9, 2.8, bord)) * (1.0 - ch));      // herbe foulée au bord
	c = mix(c, terre, ch);
	// place pavée : dalles irrégulières
	float pl = smoothstep(0.35, 0.65, COLOR.g + (fin - 0.5) * 0.5);
	if (pl > 0.01) {
		vec2 q = p * 0.75; vec2 i = floor(q); float m1 = 9.0, m2 = 9.0; vec2 id = i;
		for (int x = -1; x <= 1; x++) for (int y = -1; y <= 1; y++) {
			vec2 o = i + vec2(float(x), float(y));
			float e = distance(q, o + 0.5 + 0.7 * (vec2(h1(o), h1(o + 17.0)) - 0.5));
			if (e < m1) { m2 = m1; m1 = e; id = o; } else if (e < m2) { m2 = e; }
		}
		vec3 dalle = mix(vec3(0.36, 0.33, 0.28), vec3(0.5, 0.46, 0.39), h1(id + 3.0)) * (0.9 + 0.2 * fin);
		dalle = mix(vec3(0.17, 0.18, 0.1), dalle, smoothstep(0.04, 0.1, m2 - m1));
		c = mix(c, dalle, pl);
	}
	// sable : sec et clair en haut, mouillé près de l'eau
	float sable = smoothstep(0.3, 0.62, COLOR.r + (br3(p * 0.25) - 0.5) * 0.7) * smoothstep(0.6, 0.8, nm.y);
	vec3 s = mix(vec3(0.46, 0.37, 0.24), vec3(0.74, 0.65, 0.46), smoothstep(0.25, 1.1, pm.y + (moyen - 0.5) * 0.4));
	s *= 0.95 + 0.1 * smoothstep(0.4, 0.6, br(vec2(p.x * 0.6, p.y * 2.5)));
	c = mix(c, s, sable);
	// falaise : bancs de roche inclinés, décalés par des failles, cassures sombres ; algues au pied ; lèvre d'herbe (COLOR.b)
	float roc = (1.0 - smoothstep(0.5, 0.68, nm.y + (fin - 0.5) * 0.15)) * (1.0 - smoothstep(0.35, 0.65, COLOR.b + (fin - 0.5) * 0.5));
	float u = dot(p, vec2(0.75, 0.66));
	float pan = u * 0.085 + (br(vec2(u * 0.05, pm.y * 0.12)) - 0.5) * 1.4;      // pans de 12 m, limites penchées
	float cel = floor(pan);
	float ecart = (h1(vec2(cel, 3.0)) - 0.5) * 2.6;
	float penche = 0.16 + 0.14 * (h1(vec2(cel, 8.0)) - 0.5);
	float hs = pm.y + u * penche + ecart + (br3(vec2(u * 0.12, pm.y * 0.2)) - 0.5) * 1.5;
	float banc = hs * 0.62 + (br(vec2(hs * 0.25, cel)) - 0.5) * 1.1;      // épaisseurs inégales
	float nb = floor(banc), fb = fract(banc);
	vec3 r = mix(vec3(0.27, 0.235, 0.205), vec3(0.5, 0.43, 0.345), h1(vec2(nb, cel * 0.0 + 1.0)));
	r = mix(r, r * vec3(1.08, 0.98, 0.9), h1(vec2(cel, 21.0)));
	r *= 0.84 + 0.3 * smoothstep(0.1, 0.85, fb);      // chaque banc : arête haute claire, dessous sombre
	float creux = 1.0 - smoothstep(0.0, 0.09, fb);
	r *= 1.0 - 0.38 * creux * smoothstep(0.35, 0.6, br(vec2(u * 0.35, nb * 3.0)));      // joint sombre, interrompu
	r *= 0.86 + 0.28 * smoothstep(0.35, 0.65, br3(vec2(u * 0.16 + nb * 1.7, hs * 0.35)));
	r *= 0.85 + 0.3 * smoothstep(-0.5, 0.45, nm.y);
	r = mix(r, vec3(0.1, 0.13, 0.07), 1.0 - smoothstep(0.4, 1.7, pm.y + fin * 0.6));
	r = mix(r, vec3(0.42, 0.4, 0.2), smoothstep(0.62, 0.72, br3(p * 0.35 + pm.y * 0.4)) * smoothstep(2.5, 6.0, pm.y) * 0.45);      // lichen
	c = mix(c, r, roc);
	c = mix(c, vec3(0.1, 0.16, 0.15), 1.0 - smoothstep(-1.6, -0.5, pm.y));      // fond
	ALBEDO = c;
	ROUGHNESS = 1.0;
}
