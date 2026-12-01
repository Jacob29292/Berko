// La feuille de la carte : vieux papier tenu à deux mains. Elle est courbée (les mains la tiennent par les bords du
// bas, le haut retombe un peu vers l'arrière), marquée d'un pli au milieu, les coins haut-droit et bas-gauche sont
// cornés (repliés vers l'avant : on voit le dos du papier), les bords sont usés et un peu déchirés.
// Éclairée chaud comme par la lanterne (sinon, la nuit, on ne la lirait pas). Pas d'ombre, pas de reflet.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform sampler2D papier : source_color, filter_linear_mipmap;

float hasard(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float bruit(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hasard(i), hasard(i + vec2(1, 0)), f.x), mix(hasard(i + vec2(0, 1)), hasard(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	float t = TIME;
	float x = UV.x - 0.5;
	// Courbure : la feuille se creuse au milieu (tenue par les côtés), le pli central marque un léger V,
	// le haut retombe vers l'arrière ; et elle respire doucement.
	VERTEX.z += -x * x * 0.10 + abs(x) * 0.012 - pow(1.0 - UV.y, 2.0) * 0.03;
	VERTEX.z += sin(UV.x * 3.1 + t * 0.8) * 0.004 + sin(UV.y * 2.3 + t * 0.6) * 0.003;
}

void fragment() {
	vec2 uv = UV;
	// Bords usés et déchirés : on grignote le bord avec un bruit fin.
	float bord = min(min(uv.x, 1.0 - uv.x), min(uv.y, 1.0 - uv.y));
	float dechire = 0.006 + 0.012 * bruit(uv * 60.0) + 0.01 * bruit(uv * 13.0 + 3.0);
	if (bord < dechire) { discard; }
	// Coins cornés : le coin est replié vers l'avant sur la carte.
	float d1 = (1.0 - uv.x) + uv.y;         // coin haut-droit (UV.y = 0 en haut)
	float d2 = uv.x + (1.0 - uv.y);         // coin bas-gauche
	float coin = 0.075;
	if (d1 < coin || d2 < coin * 0.8) { discard; }
	vec3 c = texture(papier, uv).rgb;
	float d = min(d1, d2 / 0.8);
	if (d < coin * 2.0) {
		// Le rabat : dos du papier, plus pâle et uni, une ombre fine le long du pli et sous le rabat.
		float dans = smoothstep(coin, coin * 2.0, d);
		vec3 dos = vec3(0.8, 0.72, 0.56) * (0.85 + 0.15 * dans);
		c = dos;
	} else if (d < coin * 2.0 + 0.02) {
		c *= 0.7 + 0.3 * smoothstep(coin * 2.0, coin * 2.0 + 0.02, d);   // ombre portée du rabat
	}
	// Bord légèrement bruni et plus sombre là où c'est usé.
	c *= 0.82 + 0.18 * smoothstep(dechire, dechire + 0.03, bord);
	// Le pli central : un côté un peu plus clair que l'autre (la lumière accroche le pli).
	float pli = uv.x - 0.5;
	c *= 1.0 + 0.06 * sign(pli) * (1.0 - smoothstep(0.0, 0.08, abs(pli))) - 0.12 * (1.0 - smoothstep(0.0, 0.006, abs(pli)));
	// La lueur de la lanterne : plus claire en bas à gauche (côté lanterne).
	float lueur = 0.85 + 0.2 * (1.0 - distance(uv, vec2(0.25, 0.8)));
	ALBEDO = c * lueur * vec3(1.0, 0.95, 0.86);
}
