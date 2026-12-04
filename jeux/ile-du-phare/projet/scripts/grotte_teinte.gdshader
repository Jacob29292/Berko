// L'entrée de grotte (modèle acheté) : on garde son dessin (l'ouverture sombre peinte dans la texture) mais on
// remplace ses couleurs bleues par le gris chaud ocre des falaises de l'île, avec un peu de mousse sur les dessus.
shader_type spatial;
uniform sampler2D texture_albedo : source_color, filter_linear_mipmap;
uniform vec4 chaud : source_color = vec4(0.7, 0.58, 0.44, 1.0);
uniform vec4 mousse : source_color = vec4(0.3, 0.42, 0.24, 1.0);
varying vec3 n_monde;
void vertex() { n_monde = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); }
void fragment() {
	vec3 t = texture(texture_albedo, UV).rgb;
	float l = clamp(dot(t, vec3(0.3, 0.55, 0.15)), 0.0, 1.0);
	// Le dessus du modèle est peint très sombre : vu d'en haut, il faisait une galette noire (critique du tour).
	// Sur les faces tournées vers le ciel on remonte le sombre (l'ouverture, elle, est sur des faces verticales).
	l = mix(l, max(l, 0.5), smoothstep(0.45, 0.8, n_monde.y));
	vec3 c = chaud.rgb * clamp(pow(l, 0.85) * 1.5, 0.0, 1.2);
	c = mix(c, mousse.rgb * (0.6 + l), smoothstep(0.6, 0.9, n_monde.y) * 0.6);
	ALBEDO = c;
	EMISSION = c * 0.06;
	ROUGHNESS = 0.92;
}
