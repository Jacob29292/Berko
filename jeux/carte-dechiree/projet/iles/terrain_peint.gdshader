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
	terre = mix(terre, vec3(0.56, 0.44, 0.29), smoothstep(0.52, 0.58, br3(p * 1.1 + 61.0)) * 0.55);
	terre *= 1.0 - 0.30 * (1.0 - smoothstep(0.08, 0.34, abs(bord - 0.8)));      // ornières marquées
	terre *= 1.0 + 0.12 * (1.0 - smoothstep(0.0, 0.4, bord));
	vec2 gq = p * 3.1; vec2 gk = floor(gq); float gx = distance(fract(gq), vec2(0.3 + 0.4 * h1(gk), 0.3 + 0.4 * h1(gk + 7.0)));
	float cail = step(0.90, h1(gk + 21.0)); float ray = 0.07 + 0.16 * h1(gk + 4.0);
	terre *= 1.0 - 0.45 * cail * (1.0 - smoothstep(ray, ray + 0.12, gx));
	terre = mix(terre, mix(vec3(0.46, 0.43, 0.42), vec3(0.54, 0.48, 0.41), h1(gk + 2.0)), cail * (1.0 - smoothstep(ray - 0.03, ray, gx)));      // cailloux
	terre *= 0.72 + 0.28 * smoothstep(1.9, 1.3, bord);      // bord plus sombre, en creux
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
		vec3 dalle = mix(vec3(0.34, 0.31, 0.33), vec3(0.58, 0.51, 0.41), h1(id + 3.0));
		dalle = mix(dalle, vec3(0.52, 0.40, 0.34), step(0.82, h1(id + 23.0)) * 0.6);
		float jb = m2 - m1 + 0.05 * (fin - 0.5);
		dalle *= 0.84 + 0.22 * smoothstep(0.05, 0.42, jb);      // dessus bombé
		vec2 pente = normalize(vec2(h1(id + 41.0), h1(id + 43.0)) - 0.5); dalle *= 1.0 + 0.16 * dot(fract(q) - 0.5, pente);      // chaque dalle penche un peu
		dalle *= 1.0 + 0.30 * smoothstep(0.07, 0.10, jb) * (1.0 - smoothstep(0.11, 0.17, jb));      // arête usée
		float fen = 1.0 - smoothstep(0.012, 0.03, abs(br3(p * 0.7 + id * 3.0) - 0.5)); dalle *= 1.0 - 0.4 * fen * step(0.55, h1(id + 61.0));      // dalles fendues
		dalle *= 0.90 + 0.18 * smoothstep(0.4, 0.6, br3(p * 2.6));
		vec3 jointc = mix(vec3(0.13, 0.11, 0.08), vec3(0.14, 0.24, 0.06), smoothstep(0.42, 0.56, br3(p * 0.6 + 9.0)));      // joints de terre ou de mousse
		dalle = mix(jointc, dalle, smoothstep(0.03, 0.075, jb));
		c = mix(c, dalle, pl);
	}
	// sable : sec et clair en haut, mouillé près de l'eau
	float sable = smoothstep(0.3, 0.62, COLOR.r + (br3(p * 0.25) - 0.5) * 0.7) * smoothstep(0.6, 0.8, nm.y);
	float sec_s = smoothstep(0.35, 1.5, pm.y + (moyen - 0.5) * 0.7);
	vec3 s = mix(vec3(0.60, 0.43, 0.23), vec3(0.86, 0.70, 0.43), sec_s);
	s = mix(s, vec3(0.96, 0.83, 0.58), smoothstep(0.50, 0.58, br3(p * 0.11 + 51.0)) * sec_s * 0.75);      // grandes plages claires
	s = mix(s, vec3(0.74, 0.55, 0.32), smoothstep(0.55, 0.63, br3(p * 0.16 + 83.0)) * 0.6);
	vec2 q_s = p + 1.1 * (vec2(br(p * 0.35), br(p * 0.35 + 9.0)) - 0.5);      // rides du vent, interrompues
	float ride = sin(q_s.y * 5.2 + q_s.x * 1.1 + 3.0 * br(p * 0.22));
	float ou = (0.35 + 0.65 * smoothstep(0.40, 0.55, br3(p * 0.13 + 27.0))) * (0.4 + 0.6 * sec_s);
	s *= 1.0 + (0.16 * smoothstep(0.2, 0.75, ride) - 0.20 * smoothstep(-0.25, -0.8, ride)) * ou;
	vec2 g_s = p * 4.2; vec2 gi = floor(g_s); float gr = h1(gi + 5.0);      // galets et coquillages épars
	float gd = distance(fract(g_s), vec2(0.35 + 0.3 * h1(gi), 0.35 + 0.3 * h1(gi + 7.0)));
	float gal = (1.0 - smoothstep(0.10 + 0.14 * h1(gi + 2.0), 0.13 + 0.14 * h1(gi + 2.0), gd)) * step(0.93 - 0.05 * (1.0 - sec_s), gr);
	s = mix(s, s * 0.6, (1.0 - smoothstep(0.2, 0.36, gd)) * step(0.93 - 0.05 * (1.0 - sec_s), gr) * 0.5);
	s = mix(s, mix(vec3(0.42, 0.40, 0.40), vec3(0.80, 0.70, 0.56), step(0.5, h1(gi + 11.0))), gal);
	float laisse = 1.0 - smoothstep(0.02, 0.07, abs(pm.y - 0.75 + (moyen - 0.5) * 0.5));      // laisse de mer : algues sombres
	s = mix(s, vec3(0.26, 0.22, 0.12), laisse * smoothstep(0.5, 0.6, br3(p * 2.6 + 3.0)) * 0.6);
	s = mix(s, vec3(0.42, 0.31, 0.18), 1.0 - smoothstep(0.15, 0.5, pm.y + (moyen - 0.5) * 0.3));      // sable mouillé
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
	vec3 r = mix(vec3(0.25, 0.20, 0.22), vec3(0.62, 0.48, 0.34), h1(vec2(nb, cel * 0.0 + 1.0)));      // bancs chauds et froids bien distincts
	r = mix(r, vec3(0.70, 0.60, 0.46), step(0.72, h1(vec2(nb, cel + 40.0))) * 0.55);
	r = mix(r, r * vec3(1.08, 0.98, 0.9), h1(vec2(cel, 21.0)));
	r *= 0.70 + 0.52 * smoothstep(0.1, 0.9, fb);      // chaque banc : arête haute claire, dessous sombre
	float creux = 1.0 - smoothstep(0.0, 0.09, fb);
	float fente = 1.0 - smoothstep(0.02, 0.07, abs(fract(u * 0.22 + 0.35 * br(vec2(pm.y * 0.5, nb)) + h1(vec2(nb, 5.0))) - 0.5));      // fractures verticales, décalées d'un banc à l'autre
	r *= 1.0 - 0.45 * fente;
	r = mix(r, r * vec3(0.72, 0.74, 0.98), smoothstep(0.45, 0.65, br3(vec2(u * 0.05, pm.y * 0.06))) * 0.5);
	r *= 1.0 - 0.6 * creux * smoothstep(0.35, 0.6, br(vec2(u * 0.35, nb * 3.0)));      // joint sombre, interrompu
	r *= 0.86 + 0.28 * smoothstep(0.35, 0.65, br3(vec2(u * 0.16 + nb * 1.7, hs * 0.35)));
	r *= 0.85 + 0.3 * smoothstep(-0.5, 0.45, nm.y);
	r = mix(r, vec3(0.1, 0.13, 0.07), 1.0 - smoothstep(0.4, 1.7, pm.y + fin * 0.6));
	r = mix(r, vec3(0.42, 0.4, 0.2), smoothstep(0.62, 0.72, br3(p * 0.35 + pm.y * 0.4)) * smoothstep(2.5, 6.0, pm.y) * 0.45);      // lichen
	c = mix(c, r, roc);
	c = mix(c, vec3(0.1, 0.16, 0.15), 1.0 - smoothstep(-1.6, -0.5, pm.y));      // fond
	ALBEDO = c;
	ROUGHNESS = 1.0;
}
