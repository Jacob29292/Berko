// Peinture du navire (A4 v2) : tuile peinte qui se répète à 512 px/m (UV), teinte propre à chaque planche (couleur
// de sommets), lumière peinte cuite (UV2 : creux foncés, arêtes éclaircies ; 0,5 = neutre), carte de normales pour
// les pièces uniques. Même recette que les matériaux de Blender (navire_textures_v2.py).
shader_type spatial;

uniform sampler2D tuile : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lumiere : hint_default_white, filter_linear_mipmap;
uniform sampler2D normale : hint_normal, filter_linear_mipmap;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;   // sculpture des tuiles (UV)
uniform bool avec_relief = false;
uniform bool stylise = false;      // maisons : rampe douce, ombre colorée, liseré
uniform bool avec_lumiere = false;
uniform bool avec_normale = false;
uniform bool vitre = false;        // carreaux : lueur du dedans de face, ciel de biais
global uniform float lueur_fenetres;
global uniform float ombre_jour;   // 1 le jour : l'ombre reçoit la lumière du ciel
uniform bool appareil = false;     // gros blocs de pierre taillée, un ton par bloc, joints creux, arêtes claires
uniform bool cylindre = false;
uniform bool coque = false;        // bordé du navire : virures inégales, joints, coulures, bas sali
varying vec3 pl; varying vec3 nl;
uniform float rugosite = 0.85;
uniform float translucide = 0.0;   // voiles : la lumière passe à travers la toile

float hb(vec2 p) { vec3 a = fract(vec3(p.xyx) * 0.1031); a += dot(a, a.yzx + 33.33); return fract((a.x + a.y) * a.z); }
float bb(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hb(i), hb(i + vec2(1, 0)), f.x), mix(hb(i + vec2(0, 1)), hb(i + vec2(1, 1)), f.x), f.y); }

void vertex() { pl = VERTEX; nl = NORMAL; }

void fragment() {
	vec3 c = texture(tuile, UV).rgb * COLOR.rgb * 1.087;
	if (avec_lumiere) {
		c *= texture(lumiere, UV2, -2.5).rgb * 2.0   /* gris (navire, kit) ou couleur cuite (maisons stylées) */;
	}
	if (appareil && abs(nl.y) < 0.6) {
		float l = cylindre && length(pl.xz) > 1.5 ? atan(pl.z, pl.x) * 4.2 : (abs(nl.x) > abs(nl.z) ? pl.z : pl.x);
		float ht = pl.y * 1.75 + 0.05 * sin(l * 1.3);
		float rg = floor(ht), v = fract(ht);
		float lo = l * (0.85 + 0.35 * hb(vec2(rg, 9.0))) + hb(vec2(rg, 2.0)) * 5.0 + 0.10 * sin(pl.y * 2.0 + rg);
		float bl = floor(lo), w = fract(lo);
		float t = hb(vec2(bl, rg)), t2 = hb(vec2(bl + 31.0, rg + 7.0));
		vec3 ton = mix(vec3(0.66, 0.64, 0.74), vec3(1.14, 1.04, 0.88), t);
		ton = mix(ton, vec3(1.28, 1.06, 0.78), step(0.84, t2) * 0.8);
		ton = mix(ton, vec3(0.74, 0.82, 0.66), step(t2, 0.10) * 0.7);
		c *= ton * 1.12;
		float bx = min(w, 1.0 - w) / 0.95, by = min(v, 1.0 - v) / 1.75;      // en mètres
		float bord = min(bx, by) + 0.022 * (bb(vec2(l, pl.y) * 7.0) - 0.5);
		c *= 0.86 + 0.16 * smoothstep(0.0, 0.16, bord);
		c *= 1.0 + 0.28 * smoothstep(0.80, 0.93, v) * smoothstep(0.035, 0.05, bord);      // arête du haut au jour
		c *= 1.0 - 0.26 * smoothstep(0.25, 0.05, v);
		c *= 1.0 - 0.62 * (1.0 - smoothstep(0.016, 0.036, bord));
		float ecl = smoothstep(0.66, 0.70, bb(vec2(l, pl.y) * 3.1 + bl));
		c *= 1.0 - 0.16 * ecl;
		c = mix(c, vec3(0.16, 0.22, 0.08), smoothstep(0.55, 0.75, bb(vec2(l * 0.8, pl.y * 0.6) + 5.0)) * (1.0 - smoothstep(0.5, 3.0, pl.y)) * 0.55);      // mousse au pied
	}
	if (coque && abs(nl.y) < 0.75) {
		float l = abs(nl.x) > abs(nl.z) ? pl.z : pl.x;
		float h = pl.y * 3.4 + 0.10 * sin(l * 0.9);      // virures de 30 cm, un peu ondulées
		float n = floor(h), fh = fract(h);
		float bout = fract(l * 0.24 + hb(vec2(n, 3.0)));      // abouts décalés tous les 4 m
		float pid = floor(l * 0.24 + hb(vec2(n, 3.0)));
		float t = hb(vec2(n, pid));
		c *= mix(vec3(0.80, 0.83, 0.90), vec3(1.10, 1.06, 0.98), t);
		c *= 0.90 + 0.18 * smoothstep(0.25, 0.95, fh);      // haut de planche clair, bas sombre
		float joint = 1.0 - smoothstep(0.03, 0.09, min(fh, 1.0 - fh)); joint = max(joint, 1.0 - smoothstep(0.004, 0.012, min(bout, 1.0 - bout)));
		c *= 1.0 - 0.45 * joint;
		float clou = 1.0 - smoothstep(0.018, 0.03, distance(vec2(min(bout, 1.0 - bout) * 4.1, (abs(fh - 0.5) - 0.22) * 0.3), vec2(0.12, 0.0)));
		c *= 1.0 - 0.55 * clou;
		float coul = smoothstep(0.56, 0.72, bb(vec2(l * 2.2, pl.y * 0.28))) * 0.8;      // coulures de sel et de rouille
		c = mix(c, c * vec3(0.72, 0.62, 0.52), coul * 0.55);
		float use = smoothstep(0.80, 0.84, bb(vec2(l * 1.1, pl.y * 7.0) + 7.0) * 0.6 + bb(vec2(l * 6.0, pl.y * 9.0)) * 0.4);      // peinture écaillée sur le bois
		c = mix(c, c * vec3(0.62, 0.5, 0.4), use * 0.8);
	}
	ALBEDO = c;
	ROUGHNESS = rugosite;
	if (avec_normale) {
		NORMAL_MAP = texture(normale, UV2).rgb;
	}
	if (avec_relief) {
		NORMAL_MAP = texture(relief, UV).rgb;
	}
	BACKLIGHT = vec3(translucide);
	if (vitre) {
		float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		vec2 uv = vec2(UV.x, 1.0 - UV.y) * 0.5;      // 0 à 1 sur toute la fenêtre
		vec2 recul = vec2(dot(VIEW, TANGENT), -dot(VIEW, BINORMAL)) / max(face, 0.25) * 0.28;      // la lampe est au fond de la pièce : elle glisse quand on bouge
		float d = length((uv - recul - vec2(0.52, 0.38)) * vec2(1.0, 1.1));
		vec3 piece = mix(vec3(1.0, 0.62, 0.22), vec3(0.2, 0.04, 0.03), smoothstep(0.0, 0.75, d));
		piece += vec3(1.0, 0.72, 0.3) * smoothstep(0.24, 0.0, d) * 0.5;
		float reflet = mix(0.16, 0.9, pow(1.0 - face, 1.6));
		ALBEDO = c * mix(1.0, reflet, lueur_fenetres);
		EMISSION = piece * (1.0 - reflet) * lueur_fenetres * 0.62;
		SPECULAR = 0.6;
	}
}

void light() {
	float n = dot(NORMAL, LIGHT);
	if (stylise) {
		float w = smoothstep(-0.12, 0.72, n) * ATTENUATION;
		float bord = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
		DIFFUSE_LIGHT += LIGHT_COLOR * (w + bord * w * 0.55) / PI;
		if (LIGHT_IS_DIRECTIONAL) {
			DIFFUSE_LIGHT += mix(vec3(0.20, 0.17, 0.34) * 0.22, vec3(0.50, 0.60, 0.95) * 0.26, ombre_jour) * (1.0 - w);   // l'ombre tire au bleu-violet, jamais au noir
		}
	} else {
		DIFFUSE_LIGHT += LIGHT_COLOR * clamp(n, 0.0, 1.0) * ATTENUATION / PI;
		DIFFUSE_LIGHT += LIGHT_COLOR * BACKLIGHT * clamp(-n, 0.0, 1.0) * ATTENUATION / PI;
	}
}
