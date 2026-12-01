// Kit Navigx — l'eau d'une rivière qui coule (NavigxRiviere). UV.x = distance le long du lit (m), UV.y = 0..1 en
// travers ; UV2.x = pente du lit à cet endroit (une chute, des rapides). Bruit à gradients (jamais de carrés) ;
// traînées étirées qui descendent le courant, plus vives aux rapides ; écume au pied des chutes et autour des rochers
// (rochers[]) ; bords plus sombres (l'ombre des berges) ; eau presque opaque. Rien à calculer côté jeu.
shader_type spatial;
render_mode cull_disabled, depth_draw_always, specular_schlick_ggx;

uniform vec4 profonde : source_color = vec4(0.05, 0.17, 0.19, 1.0);
uniform vec4 claire : source_color = vec4(0.16, 0.36, 0.35, 1.0);
uniform vec4 ecume : source_color = vec4(0.85, 0.9, 0.88, 1.0);
uniform float vitesse = 0.8;        // m/s le long du lit
uniform float opacite = 0.97;
uniform vec4 rochers[8];            // xyz = position d'un rocher dans l'eau, w = rayon (0 = aucun)

varying vec3 pos_monde;
varying float pente;

vec2 grad(vec2 i) {
	float a = fract(sin(dot(i, vec2(127.1, 311.7))) * 43758.5453) * 6.2831853;
	return vec2(cos(a), sin(a));
}
float bruit(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float a = dot(grad(i), f); float b = dot(grad(i + vec2(1, 0)), f - vec2(1, 0));
	float c = dot(grad(i + vec2(0, 1)), f - vec2(0, 1)); float d = dot(grad(i + vec2(1, 1)), f - vec2(1, 1));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y) * 0.5 + 0.5;
}

void vertex() {
	pos_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	pente = UV2.x;
}

void fragment() {
	float travers = abs(UV.y - 0.5) * 2.0;                 // 0 au milieu, 1 au bord
	float v = vitesse * (1.0 + pente * 6.0);              // plus vite dans les rapides
	float s = UV.x - TIME * v;
	// Le courant : des traînées étirées le long du lit (beaucoup plus longues que larges), deux couches.
	float t1 = bruit(vec2(s * 0.45, UV.y * 7.0)) * 0.65 + bruit(vec2(s * 1.2, UV.y * 16.0 + 4.0)) * 0.35;
	float t2 = bruit(vec2((UV.x - TIME * v * 1.5) * 0.8, UV.y * 12.0 + 9.0));
	float trainees = smoothstep(0.6, 0.78, t1 * 0.55 + t2 * 0.45);
	// Écume : au pied des chutes (pente) et autour des rochers.
	// Au pied d'une chute : des bouillons en traînées (vérifié à l'image : en aplat, la chute faisait une dalle blanche).
	float bouillon = bruit(vec2((UV.x - TIME * v * 2.0) * 2.2, UV.y * 9.0 + 2.0));
	float e_chute = smoothstep(0.08, 0.25, pente) * smoothstep(0.55, 0.75, bouillon) * 0.85;
	float e_roc = 0.0;
	for (int k = 0; k < 8; k++) {
		if (rochers[k].w <= 0.0) continue;
		float d = length(pos_monde.xz - rochers[k].xz) - rochers[k].w;
		e_roc = max(e_roc, (1.0 - smoothstep(0.0, 0.9, d)) * smoothstep(0.4, 0.65, bruit(pos_monde.xz * 3.0 + vec2(0.0, TIME * 1.5))));
	}
	float mousse = clamp(trainees * 0.35 + e_chute + e_roc, 0.0, 1.0);
	vec3 c = mix(profonde.rgb, claire.rgb, (1.0 - travers) * 0.5 + t1 * 0.25);
	c *= 1.0 - smoothstep(0.55, 1.0, travers) * 0.45;         // bords sombres : l'ombre des berges
	c = mix(c, ecume.rgb, mousse);
	ALBEDO = c;
	EMISSION = c * 0.3 + ecume.rgb * mousse * 0.08;
	ROUGHNESS = 0.28 + mousse * 0.5;
	SPECULAR = 0.25;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4((t1 - 0.5) * 0.3, 0.0, (t2 - 0.5) * 0.3, 0.0)).xyz);
	ALPHA = mix(opacite, 1.0, mousse) * (1.0 - smoothstep(0.93, 1.0, travers) * 0.5);
}
