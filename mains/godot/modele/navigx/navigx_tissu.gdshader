// Kit Navigx — un tissu qui bat au vent (drapeau, fanion, linge) : NavigxVie.drapeau. Le bord UV.x = 0 est attaché
// (au mât) ; plus on s'en éloigne, plus l'onde est grande. Bord libre effiloché, couleurs peintes passées, deux
// bandes. Le vent est dans le shader : rien à calculer par image côté jeu.
shader_type spatial;
render_mode cull_disabled;

uniform vec4 couleur : source_color = vec4(0.62, 0.16, 0.12, 1.0);
uniform vec4 bande : source_color = vec4(0.86, 0.8, 0.66, 1.0);
uniform float force = 1.0;        // 0 : pend, 1 : brise, 2 : coup de vent
uniform float longueur = 1.2;

varying float pli;

float bruit1(float x) {
	return fract(sin(floor(x) * 91.7) * 4375.85) * (1.0 - fract(x)) + fract(sin(floor(x + 1.0) * 91.7) * 4375.85) * fract(x);
}

void vertex() {
	float u = UV.x;
	float t = TIME * (3.2 + force * 1.6);
	float rafale = 0.7 + 0.3 * sin(TIME * 0.6) + 0.15 * sin(TIME * 1.7);
	float onde = sin(u * 7.0 - t) * 0.6 + sin(u * 13.0 - t * 1.7 + UV.y * 2.0) * 0.25;
	VERTEX.z += onde * u * 0.16 * longueur * (0.5 + 0.5 * force) * rafale;
	// Sans vent le tissu tombe un peu (bord libre plus bas).
	VERTEX.y -= u * u * 0.25 * longueur * (1.0 - clamp(force, 0.0, 1.0) * 0.8);
	pli = onde;
	NORMAL = normalize(NORMAL + vec3(0.0, 0.0, 0.0) - vec3(cos(u * 7.0 - t) * u * 0.6, 0.0, 0.0));
}

// Une étoile à 5 branches (distance signée), pour le motif cousu.
float etoile(vec2 p, float r) {
	float a = atan(p.x, p.y) + 3.14159;
	float s = 6.28318 / 5.0;
	float b = mod(a, s) - s * 0.5;
	float rr = mix(r * 0.42, r, 1.0 - abs(b) / (s * 0.5));   // pointes à b = 0, creux entre elles
	return length(p) - rr;
}

void fragment() {
	// Fanion de marin en pointe (le bord libre se resserre) et effiloché.
	float dents = bruit1(UV.y * 9.0) * 0.12 + bruit1(UV.y * 23.0 + 4.0) * 0.06;
	float demi = 0.5 * (1.0 - 0.6 * UV.x);
	if (UV.x > 0.97 - dents || abs(UV.y - 0.5) > demi) {
		discard;
	}
	vec3 c = couleur.rgb;
	// Une bande cousue le long du mât (tissu plus épais, plus sombre) et une étoile près du mât, de la couleur « bande ».
	c = mix(c, c * 0.72, step(UV.x, 0.07));
	vec2 q = vec2((UV.x - 0.27) * longueur / (longueur * 0.55), UV.y - 0.5);
	float e = etoile(q, 0.2);
	c = mix(c, bande.rgb, smoothstep(0.012, 0.0, e));
	c = mix(c, bande.rgb * 0.6, smoothstep(0.02, 0.0, abs(e)) * 0.5);   // la couture autour
	// Délavé par le soleil et le sel : taches plus claires, et l'ombre des plis.
	c = mix(c, vec3(0.82, 0.76, 0.62), 0.18 * bruit1(UV.x * 5.0 + UV.y * 3.0));
	c *= 0.85 + 0.15 * pli;
	ALBEDO = c;
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
	BACKLIGHT = c * 0.4;
}
