// Kit Navigx — le sol peint d'une île (venu de « L'île du phare ») : 5 matières mélangées comme sur un terrain de studio.
//  - sable mouillé (foncé, brillant) au bord de l'eau ;
//  - sable sec clair, avec des ondulations laissées par le vent ;
//  - herbe en touffes, au bord NET mais irrégulier (pas de dégradé flou) ;
//  - terre battue du sentier, avec des cailloux ;
//  - roche sur les pentes fortes et les falaises (strates horizontales, projetée sur les 3 axes).
// Couleur des sommets (cuite par NavigxIle.terrain) : R = sable, G = sentier, B = humide, A = falaise.
// UV2.x = courbure (+ creux, - bosse) ; UV2.y = pied d'un rocher (herbe plus sombre et tassée autour).
shader_type spatial;

uniform vec4 sable_sec : source_color = vec4(0.9, 0.75, 0.52, 1.0);
uniform vec4 sable_ombre : source_color = vec4(0.78, 0.6, 0.4, 1.0);
uniform vec4 sable_mouille : source_color = vec4(0.5, 0.41, 0.29, 1.0);
uniform vec4 herbe_fonce : source_color = vec4(0.2, 0.38, 0.2, 1.0);
uniform vec4 herbe_clair : source_color = vec4(0.42, 0.58, 0.26, 1.0);
uniform vec4 herbe_seche : source_color = vec4(0.62, 0.64, 0.3, 1.0);
uniform vec4 terre : source_color = vec4(0.5, 0.38, 0.26, 1.0);
uniform vec4 roche_clair : source_color = vec4(0.66, 0.57, 0.45, 1.0);
uniform vec4 roche_fonce : source_color = vec4(0.4, 0.35, 0.28, 1.0);
uniform vec4 mousse : source_color = vec4(0.3, 0.42, 0.24, 1.0);

uniform float niveau_eau = 0.0;   // hauteur de l'eau (0 : la mer ; une rivière ou un lac : son niveau)
varying vec3 pos_monde;
varying vec3 nor_monde;
varying float courbure;
varying float pied_rocher;

vec2 hasard2(vec2 p) {
	vec3 a = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	a += dot(a, a.yzx + 33.33);
	return fract((a.xx + a.yz) * a.zy) * 2.0 - 1.0;
}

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
	return bruit(p) * 0.55 + bruit(p * 2.1 + 17.3) * 0.3 + bruit(p * 4.3 + 41.7) * 0.15;
}

// Un « coup de pinceau » : bruit étiré dans une direction, découpé en 3 tons nets (rendu peint, pas flou).
float tons(float v, float n) {
	return floor(v * n + 0.5) / n;
}

void vertex() {
	pos_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	nor_monde = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	courbure = UV2.x;
	pied_rocher = UV2.y;
}

void fragment() {
	vec3 p = pos_monde;
	vec3 n = normalize(nor_monde);
	float pente = 1.0 - n.y;                        // 0 = plat, 1 = vertical
	float m_sable = COLOR.r;
	float m_sentier = COLOR.g;
	// Humide : calculé ici, au pixel, d'après la hauteur au-dessus de l'eau (une bande plus fine qu'un triangle du
	// sol ferait des dents si elle venait des sommets) ; COLOR.b en ajoute ailleurs si le jeu le veut.
	float m_humide = max(COLOR.b, 1.0 - smoothstep(0.0, 0.3, p.y - niveau_eau));
	float m_falaise = COLOR.a;

	// --- Sable sec : ondulations du vent (longues lignes un peu tordues) + petites ombres.
	float onde = sin(p.x * 2.2 + p.z * 0.9 + fbm(p.xz * 0.35) * 6.0) * 0.5 + 0.5;
	onde = smoothstep(0.55, 0.85, onde);
	vec3 c_sable = mix(sable_sec.rgb, sable_ombre.rgb, onde * 0.35 + tons(fbm(p.xz * 0.6), 3.0) * 0.25);
	// Grandes taches peintes (plus claires sur les bosses sèches, plus foncées dans les creux) et traces de pas.
	float tache = tons(fbm(p.xz * 0.13 + 3.0), 4.0);
	c_sable *= 0.82 + 0.36 * tache;
	c_sable = mix(c_sable, c_sable * vec3(1.06, 1.02, 0.94), smoothstep(0.55, 0.8, fbm(p.xz * 0.07 + 9.0)));
	vec2 piste = vec2(p.x * 0.7 + p.z * 0.7, -p.x * 0.7 + p.z * 0.7);
	float pas_g = smoothstep(0.75, 0.82, bruit(vec2(piste.x * 2.2, floor(piste.y * 1.6) * 3.1)));
	c_sable = mix(c_sable, sable_ombre.rgb * 0.8, pas_g * smoothstep(0.6, 0.7, fbm(p.xz * 0.05)) * 0.5);
	// De près : grain moyen (petites taches claires et sombres de 10-30 cm) pour que le sable ne soit pas uni.
	float grain_m = bruit(p.xz * 4.0 + 1.7) * 0.6 + bruit(p.xz * 9.0) * 0.4;
	c_sable *= 0.9 + 0.2 * grain_m;
	// De près : petites ondulations fines, cailloux sombres et bouts de coquillages clairs.
	float fines = sin(p.x * 9.0 + p.z * 3.5 + bruit(p.xz * 1.3) * 5.0) * 0.5 + 0.5;
	c_sable *= 0.94 + 0.06 * fines;
	float caillou = smoothstep(0.86, 0.9, bruit(p.xz * 6.3 + 3.1));
	float coquille = smoothstep(0.9, 0.93, bruit(p.xz * 8.7 + 11.7));
	c_sable = mix(c_sable, sable_ombre.rgb * 0.55, caillou * 0.8);
	c_sable = mix(c_sable, vec3(0.97, 0.9, 0.85), coquille * 0.9);
	// --- Sable mouillé : foncé, uniforme, avec la marque de la dernière vague.
	float laisse = smoothstep(0.45, 0.5, m_humide + (fbm(p.xz * 1.5) - 0.5) * 0.25);
	vec3 c_mouille = mix(sable_mouille.rgb, sable_ombre.rgb * 0.8, (1.0 - m_humide) * 0.5);
	c_sable = mix(c_sable, c_mouille, laisse);

	// --- Herbe : grandes taches de deux verts (tons nets) + touffes à petite échelle.
	float grandes = tons(fbm(p.xz * 0.12), 3.0);
	float touffes = fbm(p.xz * 2.7 + vec2(fbm(p.xz * 0.9) * 2.0));
	vec3 c_herbe = mix(herbe_fonce.rgb, herbe_clair.rgb, grandes * 0.8 + smoothstep(0.55, 0.75, touffes) * 0.35);
	// Bosses plus jaunes et sèches, creux plus foncés et verts (le relief se lit même de nuit).
	float bosse = clamp(-courbure * 6.0, 0.0, 1.0);
	float creux = clamp(courbure * 6.0, 0.0, 1.0);
	c_herbe = mix(c_herbe, herbe_seche.rgb, bosse * 0.7 * smoothstep(0.35, 0.6, fbm(p.xz * 0.4 + 5.0)));
	c_herbe = mix(c_herbe, herbe_fonce.rgb * 0.75, creux * 0.6);
	c_herbe *= 0.85 + 0.15 * smoothstep(0.3, 0.6, touffes);
	// Coups de pinceau : traînées allongées (1 m × 15 cm), orientées un peu différemment par grande zone, en 3 tons nets.
	float ang = fbm(p.xz * 0.05) * 3.0;
	vec2 dirp = vec2(cos(ang), sin(ang));
	vec2 q = vec2(dot(p.xz, dirp), dot(p.xz, vec2(-dirp.y, dirp.x)));
	float trait = tons(bruit(vec2(q.x * 0.9, q.y * 6.0)), 3.0);
	c_herbe *= 0.86 + 0.24 * trait;
	c_herbe = mix(c_herbe, herbe_clair.rgb * 1.1, smoothstep(0.72, 0.8, bruit(vec2(q.x * 1.6, q.y * 9.0) + 7.0)) * 0.35);
	// Au pied des rochers : herbe plus sombre (ombre, humidité), en taches de pinceau, pas un rond net.
	c_herbe = mix(c_herbe, herbe_fonce.rgb * 0.62, clamp(pied_rocher * (0.7 + 0.6 * fbm(p.xz * 1.1 + 2.0)), 0.0, 1.0) * 0.75);

	// --- Terre du sentier : brune, avec des cailloux clairs et le bord usé.
	float cailloux = smoothstep(0.78, 0.82, bruit(p.xz * 7.0));
	vec3 c_terre = mix(terre.rgb, terre.rgb * 1.35, cailloux * 0.7);
	c_terre = mix(c_terre, terre.rgb * 0.8, tons(fbm(p.xz * 0.8), 2.0) * 0.3);

	// --- Roche : strates horizontales (projetées sur les côtés) + mousse sur le dessus.
	vec2 cote_x = p.zy; vec2 cote_z = p.xy;
	float strate_x = fbm(vec2(cote_x.x * 0.4, cote_x.y * 2.6));
	float strate_z = fbm(vec2(cote_z.x * 0.4, cote_z.y * 2.6));
	float strate = mix(strate_x, strate_z, smoothstep(0.3, 0.7, abs(n.z)));
	vec3 c_roche = mix(roche_fonce.rgb, roche_clair.rgb, tons(strate, 4.0));
	c_roche = mix(c_roche, mousse.rgb, smoothstep(0.55, 0.75, n.y + fbm(p.xz * 0.5) * 0.3) * 0.7);

	// --- Mélange. Le bord sable / herbe est net, avec une découpe en dents irrégulières.
	// Le bord sable / herbe : irrégulier à plusieurs échelles, avec des brins d'herbe qui débordent sur le sable
	// (petites taches) et du sable qui perce dans l'herbe : pas un bord découpé au ciseau.
	float bord = fbm(p.xz * 0.6) * 0.4 + bruit(p.xz * 3.0) * 0.2 + bruit(p.xz * 11.0) * 0.12;
	float est_sable = smoothstep(0.47, 0.55, m_sable + bord - 0.36);
	vec3 c = mix(c_herbe, c_sable, est_sable);
	// Une fine bordure plus sombre là où l'herbe s'arrête (comme un coup de pinceau).
	float lisere = (1.0 - abs(m_sable + bord - 0.75) * 12.0);
	c = mix(c, herbe_fonce.rgb * 0.8, clamp(lisere, 0.0, 1.0) * (1.0 - est_sable) * 0.3);
	// Les bords du sentier : herbe tassée plus sombre, quelques taches de terre qui débordent.
	float bord_sentier = smoothstep(0.05, 0.3, m_sentier) * (1.0 - smoothstep(0.35, 0.55, m_sentier));
	c = mix(c, c * 0.72, bord_sentier * 0.7);
	c = mix(c, terre.rgb * 0.9, bord_sentier * smoothstep(0.55, 0.75, bruit(p.xz * 3.3 + 8.0)) * 0.8);
	// Le sentier.
	float est_sentier = smoothstep(0.35, 0.55, m_sentier + (bruit(p.xz * 2.5) - 0.5) * 0.3);
	c = mix(c, c_terre, est_sentier);
	// La roche : pentes fortes, et partout où le plan dit « falaise » si ça monte.
	float roche_brut = pente + (fbm(p.xz * 0.7) - 0.5) * 0.15 + m_falaise * 0.05;
	float roche = smoothstep(0.32, 0.42, roche_brut);
	// Au pied de la roche : une bande de gravier et de terre (éboulis fins), puis de la mousse qui grimpe dans
	// les creux ; pas une coupure nette entre l'herbe et la pierre.
	float pied_roche = smoothstep(0.18, 0.3, roche_brut) * (1.0 - roche);
	vec3 gravier = mix(roche_fonce.rgb, terre.rgb, 0.5) * (0.8 + 0.4 * bruit(p.xz * 9.0));
	c = mix(c, gravier, pied_roche * smoothstep(0.35, 0.6, bruit(p.xz * 4.0 + 2.0) + 0.25) * 0.85);
	c_roche = mix(c_roche, mousse.rgb * 0.9, (1.0 - smoothstep(0.42, 0.6, roche_brut)) * smoothstep(0.5, 0.7, fbm(p.xz * 1.2 + 4.0)) * (1.0 - est_sable) * 0.7);
	c = mix(c, c_roche, roche);

	// Sous l'eau : sable clair et doux (vu à travers l'eau claire), pas la bande sombre du sable mouillé
	// (vue de haut, elle faisait comme un rebord de gâteau).
	float sous_eau = 1.0 - smoothstep(-0.9, -0.1, p.y - niveau_eau + (fbm(p.xz * 0.8) - 0.5) * 0.2);   // passage lent : pas de dents sur les triangles
	c = mix(c, mix(sable_sec.rgb, vec3(0.3, 0.42, 0.4), 0.5) * (0.8 - clamp(-(p.y - niveau_eau) * 0.14, 0.0, 0.5)), sous_eau);   // le fond s'assombrit avec la profondeur
	// Sous l'eau, le fond est lissé (normale vers le haut) : sinon les facettes du terrain font des carrés à travers l'eau.
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, sous_eau));
	ALBEDO = c;
	EMISSION = c * 0.04;
	// Caustiques douces sur le fond près du bord : un réseau de lignes claires qui ondule (deux couches qui se croisent).
	if (sous_eau > 0.01) {
		vec2 q1 = p.xz * 0.9 + vec2(TIME * 0.12, TIME * 0.07);
		vec2 q2 = p.xz * 1.3 - vec2(TIME * 0.09, -TIME * 0.11);
		float c1 = 1.0 - abs(bruit(q1) - 0.5) * 2.0;
		float c2 = 1.0 - abs(bruit(q2 + 4.0) - 0.5) * 2.0;
		float caust = pow(clamp(c1 * c2, 0.0, 1.0), 6.0);
		// Seulement là où l'eau a moins de 50 cm, et faibles : c'est la nuit, la lune éclaire peu (critique du tour :
		// à 0,5 on aurait dit une piscine éclairée). ÷3 puis ÷1,5 pour la nuit.
		float pres_bord = sous_eau * (1.0 - smoothstep(0.2, 0.5, -(p.y - niveau_eau)));
		EMISSION += vec3(0.3, 0.5, 0.55) * caust * pres_bord * 0.11;
	}
	float mouille = laisse * est_sable * m_humide;
	ROUGHNESS = mix(0.95, 0.18, mouille);   // le sable mouillé brille (il reflète la lune)
	SPECULAR = mix(0.3, 0.6, mouille);
}
