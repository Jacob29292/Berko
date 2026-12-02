// Ajouté par Navigx : le sol peint (sable, herbe, roche, sentier) d'une île ou d'un terrain. Ne pas modifier.
// Le mélange se fait tout seul selon la hauteur et la pente, avec des taches de pinceau (pas de texture à fournir).
// Option : le jeu peut peindre lui-même avec la couleur des sommets (utiliser_couleur = true) :
//   rouge = plage (1 = sable), vert = sentier de terre battue.
shader_type spatial;

uniform vec4 sable : source_color = vec4(0.93, 0.8, 0.56, 1.0);
uniform vec4 sable_mouille : source_color = vec4(0.55, 0.47, 0.36, 1.0);
uniform vec4 herbe : source_color = vec4(0.3, 0.48, 0.25, 1.0);
uniform vec4 herbe_claire : source_color = vec4(0.52, 0.62, 0.3, 1.0);
uniform vec4 terre : source_color = vec4(0.62, 0.5, 0.36, 1.0);
uniform vec4 roche : source_color = vec4(0.45, 0.43, 0.42, 1.0);
uniform float niveau_eau = 0.0;
uniform float fin_sable = 1.6;
uniform float pente_roche = 0.72;
uniform bool utiliser_couleur = false;

varying vec3 pos_monde;
varying vec3 normale_monde;
varying vec4 peinture;

// Hasard sans sinus (même résultat sur toutes les cartes graphiques, pas de cases visibles).
vec2 hasard2(vec2 p) {
	vec3 a = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	a += dot(a, a.yzx + 33.33);
	return fract((a.xx + a.yz) * a.zy) * 2.0 - 1.0;
}

// Bruit à gradients : doux, sans grille apparente.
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

// Plusieurs tailles de taches, chaque couche tournée pour casser les alignements.
float fbm(vec2 p) {
	const mat2 tourne = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	float v = bruit(p) * 0.55;
	p = tourne * p * 2.1 + 3.7;
	v += bruit(p) * 0.28;
	p = tourne * p * 2.3 + 1.3;
	v += bruit(p) * 0.17;
	return clamp((v - 0.5) * 1.8 + 0.5, 0.0, 1.0); // le bruit à gradients reste près de 0,5 : on l'étire
}

void vertex() {
	pos_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normale_monde = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	peinture = COLOR;
}

void fragment() {
	float n = fbm(pos_monde.xz * 0.12);
	float coup = fbm(pos_monde.xz * vec2(0.45, 0.3)); // traits de pinceau étirés
	float h = pos_monde.y - niveau_eau;
	// Sable : sec en haut, mouillé au bord de l'eau.
	vec3 c = mix(sable_mouille.rgb, sable.rgb, smoothstep(-0.2, 0.6, h));
	c *= 0.97 + (coup - 0.5) * 0.1;
	vec3 vert = mix(herbe.rgb, herbe_claire.rgb, smoothstep(0.35, 0.75, coup));
	float herbeux;
	if (utiliser_couleur) {
		// Le jeu dit où est la plage ; le bord de l'herbe reste irrégulier.
		herbeux = smoothstep(0.35, 0.65, (1.0 - peinture.r) + (n - 0.5) * 0.7);
	} else {
		float limite = fin_sable + (n - 0.5) * 1.2;
		herbeux = smoothstep(limite - 0.25, limite + 0.25, h);
	}
	// Quelques clairières de sable dans l'herbe.
	herbeux *= 1.0 - smoothstep(0.66, 0.74, fbm(pos_monde.xz * 0.07 + 11.0)) * 0.8;
	c = mix(c, vert, herbeux);
	if (utiliser_couleur) {
		float sentier = smoothstep(0.35, 0.7, peinture.g + (coup - 0.5) * 0.5);
		c = mix(c, terre.rgb * (0.9 + coup * 0.2), sentier);
	}
	float raide = 1.0 - normale_monde.y;
	c = mix(c, roche.rgb * (0.85 + coup * 0.3), smoothstep(1.0 - pente_roche - 0.08, 1.0 - pente_roche + 0.08, raide));
	ALBEDO = c;
	ROUGHNESS = mix(0.95, 0.6, 1.0 - smoothstep(-0.1, 0.3, h));
	SPECULAR = 0.3;
}
