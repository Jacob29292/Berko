// Le sol du rez-de-chaussée du phare : de grandes dalles de pierre irrégulières (cellules de Voronoï), teintes
// variées, joints creux et sombres, chaque dalle un peu bombée et usée. Coordonnées : position locale (m).
shader_type spatial;

varying vec3 pos_locale;

float hasard(vec2 p) {
	vec3 a = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}

vec2 hasard2(vec2 p) {
	return vec2(hasard(p), hasard(p + 17.17));
}

float bruit(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hasard(i), hasard(i + vec2(1, 0)), u.x), mix(hasard(i + vec2(0, 1)), hasard(i + vec2(1, 1)), u.x), u.y);
}

void vertex() {
	pos_locale = VERTEX;
}

void fragment() {
	vec2 p = pos_locale.xz / 0.75 + (vec2(bruit(pos_locale.xz * 3.0), bruit(pos_locale.xz * 3.0 + 9.0)) - 0.5) * 0.12;
	vec2 g = floor(p); vec2 f = fract(p);
	float d1 = 9.0; float d2 = 9.0; vec2 cle = vec2(0.0);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 o = vec2(float(i), float(j));
			vec2 c = o + 0.15 + hasard2(g + o) * 0.7;
			float d = length(c - f);
			if (d < d1) { d2 = d1; d1 = d; cle = g + o; }
			else if (d < d2) { d2 = d; }
		}
	}
	float bord = (d2 - d1) * 0.75;                       // distance au joint (m environ)
	float joint = 1.0 - smoothstep(0.015, 0.035, bord);
	float t = hasard(cle);
	vec3 teinte = mix(vec3(0.52, 0.48, 0.42), vec3(0.34, 0.32, 0.3), t);
	teinte = mix(teinte, vec3(0.5, 0.42, 0.32), step(0.8, hasard(cle + 4.0)) * 0.7);
	teinte *= 0.78 + 0.4 * bruit(pos_locale.xz * 4.0 + cle * 3.0);
	teinte *= 0.9 + 0.15 * bruit(pos_locale.xz * 25.0);
	float bombe = smoothstep(0.0, 0.15, bord);
	teinte *= 0.75 + 0.25 * bombe;
	ALBEDO = mix(teinte, vec3(0.12, 0.11, 0.1), joint);
	ROUGHNESS = 0.96;
	SPECULAR = 0.2;
	float relief = bombe * 0.03 - joint * 0.01;
	vec3 dpdx = dFdx(VERTEX); vec3 dpdy = dFdy(VERTEX);
	float bx = dFdx(relief); float by = dFdy(relief);
	vec3 r1 = cross(dpdy, NORMAL); vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	NORMAL = normalize(abs(det) * NORMAL - sign(det) * (bx * r1 + by * r2) * 1.5);
}
