// La roche des falaises et des gros rochers : même roche que le sol (strates, mousse sur le dessus),
// projetée sur les 3 axes en coordonnées du monde : les rochers assemblés se raccordent entre eux et avec le sol.
shader_type spatial;

uniform vec4 roche_clair : source_color = vec4(0.66, 0.56, 0.43, 1.0);
uniform vec4 roche_fonce : source_color = vec4(0.36, 0.31, 0.25, 1.0);
uniform vec4 mousse : source_color = vec4(0.24, 0.33, 0.18, 1.0);
uniform vec4 algues : source_color = vec4(0.16, 0.2, 0.14, 1.0);

varying vec3 pos_monde;
varying vec3 nor_monde;

vec2 hasard2(vec2 p) {
	vec3 a = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	a += dot(a, a.yzx + 33.33);
	return fract((a.xx + a.yz) * a.zy) * 2.0 - 1.0;
}

float bruit(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float a = dot(hasard2(i), f);
	float b = dot(hasard2(i + vec2(1.0, 0.0)), f - vec2(1.0, 0.0));
	float c = dot(hasard2(i + vec2(0.0, 1.0)), f - vec2(0.0, 1.0));
	float d = dot(hasard2(i + vec2(1.0, 1.0)), f - vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y) * 0.5 + 0.5;
}

float fbm(vec2 p) {
	return bruit(p) * 0.55 + bruit(p * 2.1 + 17.3) * 0.3 + bruit(p * 4.3 + 41.7) * 0.15;
}

void vertex() {
	pos_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	nor_monde = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 p = pos_monde;
	vec3 n = normalize(nor_monde);
	vec3 w = pow(abs(n), vec3(4.0)); w /= (w.x + w.y + w.z);
	// Strates : bandes horizontales irrégulières sur les côtés ; grain sur le dessus.
	float sx = fbm(vec2(p.z * 0.45, p.y * 2.4));
	float sz = fbm(vec2(p.x * 0.45, p.y * 2.4));
	float sy = fbm(p.xz * 0.9);
	float v = sx * w.x + sy * w.y + sz * w.z;
	v = floor(v * 4.0 + 0.5) / 4.0;                      // tons nets : rendu peint
	vec3 c = mix(roche_fonce.rgb, roche_clair.rgb, v);
	// Creux sombres (pas de lignes fines : elles faisaient comme des courbes de niveau sur une carte).
	float creux = smoothstep(0.62, 0.72, fbm(vec2(p.x + p.z, p.y) * 0.8 + 3.0));
	c *= 1.0 - creux * 0.35;
	// Mousse sur ce qui regarde le ciel ; algues sombres au ras de l'eau.
	// Mousse par plaques sur ce qui regarde le ciel (avant : tout le dessus en aplat vert menthe sur les grandes facettes).
	float plaques = smoothstep(0.45, 0.62, fbm(p.xz * 1.3 + 7.0));
	c = mix(c, mousse.rgb * (0.85 + 0.3 * fbm(p.xz * 3.0)), smoothstep(0.6, 0.85, n.y + (fbm(p.xz * 0.6) - 0.5) * 0.4) * plaques * 0.75);
	// Les grandes facettes : un dégradé peint le long de la face pour casser l'aplat.
	c *= 0.88 + 0.24 * fbm(p.xz * 0.35 + p.y * 0.5);
	c = mix(c, algues.rgb, (1.0 - smoothstep(0.1, 0.9, p.y + (bruit(p.xz * 2.0) - 0.5) * 0.4)) * 0.8);
	ALBEDO = c;
	EMISSION = c * 0.06;   // la pierre garde sa couleur chaude au clair de lune (bible)
	ROUGHNESS = 0.9;
	// Un peu de lumière de la lune qui accroche les arêtes : les rochers ne sont plus des blocs noirs la nuit.
	RIM = 0.2;
	RIM_TINT = 0.6;
}
