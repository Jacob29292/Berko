// Kit Navigx — l'eau d'une rivière qui coule (NavigxRiviere). UV.x = distance le long du lit (m), UV.y = 0..1 en
// travers ; UV2.x = pente du lit à cet endroit (une chute, des rapides). Bruit à gradients (jamais de carrés) ;
// traînées étirées qui descendent le courant, plus vives aux rapides ; écume au pied des chutes et autour des rochers
// (rochers[]) ; bords plus sombres (l'ombre des berges) ; eau presque opaque. Rien à calculer côté jeu.
shader_type spatial;
render_mode cull_disabled, depth_draw_always, specular_schlick_ggx, shadows_disabled;

uniform vec4 profonde : source_color = vec4(0.05, 0.17, 0.19, 1.0);
uniform vec4 claire : source_color = vec4(0.16, 0.36, 0.35, 1.0);
uniform vec4 ecume : source_color = vec4(0.85, 0.9, 0.88, 1.0);
uniform float vitesse = 0.8;        // m/s le long du lit
uniform float opacite = 0.97;
uniform vec4 rochers[8];            // xyz = position d'un rocher dans l'eau, w = rayon (0 = aucun)
uniform vec4 rochers_lit[8];        // le même rocher dans le lit : x = distance le long, y = UV.y, z = rayon
uniform sampler2D tex_profondeur : hint_depth_texture, filter_nearest;
uniform float bord_doux = 0.25;     // m : l'eau s'efface sur cette profondeur au bord (rive lisse, jamais le polygone du sol)
uniform float demi_largeur = 3.1;   // demi-largeur du ruban (m) : UV.y -> mètres

varying vec3 pos_monde;
varying float pente;

vec2 grad(vec2 i) {
	float a = fract(sin(dot(i, vec2(127.1, 311.7))) * 43758.5453) * 6.2831853;
	return vec2(cos(a), sin(a));
}
float bruit(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float a = dot(grad(i), f); float b = dot(grad(i + vec2(1, 0)), f - vec2(1, 0));
	float c = dot(grad(i + vec2(0, 1)), f - vec2(0, 1)); float d = dot(grad(i + vec2(1, 1)), f - vec2(1, 1));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y) * 0.5 + 0.5;
}

void vertex() {
	pos_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	pente = UV2.x;
}

void fragment() {
	float travers = abs(UV.y - 0.5) * 2.0;                 // 0 au milieu, 1 au bord
	// Même vitesse partout : une vitesse par morceau du ruban décalait le motif à chaque jointure (on voyait les
	// triangles de près) ; les rapides se lisent par plus de traînées, pas par un défilement plus rapide.
	float v = vitesse;
	float s = UV.x - TIME * v;
	// Le courant : des traînées étirées le long du lit (beaucoup plus longues que larges), deux couches.
	float t1 = bruit(vec2(s * 0.45, UV.y * 7.0)) * 0.65 + bruit(vec2(s * 1.2, UV.y * 16.0 + 4.0)) * 0.35;
	float t2 = bruit(vec2((UV.x - TIME * v * 1.5) * 0.8, UV.y * 12.0 + 9.0));
	float trainees = smoothstep(0.6 - min(pente, 0.3) * 0.6, 0.78, t1 * 0.55 + t2 * 0.45);
	// Écume : au pied des chutes (pente) et autour des rochers.
	// Au pied d'une chute : des bouillons en traînées (vérifié à l'image : en aplat, la chute faisait une dalle blanche).
	// Fines traînées étirées le long du courant (vérifié à l'image : en taches, la pente faisait un plat tacheté).
	float bouillon = bruit(vec2((UV.x - TIME * v * 2.0) * 0.8, UV.y * 18.0 + 2.0)) * 0.7 + bruit(vec2((UV.x - TIME * v * 2.6) * 2.0, UV.y * 30.0)) * 0.3;
	float e_chute = smoothstep(0.1, 0.3, pente) * smoothstep(0.6, 0.74, bouillon) * 0.75;
	float e_roc = 0.0;
	for (int k = 0; k < 8; k++) {
		if (rochers[k].w <= 0.0) continue;
		// Un liseré fin collé au rocher, puis le sillage : de fines traînées qui partent vers l'aval et s'effilochent
		// (critique DA : des flaques blanches en taches autour des rochers).
		float d = length(pos_monde.xz - rochers[k].xz) - rochers[k].w * 0.7;   // la partie du rocher qui sort de l'eau
		float lisere = (1.0 - smoothstep(0.0, 0.14, abs(d))) * smoothstep(0.35, 0.55, bruit(pos_monde.xz * 6.0 + vec2(0.0, TIME * 2.0)));
		float ds = UV.x - rochers_lit[k].x;                              // > 0 : en aval
		float dy = (UV.y - rochers_lit[k].y) * demi_largeur * 2.0;       // m en travers
		float rr = rochers_lit[k].z;
		float l_sillage = 3.0 + rr * 4.0;
		float dans = smoothstep(-rr * 0.6, 0.0, ds) * (1.0 - smoothstep(l_sillage * 0.4, l_sillage, ds));
		float w = rr * (0.6 + ds * 0.1);                                // le sillage s'ouvre un peu
		float bord = (1.0 - smoothstep(0.0, 0.07 + ds * 0.015, abs(abs(dy) - w))) * 0.75;   // deux traînées sur les bords
		float fines = smoothstep(0.62, 0.8, bruit(vec2((ds - TIME * v * 1.3) * 0.9, dy * 9.0)));   // brins au milieu
		float milieu = (1.0 - smoothstep(w * 0.6, w, abs(dy))) * fines;
		float casse = smoothstep(0.3, 0.6, bruit(vec2((ds - TIME * v) * 1.6, dy * 4.0 + 3.0)));      // traînées coupées
		e_roc = max(e_roc, max(lisere * 0.9, (bord * 0.85 + milieu * 0.6) * casse * dans));
	}
	float mousse = clamp(trainees * 0.35 + e_chute + e_roc, 0.0, 1.0);
	vec3 c = mix(profonde.rgb, claire.rgb, (1.0 - travers) * 0.5 + t1 * 0.25);
	c *= 1.0 - smoothstep(0.55, 1.0, travers) * 0.45;         // bords sombres : l'ombre des berges
	c = mix(c, ecume.rgb, mousse);
	ALBEDO = c;
	EMISSION = c * 0.3 + ecume.rgb * mousse * 0.08;
	ROUGHNESS = 0.42 + mousse * 0.4;   // reflets flous : nets, ils faisaient des taches sombres en marches
	SPECULAR = 0.25;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4((t1 - 0.5) * 0.08, 0.0, (t2 - 0.5) * 0.08, 0.0)).xyz);
	// Le bord : la profondeur d'eau au pixel (sol derrière l'eau − surface). Une ligne d'écume fine au ras de la rive,
	// puis l'eau s'efface doucement : le bord suit le sol au pixel près, pas les triangles du terrain.
	float zs = texture(tex_profondeur, SCREEN_UV).r;
	vec4 v_fond = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, zs, 1.0);
	float prof = (-v_fond.z / v_fond.w) - (-VERTEX.z);
	float rive = 1.0 - smoothstep(0.0, bord_doux, prof);
	ALBEDO = mix(ALBEDO, ecume.rgb, rive * 0.55 * smoothstep(0.3, 0.6, bruit(pos_monde.xz * 4.0 + vec2(TIME * 0.3, 0.0))));
	ALPHA = mix(opacite, 1.0, mousse) * (1.0 - smoothstep(0.93, 1.0, travers) * 0.5) * smoothstep(0.0, bord_doux * 0.5, prof);
}
