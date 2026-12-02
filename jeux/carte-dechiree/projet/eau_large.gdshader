// Copie de navigx/navigx_ocean.gdshader pour le bassin d'essai (eau du large autour d'objets qui flottent).
// Changements : l'épaisseur d'eau est mesurée à la verticale, et le liseré d'écume du bord est fin. À reporter dans le kit si l'essai du voilier le confirme.
// Ajouté par Navigx : l'océan stylisé (look peint). Ne pas modifier : les réglages passent par NavigxOcean.
// Principes : vagues qui bougent vraiment (Gerstner), couleur claire et turquoise sur les crêtes et près du bord,
// bleu profond au large, écume en lignes peintes, reflet du ciel et éclat de la lune / du soleil.
shader_type spatial;
render_mode cull_disabled, depth_draw_always, specular_schlick_ggx, shadows_disabled;   // pas d'ombres portées sur l'eau : en gros pixels elles faisaient des carrés

uniform vec4 couleur_profonde : source_color = vec4(0.02, 0.12, 0.26, 1.0);
uniform vec4 couleur_claire : source_color = vec4(0.05, 0.55, 0.55, 1.0);
uniform vec4 couleur_ecume : source_color = vec4(0.85, 0.95, 1.0, 1.0);
uniform vec4 couleur_ciel : source_color = vec4(0.25, 0.35, 0.55, 1.0);
uniform float hauteur_vagues = 0.6;
uniform float longueur_vagues = 18.0;
uniform float vitesse = 1.0;
uniform float ecume = 1.0;
uniform float largeur_rivage = 2.5;
uniform float lueur = 0.6;
uniform float transparence_rivage = 0.45;   // 0 = opaque, 1 = on voit bien le fond près du bord
uniform float eclat_fond = 1.6;
uniform float clair_rivage = 1.0;   // force du turquoise de l'eau peu profonde (la nuit : faible, sinon « piscine éclairée »)
uniform float rugosite_min = 0.0;
uniform float rides_loin = 0.0;   // 1 la nuit : les rides lointaines dessinent la traînée de la lune ; 0 le jour : elles
                                  // s'effacent au loin (sinon, sous le soleil, elles grésillent en bande claire à l'horizon)
uniform vec4 teinte_fond : source_color = vec4(0.75, 0.95, 0.92, 1.0);   // teinte du fond vu à travers l'eau mince (la nuit : plus sombre)           // > 0 : reflets plus larges et regroupés (soleil bas : une traînée, pas des paillettes)             // luminosité du fond vu à travers l'eau (1 = sa vraie couleur teintée)
uniform sampler2D profondeur : hint_depth_texture, filter_linear;
uniform sampler2D ecran : hint_screen_texture, filter_linear;

varying vec3 pos_monde;
// Le faisceau d'un phare qui balaie la mer (NavigxLumiere.faisceau) : une bande de reflet qui suit son angle.
uniform vec4 faisceau_couleur : source_color = vec4(1.0, 0.86, 0.6, 1.0);
uniform vec3 faisceau_pos = vec3(0.0);
uniform vec2 faisceau_dir = vec2(0.0, 1.0);
uniform float faisceau_force = 0.0;
varying float crete;

vec3 gerstner(vec2 p, vec2 dir, float longueur, float raideur, float t, inout vec3 tangente, inout vec3 binormale) {
	float k = 6.28318 / longueur;
	float c = sqrt(9.8 / k);
	vec2 d = normalize(dir);
	float f = k * (dot(d, p) - c * t);
	float a = raideur / k;
	tangente += vec3(-d.x * d.x * raideur * sin(f), d.x * raideur * cos(f), -d.x * d.y * raideur * sin(f));
	binormale += vec3(-d.x * d.y * raideur * sin(f), d.y * raideur * cos(f), -d.y * d.y * raideur * sin(f));
	return vec3(d.x * a * cos(f), a * sin(f), d.y * a * cos(f));
}

// Bruit de gradient (dérivées continues) : le bruit de valeur faisait des carrés visibles dans les reflets.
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

void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * vitesse;
	vec3 tan = vec3(1.0, 0.0, 0.0);
	vec3 bin = vec3(0.0, 0.0, 1.0);
	float r = clamp(hauteur_vagues / longueur_vagues * 6.0, 0.0, 0.9);
	// Vu de haut ou de loin, le maillage de la mer (en anneaux autour de la caméra) échantillonne trop peu les vagues :
	// elles se replient en rayons et en damier. On les aplatit avec la distance à la caméra, les petites d'abord.
	float dcam = length(p - CAMERA_POSITION_WORLD);
	float loin_g = 1.0 - smoothstep(110.0, 380.0, dcam);
	float loin_p = 1.0 - smoothstep(50.0, 200.0, dcam);
	// Vu d'en haut, les deux grandes houles croisées dessinaient un damier : on les efface aussi avec la hauteur du regard.
	float de_haut = smoothstep(18.0, 70.0, CAMERA_POSITION_WORLD.y - p.y);
	loin_g *= 1.0 - 0.95 * de_haut; loin_p *= 1.0 - 0.7 * de_haut;
	vec3 dep = vec3(0.0);
	// 6 vagues aux directions et longueurs sans rapport simple entre elles : pas de motif en damier vu de haut.
	dep += gerstner(p.xz, vec2(0.956, 0.292), longueur_vagues, r * 0.45 * loin_g, t, tan, bin);
	dep += gerstner(p.xz, vec2(-0.191, 0.982), longueur_vagues * 0.731, r * 0.3 * loin_g, t, tan, bin);
	dep += gerstner(p.xz, vec2(-0.731, -0.682), longueur_vagues * 0.473, r * 0.22 * loin_p, t, tan, bin);
	dep += gerstner(p.xz, vec2(0.857, -0.515), longueur_vagues * 0.317, r * 0.16 * loin_p, t, tan, bin);
	dep += gerstner(p.xz, vec2(0.515, 0.857), longueur_vagues * 0.193, r * 0.1 * loin_p, t, tan, bin);
	dep += gerstner(p.xz, vec2(-0.921, 0.391), longueur_vagues * 0.131, r * 0.07 * loin_p, t, tan, bin);
	p += dep;
	crete = clamp(dep.y / max(hauteur_vagues, 0.01) * 0.5 + 0.5 - 0.22 * de_haut, 0.0, 1.0);
	pos_monde = p;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
	NORMAL = normalize(mat3(inverse(MODEL_MATRIX)) * normalize(cross(bin, tan)));
}

void fragment() {
	// Profondeur d'eau sous ce point (bord de l'île = peu profond).
	float z = texture(profondeur, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 fond = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, z) * 2.0 - 1.0, 1.0);
#else
	vec4 fond = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
#endif
	fond.xyz /= fond.w;
	// Eau du large (bassin d'essai) : l'épaisseur est la profondeur VERTICALE sous la surface (et non la distance le long
	// du regard). Sur la face immergée d'un objet qui flotte, la distance le long du regard reste petite : toute la
	// partie sous l'eau devenait de l'écume blanche. À la verticale, l'écume ne fait qu'un liseré à la ligne de flottaison.
	vec3 fond_monde = (INV_VIEW_MATRIX * vec4(fond.xyz, 1.0)).xyz;
	float epaisseur = clamp(pos_monde.y - fond_monde.y, 0.0, 100.0);
	float ep_vraie = epaisseur;
	float rivage = 1.0 - smoothstep(0.0, largeur_rivage, epaisseur);
	// Vu de très haut, la profondeur lue à l'écran perd sa précision : rivage, transparence et liseré faisaient des
	// stries en rayons. On les éteint avec la distance.
	float pres = 1.0 - smoothstep(180.0, 420.0, length(VERTEX));
	rivage *= pres;
	epaisseur = mix(100.0, epaisseur, pres);

	// Petites rides qui bougent : la lune et les lanternes y accrochent des reflets (sinon l'eau calme est un aplat).
	vec2 rp = pos_monde.xz * 1.3;
	float eps = 0.15;
	float r0 = bruit(rp + vec2(TIME * 0.4, TIME * 0.25)) + bruit(rp * 2.3 - vec2(TIME * 0.3, -TIME * 0.5)) * 0.5;
	float rx = bruit(rp + vec2(eps, 0.0) + vec2(TIME * 0.4, TIME * 0.25)) + bruit((rp + vec2(eps, 0.0)) * 2.3 - vec2(TIME * 0.3, -TIME * 0.5)) * 0.5;
	float rz = bruit(rp + vec2(0.0, eps) + vec2(TIME * 0.4, TIME * 0.25)) + bruit((rp + vec2(0.0, eps)) * 2.3 - vec2(TIME * 0.3, -TIME * 0.5)) * 0.5;
	vec3 ride = vec3(r0 - rx, 0.0, r0 - rz) / eps;
	// Plus loin, les rides comptent davantage : la lune y dessine une traînée de paillettes au lieu d'un aplat.
	float dist_vue = length(VERTEX);
	float force_ride = mix(0.07, 0.22, smoothstep(15.0, 120.0, dist_vue));
	// Au loin, plus petites que le pixel : on les efface (sauf la nuit, pour la traînée de lune).
	force_ride *= mix(1.0 - smoothstep(45.0, 160.0, dist_vue), 1.0, rides_loin);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(ride * force_ride, 0.0)).xyz);
	vec3 vue = normalize(-VERTEX);
	float fresnel = pow(1.0 - clamp(dot(NORMAL, vue), 0.0, 1.0), 4.0);
	// Rasant et loin, le reflet du ciel faisait de grandes taches blanches sur la houle : on l'adoucit (la brume prend
	// le relais, plus bas).
	fresnel *= mix(1.0 - 0.75 * smoothstep(100.0, 500.0, dist_vue), 1.0, rides_loin);

	// Couleur peinte : profond -> turquoise sur les crêtes et près du bord.
	float clair = clamp(crete * 0.8 * (1.0 - 0.6 * smoothstep(60.0, 300.0, length(VERTEX))) + rivage * 0.55 * clair_rivage, 0.0, 1.0);
	vec3 c = mix(couleur_profonde.rgb, couleur_claire.rgb, clair);
	// Grandes plages peintes (courants, fonds) : de loin, la mer n'est plus un aplat.
	float plages = bruit(pos_monde.xz * 0.011 + vec2(TIME * 0.006, 0.0)) * 0.65 + bruit(pos_monde.xz * vec2(0.031, 0.019)) * 0.35;
	c *= mix(1.0, 0.72 + 0.56 * smoothstep(0.35, 0.65, plages), smoothstep(40.0, 160.0, dist_vue) * (1.0 - smoothstep(900.0, 2200.0, dist_vue)));
	// Haut-fond : lagon turquoise qui suit le fond, en trois paliers peints, puis le bleu du large.
	float pal = ep_vraie + (bruit(pos_monde.xz * 0.16) - 0.5) * 2.2 + (bruit(pos_monde.xz * 0.6 + TIME * 0.05) - 0.5) * 0.5;
	float lagon = 1.0 - smoothstep(0.5, 6.4, pal);
	float vue_ok = 1.0 - smoothstep(700.0, 1100.0, dist_vue);
	c = mix(c, vec3(0.03, 0.44, 0.60), (1.0 - smoothstep(5.2, 6.6, pal)) * 0.75 * vue_ok * clair_rivage);
	c = mix(c, vec3(0.06, 0.62, 0.64), (1.0 - smoothstep(3.0, 3.9, pal)) * 0.75 * vue_ok * clair_rivage);
	c = mix(c, vec3(0.30, 0.82, 0.74), (1.0 - smoothstep(0.9, 1.7, pal)) * 0.7 * vue_ok * clair_rivage);
	c = mix(c, couleur_ciel.rgb, fresnel * 0.55 * (1.0 - smoothstep(300.0, 2500.0, length(VERTEX)) * 0.8));
	// Brume du large : vers l'horizon, l'eau prend doucement la couleur du ciel (pas de bande nette).
	c = mix(c, couleur_ciel.rgb, smoothstep(150.0, 1400.0, dist_vue) * 0.65 * (1.0 - rides_loin * 0.5));

	// Écume : sur les crêtes et le long du rivage, en lignes irrégulières.
	vec2 q = pos_monde.xz * 0.35 + vec2(TIME * 0.05, TIME * 0.03);
	float n = bruit(q * 3.0) * 0.6 + bruit(q * 7.0) * 0.4;
	// Sur les crêtes : de fines traînées étirées dans le sens des vagues (pas des taches).
	float trainee = bruit(vec2(pos_monde.x * 0.9 + pos_monde.z * 0.3, pos_monde.z * 0.12) + TIME * 0.05);
	float e_crete = smoothstep(0.9, 0.99, crete + trainee * 0.12) * smoothstep(0.35, 0.7, trainee);
	e_crete *= 1.0 - smoothstep(70.0, 260.0, length(VERTEX));   // au loin, les traînées d'écume grésillaient en blanc
	float bande = sin((epaisseur - TIME * 0.6) * 4.0) * 0.5 + 0.5;
	float e_rivage = rivage * smoothstep(0.6, 0.9, n + bande * 0.3 + rivage * 0.2) * 0.35 * clair_rivage;
	// La ligne d'écume du bord : là où l'eau touche le sable, les rochers ou les pilotis ; elle monte et redescend
	// avec la vague qui arrive (pas une bande fixe).
	float va_et_vient = 0.18 + 0.16 * sin(TIME * 0.55 + pos_monde.x * 0.08 + pos_monde.z * 0.05);
	// Au large : un liseré fin (quelques centimètres) à la ligne de flottaison, qui respire avec la houle.
	float e_bord = (1.0 - smoothstep(0.0, 0.04 + va_et_vient * 0.12, epaisseur)) * smoothstep(0.25, 0.6, n + 0.3);
	// Vaguelettes du bord : deux rouleaux peints qui avancent vers la terre, coupés par le bruit.
	float roul = fract(pal * 0.55 + TIME * 0.09);
	float e_roul = smoothstep(0.80, 0.88, roul) * (1.0 - smoothstep(0.94, 1.0, roul)) * smoothstep(0.42, 0.56, bruit(pos_monde.xz * 0.45 + 4.0)) * (1.0 - smoothstep(2.4, 3.6, pal)) * (1.0 - smoothstep(160.0, 420.0, dist_vue)) * clair_rivage;
	e_bord = max(e_bord, e_roul * 0.8);
	float e = clamp((e_crete + e_rivage + e_bord) * ecume, 0.0, 1.0);
	c = mix(c, couleur_ecume.rgb, e);

	// Près du bord, on voit le fond À TRAVERS l'eau : la couleur du fond passe par l'émission (elle n'est pas
	// éclairée une deuxième fois, sinon l'eau peu profonde devient un aplat clair « de glace »), teintée de turquoise
	// et assombrie avec la profondeur.
	vec3 dessous = texture(ecran, SCREEN_UV + NORMAL.xz * 0.012).rgb;
	float profond = smoothstep(0.0, largeur_rivage * 1.6, epaisseur);
	vec3 teinte_fond_ici = mix(teinte_fond.rgb, couleur_claire.rgb * 1.2, profond);
	float transp = rivage * rivage * transparence_rivage * (1.0 - clamp(e_bord + e_crete, 0.0, 1.0));   // transparent seulement là où c'est vraiment peu profond
	ALBEDO = c * (1.0 - transp);
	EMISSION = dessous * teinte_fond_ici * eclat_fond * transp * (1.0 - profond * 0.6)
		+ (couleur_claire.rgb * clair * lueur * 0.25 + couleur_ecume.rgb * e * 0.08) * (1.0 - transp);
	if (faisceau_force > 0.0) {
		vec2 vf = pos_monde.xz - faisceau_pos.xz;
		float df = length(vf);
		float axe = abs(dot(vf / max(df, 0.001), normalize(faisceau_dir)));   // les deux faisceaux, dos à dos
		// Largeur réelle autour du rayon (en mètres, pas en angle : sinon la bande s'élargit au premier plan).
		vec2 dn = normalize(faisceau_dir);
		float perp = length(vf - dn * dot(vf, dn));
		float bande = (1.0 - smoothstep(0.6, 2.2 + df * 0.02, perp)) * step(0.0, axe - 0.5) * smoothstep(15.0, 40.0, df) * (1.0 - smoothstep(50.0, 150.0, df));
		// Des paillettes cassées qui suivent les vaguelettes, comme le reflet de la lune (vérifié à l'image : en aplat, le
		// reflet faisait une dalle chaude). Blanc-jaune pâle, et seulement sur les sommets des rides.
		float paillette = smoothstep(0.69, 0.84, r0 * 0.45 + bruit(pos_monde.xz * 11.0 + vec2(TIME * 1.1, -TIME * 0.7)) * 0.55);
		EMISSION += vec3(1.0, 0.97, 0.86) * bande * paillette * faisceau_force * 2.2 * (1.0 - e);
	}
	ROUGHNESS = mix(mix(0.08, 0.04, smoothstep(20.0, 120.0, length(VERTEX))), 0.9, e);
	// Très loin, presque plus de reflet : la mer se fond dans le ciel à l'horizon (sinon une bande claire nette).
	float tres_loin = smoothstep(300.0, 2500.0, length(VERTEX));
	SPECULAR = mix(0.75, 0.15, tres_loin);
	SPECULAR *= mix(1.0 - 0.85 * smoothstep(60.0, 300.0, length(VERTEX)), 1.0, rides_loin);
	// Près du bord (eau peu profonde), les reflets de la lune sur les petites vagues faisaient un filet blanc
	// « piscine éclairée » (critique du tour) : reflets plus doux et plus faibles là où l'eau est mince.
	float mince = rivage * (1.0 - profond);
	ROUGHNESS = mix(ROUGHNESS, 0.45, mince);
	ROUGHNESS = max(ROUGHNESS, rugosite_min);
	SPECULAR *= 1.0 - 0.7 * mince;
	METALLIC = 0.0;
}
