// Les blocs du kit de pierre (et du bois du phare) : une couleur de base « peinte » avec du grain à deux échelles,
// des faces du dessous plus sombres, et un peu de mousse sur les dessus (pierres seulement). Coordonnées monde.
shader_type spatial;

uniform vec4 couleur : source_color = vec4(0.5, 0.48, 0.44, 1.0);
uniform float mousse = 0.0;

varying vec3 p_monde;
varying vec3 n_monde;

float hasard(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float bruit(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hasard(i), hasard(i + vec3(1, 0, 0)), f.x), mix(hasard(i + vec3(0, 1, 0)), hasard(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hasard(i + vec3(0, 0, 1)), hasard(i + vec3(1, 0, 1)), f.x), mix(hasard(i + vec3(0, 1, 1)), hasard(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	p_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n_monde = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 c = couleur.rgb;
	float g1 = bruit(p_monde * 2.2);
	float g2 = bruit(p_monde * 9.0 + 3.7);
	c *= 0.78 + 0.34 * g1;
	c *= 0.9 + 0.16 * g2;
	// Les dessous dans l'ombre, les dessus un peu plus clairs (lumière peinte).
	c *= 0.78 + 0.22 * smoothstep(-1.0, 0.6, n_monde.y);
	float m = mousse * smoothstep(0.55, 0.9, n_monde.y) * smoothstep(0.45, 0.65, bruit(p_monde * 1.3 + 9.0));
	c = mix(c, vec3(0.2, 0.3, 0.14) * (0.8 + 0.4 * g2), m * 0.8);
	ALBEDO = c;
	ROUGHNESS = 0.95;
	SPECULAR = 0.25;
}
