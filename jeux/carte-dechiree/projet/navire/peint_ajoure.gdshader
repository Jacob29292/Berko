// Peinture du navire (A4 v2) : tuile peinte qui se répète à 512 px/m (UV), teinte propre à chaque planche (couleur
// de sommets), lumière peinte cuite (UV2 : creux foncés, arêtes éclaircies ; 0,5 = neutre), carte de normales pour
// les pièces uniques. Même recette que les matériaux de Blender (navire_textures_v2.py).
// Variante ajourée (filets) : les mailles vides de la tuile sont transparentes, vue des deux côtés.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D tuile : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lumiere : hint_default_white, filter_linear_mipmap;
uniform sampler2D normale : hint_normal, filter_linear_mipmap;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;   // sculpture des tuiles (UV)
uniform bool avec_relief = false;
uniform bool stylise = false;      // maisons : rampe douce, ombre colorée, liseré
uniform bool avec_lumiere = false;
uniform bool avec_normale = false;
uniform float rugosite = 0.85;
uniform float translucide = 0.0;   // voiles : la lumière passe à travers la toile

void fragment() {
	vec4 t = texture(tuile, UV);
	ALPHA = t.a; ALPHA_SCISSOR_THRESHOLD = 0.35;
	vec3 c = t.rgb * COLOR.rgb * 1.087;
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
}

void light() {
	float n = dot(NORMAL, LIGHT);
	if (stylise) {
		float w = smoothstep(-0.12, 0.72, n) * ATTENUATION;
		float bord = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
		DIFFUSE_LIGHT += LIGHT_COLOR * (w + bord * w * 0.55) / PI;
		if (LIGHT_IS_DIRECTIONAL) {
			DIFFUSE_LIGHT += vec3(0.20, 0.17, 0.34) * (1.0 - w) * 0.22;   // l'ombre tire au bleu-violet, jamais au noir
		}
	} else {
		DIFFUSE_LIGHT += LIGHT_COLOR * clamp(n, 0.0, 1.0) * ATTENUATION / PI;
		DIFFUSE_LIGHT += LIGHT_COLOR * BACKLIGHT * clamp(-n, 0.0, 1.0) * ATTENUATION / PI;
	}
}
