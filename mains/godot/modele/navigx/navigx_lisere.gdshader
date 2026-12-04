// Kit Navigx — liseré des personnages en post-traitement (NavigxLumiere.lisere_personnages) : un trait fin bleu pâle
// juste À L'EXTÉRIEUR de la silhouette, du côté de la lune, sans toucher les faces. Le masque (silhouette) vient d'un
// SubViewport qui ne rend que la couche « personnages ».
shader_type canvas_item;
render_mode blend_add, unshaded;

uniform sampler2D masque : filter_linear;
uniform vec4 couleur : source_color = vec4(0.62, 0.74, 1.0, 1.0);
uniform float force = 0.55;
uniform vec2 cote = vec2(-0.6, -0.8);     // direction écran vers la lune (le liseré se pose de ce côté)
uniform float epaisseur = 1.6;            // en pixels

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE * epaisseur;
	float ici = texture(masque, SCREEN_UV).a;
	// Dehors, et la silhouette est juste à côté, du côté opposé à la lune (le liseré borde le côté éclairé).
	float pres = 0.0;
	vec2 d = normalize(cote);
	for (int k = 1; k <= 2; k++) {
		pres = max(pres, texture(masque, SCREEN_UV - d * px * float(k)).a);
		pres = max(pres, texture(masque, SCREEN_UV - (d + vec2(d.y, -d.x) * 0.6) * px * float(k)).a * 0.7);
		pres = max(pres, texture(masque, SCREEN_UV - (d - vec2(d.y, -d.x) * 0.6) * px * float(k)).a * 0.7);
	}
	float trait = clamp(pres - ici, 0.0, 1.0);
	COLOR = vec4(couleur.rgb * trait * force, 1.0);
}
