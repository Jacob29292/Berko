// Kit Navigx — l'eau d'une rivière qui coule (NavigxRiviere). UV.x = distance le long du lit (m), UV.y = 0..1 en
// travers. Traînées d'écume étirées qui descendent le courant, plus vives aux rapides et près des berges, eau plus
// sombre au milieu (profondeur), reflets doux. Rien à calculer côté jeu.
shader_type spatial;
render_mode cull_disabled, depth_draw_always, specular_schlick_ggx;

uniform vec4 profonde : source_color = vec4(0.06, 0.2, 0.22, 1.0);
uniform vec4 claire : source_color = vec4(0.2, 0.42, 0.4, 1.0);
uniform vec4 ecume : source_color = vec4(0.82, 0.88, 0.85, 1.0);
uniform float vitesse = 0.8;        // m/s le long du lit
uniform float opacite = 0.96;

float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float bruit(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	float travers = abs(UV.y - 0.5) * 2.0;                 // 0 au milieu, 1 au bord
	float s = UV.x - TIME * vitesse;
	// Traînées étirées dans le sens du courant (deux couches à des vitesses différentes).
	float t1 = bruit(vec2(s * 0.35, UV.y * 6.0)) * 0.6 + bruit(vec2(s * 0.9, UV.y * 13.0)) * 0.4;
	float t2 = bruit(vec2((UV.x - TIME * vitesse * 1.6) * 0.6, UV.y * 11.0 + 3.0));
	float trainees = smoothstep(0.62, 0.85, t1 * 0.6 + t2 * 0.4);
	float bord = smoothstep(0.65, 0.98, travers);
	vec3 c = mix(profonde.rgb, claire.rgb, travers * 0.7 + t1 * 0.2);
	c = mix(c, ecume.rgb, clamp(trainees * 0.45 + bord * smoothstep(0.4, 0.8, t2) * 0.6, 0.0, 1.0));
	ALBEDO = c;
	// Un peu de lumière propre (sarcelle) : au crépuscule, sinon le ciel rose la teint en lilas et elle passe pour un chemin.
	EMISSION = c * 0.35 + ecume.rgb * trainees * 0.12;
	// Peu de reflet du ciel (vérifié à l'image : au crépuscule, la rivière reflétait le ciel rose et passait pour un
	// chemin sec) ; elle se lit par sa couleur sombre et ses traînées qui bougent.
	ROUGHNESS = 0.3 + trainees * 0.4;
	SPECULAR = 0.25;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4((t1 - 0.5) * 0.25, 0.0, (t2 - 0.5) * 0.25, 0.0)).xyz);
	ALPHA = mix(opacite, 1.0, trainees * 0.6) * (1.0 - smoothstep(0.92, 1.0, travers) * 0.6);
}
