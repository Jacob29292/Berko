// Ajouté par Navigx : peint tous les modèles du jeu dans le même style. Ne pas modifier.
shader_type spatial;
render_mode specular_disabled;

uniform sampler2D texture_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 albedo : source_color = vec4(1.0);
uniform bool a_texture = false;
uniform bool a_couleurs = false;   // couleurs par sommet (maillages fusionnés des kits de construction), en sRGB
uniform vec2 uv_echelle = vec2(1.0);
uniform vec2 uv_decalage = vec2(0.0);
uniform float paliers = 0.0;        // 0 = ombres douces ; 1, 2, 3 = ombres en aplats
uniform float douceur = 0.05;       // largeur du bord des ombres en aplats
instance uniform float lisere_lune = 0.0;   // personnages (NavigxLumiere.contour_personnages) : terme de bord des lumières
uniform float unifier = 0.0;        // 0 à 1 : ramène les couleurs vers la palette
uniform float niveaux = 0.0;        // 0 = toutes les couleurs ; 4 à 8 = rétro
uniform float bord = 0.15;          // lumière de bord
uniform vec4 ombre : source_color = vec4(0.5, 0.52, 0.62, 1.0);
uniform vec3 palette[8];
uniform int palette_n = 0;
uniform float desature = 0.0;
uniform float pinceau = 0.0;      // 0 à 1 : look peint à la main (coups de pinceau dans les couleurs et au bord des ombres)
varying vec3 position_monde;     // 0 à 1 : enlève de la couleur (écorces trop rouges au coucher de soleil)

// Estompé en trame (NavigxStyle.estomper) : on voit à travers sans les défauts du vrai transparent.
uniform float fondu = 0.0;
bool estompe(vec2 px) {
	if (fondu <= 0.0) return false;
	int x = int(mod(px.x, 4.0));
	int y = int(mod(px.y, 4.0));
	int bayer[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return fondu * 16.0 > float(bayer[y * 4 + x]) + 0.5;
}

float hasard(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }
float bruit(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hasard(i), hasard(i + vec3(1,0,0)), f.x), mix(hasard(i + vec3(0,1,0)), hasard(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(hasard(i + vec3(0,0,1)), hasard(i + vec3(1,0,1)), f.x), mix(hasard(i + vec3(0,1,1)), hasard(i + vec3(1,1,1)), f.x), f.y), f.z);
}
// Des traits allongés, comme un pinceau large : bruit étiré dans une direction.
float trait(vec3 p) { return bruit(p * vec3(1.0, 5.0, 1.0)) * 0.6 + bruit(p * 2.3 + 7.1) * 0.4; }

void vertex() {
	position_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec3 vers_palette(vec3 c) {
	if (palette_n < 1 || unifier <= 0.0) return c;
	float meilleur = 100000.0;
	vec3 choix = c;
	for (int i = 0; i < 8; i++) {
		if (i < palette_n) {
			vec3 p = palette[i];
			float d = dot(c - p, c - p);
			if (d < meilleur) { meilleur = d; choix = p; }
		}
	}
	float l0 = dot(c, vec3(0.299, 0.587, 0.114));
	float l1 = max(dot(choix, vec3(0.299, 0.587, 0.114)), 0.001);
	// Seules les couleurs déjà proches de la palette s'en rapprochent.
	return mix(c, clamp(choix * (l0 / l1), 0.0, 1.0), unifier * exp(-meilleur * 6.0));
}

void fragment() {
	if (estompe(FRAGCOORD.xy)) discard;
	vec4 t = a_texture ? texture(texture_albedo, UV * uv_echelle + uv_decalage) : vec4(1.0);
	vec3 cs = a_couleurs ? pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2)) : vec3(1.0);
	vec3 c = vers_palette(t.rgb * albedo.rgb * cs);
	c = mix(c, vec3(dot(c, vec3(0.299, 0.587, 0.114))), desature);
	if (niveaux >= 2.0) c = floor(c * niveaux + 0.5) / niveaux;
	if (pinceau > 0.0) {
		// Variations peintes : un peu plus clair ou plus chaud par endroits, jamais de bruit fin (pas de grain).
		float t1 = trait(position_monde * 1.7);
		c *= 1.0 + (t1 - 0.5) * 0.16 * pinceau;
		c = mix(c, c * vec3(1.06, 1.0, 0.92), smoothstep(0.55, 0.8, bruit(position_monde * 0.35)) * pinceau);
	}
	ALBEDO = c;
	RIM = lisere_lune;
	RIM_TINT = 0.0;
	ROUGHNESS = 1.0;
}

void light() {
	// Paliers calculés sur la forme seulement ; les ombres portées sont adoucies à part (sinon : du grain).
	float ndl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	// Bord d'ombre irrégulier, comme peint au pinceau (on bouge la limite, pas la couleur).
	if (pinceau > 0.0) ndl = clamp(ndl + (trait(position_monde * 3.1) - 0.5) * 0.35 * pinceau, 0.0, 1.0);
	float l = ndl;
	if (paliers >= 1.0) {
		float x = ndl * paliers;
		l = (floor(x) + smoothstep(0.5 - douceur, 0.5 + douceur, fract(x))) / paliers;
	}
	float portee = smoothstep(0.15, 0.85, ATTENUATION);
	l *= portee;
	ndl *= portee;
	vec3 teinte = mix(ombre.rgb * 0.45, vec3(1.0), l);
	// La couleur du soleil teinte moins fort les objets (sinon les bruns virent au rouge au coucher de soleil).
	vec3 soleil = mix(vec3(dot(LIGHT_COLOR, vec3(0.299, 0.587, 0.114))), LIGHT_COLOR, 0.6);
	DIFFUSE_LIGHT += teinte * soleil / PI;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0) * bord * ndl;
	DIFFUSE_LIGHT += rim * LIGHT_COLOR / PI;
}
