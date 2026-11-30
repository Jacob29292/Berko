// Ajouté par Navigx : le sol peint (sable, herbe, roche) d'une île ou d'un terrain. Ne pas modifier.
// Le mélange se fait tout seul selon la hauteur et la pente, avec des taches de pinceau (pas de texture à fournir).
shader_type spatial;

uniform vec4 sable : source_color = vec4(0.95, 0.82, 0.58, 1.0);
uniform vec4 sable_mouille : source_color = vec4(0.55, 0.47, 0.36, 1.0);
uniform vec4 herbe : source_color = vec4(0.32, 0.5, 0.26, 1.0);
uniform vec4 herbe_claire : source_color = vec4(0.5, 0.62, 0.3, 1.0);
uniform vec4 roche : source_color = vec4(0.45, 0.43, 0.42, 1.0);
uniform float niveau_eau = 0.0;
uniform float fin_sable = 1.6;
uniform float pente_roche = 0.72;

varying vec3 pos_monde;
varying vec3 normale_monde;

float hasard(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float bruit(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hasard(i), hasard(i + vec2(1.0, 0.0)), u.x), mix(hasard(i + vec2(0.0, 1.0)), hasard(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	return bruit(p) * 0.55 + bruit(p * 2.3) * 0.28 + bruit(p * 5.1) * 0.17;
}

void vertex() {
	pos_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normale_monde = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float n = fbm(pos_monde.xz * 0.35);
	float coup = fbm(pos_monde.xz * vec2(0.9, 0.6)); // traits de pinceau étirés
	float h = pos_monde.y - niveau_eau;
	float limite = fin_sable + (n - 0.5) * 1.2;
	vec3 c = mix(sable_mouille.rgb, sable.rgb, smoothstep(-0.2, 0.5, h));
	vec3 vert = mix(herbe.rgb, herbe_claire.rgb, smoothstep(0.35, 0.75, coup));
	c = mix(c, vert, smoothstep(limite - 0.25, limite + 0.25, h));
	float raide = 1.0 - normale_monde.y;
	c = mix(c, roche.rgb * (0.85 + coup * 0.3), smoothstep(1.0 - pente_roche - 0.08, 1.0 - pente_roche + 0.08, raide));
	c *= 0.94 + (coup - 0.5) * 0.14;
	ALBEDO = c;
	ROUGHNESS = mix(0.95, 0.6, 1.0 - smoothstep(-0.1, 0.3, h));
	SPECULAR = 0.3;
}
