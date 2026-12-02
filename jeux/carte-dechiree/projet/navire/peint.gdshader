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
uniform float rugosite = 0.85;
uniform float translucide = 0.0;   // voiles : la lumière passe à travers la toile

void fragment() {
	vec3 c = texture(tuile, UV).rgb * COLOR.rgb * 1.087;
	if (avec_lumiere) {
		c *= texture(lumiere, UV2).rgb * 2.0   /* gris (navire, kit) ou couleur cuite (maisons stylées) */;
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
