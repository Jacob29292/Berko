// Ajouté par Navigx : le ciel du jeu, aux couleurs du style. Ne pas modifier.
shader_type sky;

uniform vec4 haut : source_color = vec4(0.45, 0.68, 0.95, 1.0);
uniform vec4 horizon : source_color = vec4(0.82, 0.9, 1.0, 1.0);
uniform vec4 sol : source_color = vec4(0.42, 0.42, 0.4, 1.0);
uniform vec4 soleil : source_color = vec4(1.0, 0.95, 0.85, 1.0);

void sky() {
	vec3 d = EYEDIR;
	vec3 c = d.y > 0.0 ? mix(horizon.rgb, haut.rgb, pow(clamp(d.y, 0.0, 1.0), 0.5))
	                   : mix(horizon.rgb, sol.rgb, clamp(-d.y * 5.0, 0.0, 1.0));
	if (LIGHT0_ENABLED) {
		float s = clamp(dot(d, LIGHT0_DIRECTION), 0.0, 1.0);
		c += soleil.rgb * (pow(s, 6.0) * 0.35 + pow(s, 900.0) * 1.5);
	}
	COLOR = c;
}
