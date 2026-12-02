// Ciel de jour peint : dégradé franc, gros cumulus à bord net, dessus crème au soleil, dessous bleu-mauve.
shader_type sky;

uniform vec3 haut : source_color = vec3(0.10, 0.36, 0.78);
uniform vec3 milieu : source_color = vec3(0.33, 0.62, 0.92);
uniform vec3 horizon : source_color = vec3(0.80, 0.91, 0.97);

vec2 h2(vec2 p) {
	vec3 a = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973)); a += dot(a, a.yzx + 33.33);
	return fract((a.xx + a.yz) * a.zy) * 2.0 - 1.0;
}
float br(vec2 p) {
	vec2 i = floor(p), f = fract(p); vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(dot(h2(i), f), dot(h2(i + vec2(1, 0)), f - vec2(1, 0)), u.x), mix(dot(h2(i + vec2(0, 1)), f - vec2(0, 1)), dot(h2(i + vec2(1, 1)), f - vec2(1, 1)), u.x), u.y);
}
float masse(vec2 p) {
	float v = br(p) * 1.0;
	v += (0.5 - abs(br(p * 2.1 + 3.7))) * 0.55;      // bourrelets : bords en chou-fleur
	v += (0.5 - abs(br(p * 4.6 + 9.1))) * 0.26;
	v += br(p * 9.5 + 1.3) * 0.12;
	return v;
}

void sky() {
	vec3 d = EYEDIR;
	float y = max(d.y, 0.0);
	vec3 c = mix(horizon, milieu, smoothstep(0.0, 0.22, y));
	c = mix(c, haut, smoothstep(0.15, 0.75, y));
	if (!AT_CUBEMAP_PASS && d.y > 0.0) {
		// rangs de nuages vus de côté (autour de l'horizon) : base plate, sommet bombé
		float az = atan(d.x, d.z);
		for (int k = 0; k < 2; k++) {
			float ech = k == 0 ? 5.0 : 3.0;
			float base = k == 0 ? 0.035 : 0.12;
			vec2 p = vec2(az * ech * 3.0 / PI * 3.14159 + TIME * 0.004 * float(k + 1), (d.y - base) * ech * 3.4) + float(k) * 17.0;
			float m = masse(p * vec2(0.5, 0.95));
			float h = (d.y - base) * (k == 0 ? 8.0 : 5.0);
			float present = br(vec2(p.x * 0.18, float(k) * 5.0)) * 1.2;
			float dens = m + present * 1.1 + 0.12 - h * h * 1.1 - smoothstep(0.0, -0.18, h) * 2.0;
			float a = smoothstep(0.34, 0.39, dens);
			float m2 = masse((p + vec2(-0.16, 0.22)) * vec2(0.5, 0.95)) + present * 1.1 + 0.12 - pow(h + 0.3, 2.0) * 1.1;
			float lum = smoothstep(-0.25, 0.3, dens - m2) * 0.6 + 0.4 * smoothstep(0.0, 0.9, h);
			vec3 n = mix(vec3(0.44, 0.56, 0.78), vec3(0.66, 0.75, 0.90), smoothstep(0.22, 0.34, lum));
			n = mix(n, vec3(0.93, 0.91, 0.85), smoothstep(0.46, 0.58, lum));
			n = mix(horizon, n, k == 0 ? 0.72 : 0.94);
			c = mix(c, n, a);
		}
	}
	if (d.y < 0.0) { c = mix(horizon, vec3(0.16, 0.34, 0.42), clamp(-d.y * 4.0, 0.0, 1.0)); }
	float s = LIGHT0_ENABLED ? clamp(dot(d, LIGHT0_DIRECTION), 0.0, 1.0) : 0.0;
	c += vec3(1.0, 0.9, 0.65) * (pow(s, 12.0) * 0.16 + smoothstep(0.9988, 0.9994, s) * 1.2);
	COLOR = c;
}
