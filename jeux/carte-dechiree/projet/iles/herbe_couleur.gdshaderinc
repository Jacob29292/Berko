// Couleur de l'herbe, partagée par le sol et par les brins : ils se fondent.
float h1(vec2 p) {      // hachage entier : l'ancien (fract) donnait des bandes droites de 50 m
	uvec2 u = uvec2(ivec2(floor(p))) ; uint n = u.x * 1597334677u ^ u.y * 3812015801u; n = (n ^ (n >> 15u)) * 2246822519u; n ^= n >> 13u;
	return float(n & 0xFFFFFFu) / 16777215.0;
}
float br(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y);
}
const mat2 ROT = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));      // octaves tournées et domaine tordu : pas de carrés
float br3(vec2 p) {
	p += 0.9 * (vec2(br(ROT * p * 0.7 + 19.0), br(p * 0.7 + 5.0)) - 0.5);
	vec2 q = ROT * p * 2.13 + 7.0; vec2 r = ROT * q * 2.2 + 3.0;
	return br(p) * 0.5 + br(q) * 0.32 + br(r) * 0.18;
}

vec3 herbe_couleur(vec2 p, float alt) {
	float grand = br3(p * 0.018), moyen = br3(p * 0.09 + 11.0);
	// herbe : bleue et sombre dans les creux, vive, puis dorée ; trois valeurs nettes, en grands coups de pinceau
	float v = grand * 0.55 + moyen * 0.45;
	vec3 c = mix(vec3(0.045, 0.150, 0.065), vec3(0.135, 0.300, 0.050), smoothstep(0.36, 0.50, v));
	c = mix(c, vec3(0.270, 0.400, 0.060), smoothstep(0.53, 0.64, v));
	float sec = smoothstep(0.50, 0.66, br3(p * 0.03 + 31.0) * 0.8 + smoothstep(12.0, 34.0, alt) * 0.25);
	return mix(c, vec3(0.440, 0.370, 0.090), sec * 0.7);
}
