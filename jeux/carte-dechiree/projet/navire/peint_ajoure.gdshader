// Peinture du navire (A4 v2) : tuile peinte qui se répète à 512 px/m (UV), teinte propre à chaque planche (couleur
// de sommets), lumière peinte cuite (UV2 : creux foncés, arêtes éclaircies ; 0,5 = neutre), carte de normales pour
// les pièces uniques. Même recette que les matériaux de Blender (navire_textures_v2.py).
// Variante ajourée (filets) : les mailles vides de la tuile sont transparentes, vue des deux côtés.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D tuile : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lumiere : hint_default_white, filter_linear_mipmap;
uniform sampler2D normale : hint_normal, filter_linear_mipmap;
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
	BACKLIGHT = vec3(translucide);
}
