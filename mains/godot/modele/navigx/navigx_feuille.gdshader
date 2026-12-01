// Le feuillage fait en code (palmes, buissons) : couleur par sommet (sRGB), deux faces, et le vent.
// COLOR.a = souplesse (0 au pied, 1 au bout de la palme) : plus c'est souple, plus ça bouge.
shader_type spatial;
render_mode cull_disabled;

uniform float vent = 1.0;            // force du vent
uniform float vitesse = 1.0;
uniform float rebond = 0.08;         // lumière renvoyée : la nuit, le vert reste vert (bible)

varying float souple;

void vertex() {
	souple = COLOR.a;
	vec3 monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 base = MODEL_MATRIX[3].xyz;
	float t = TIME * vitesse;
	// Une houle lente commune à toute la plante + un frémissement rapide au bout des feuilles.
	float lent = sin(t * 0.9 + base.x * 0.21 + base.z * 0.17) * 0.6 + sin(t * 1.7 + base.z * 0.3) * 0.25;
	float vif = sin(t * 6.0 + monde.x * 2.1 + monde.z * 1.7) * 0.25;
	vec3 d = vec3(0.8, 0.0, 0.35) * lent * 0.35 + vec3(0.0, 1.0, 0.0) * vif * 0.12;
	d *= vent * souple * souple;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(d, 0.0)).xyz;
}

void fragment() {
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
		c *= 0.82;                       // le dessous des feuilles, un peu plus sombre
	}
	ALBEDO = c;
	EMISSION = c * rebond;
	ROUGHNESS = 0.8;
	SPECULAR = 0.25;
	BACKLIGHT = c * 0.35;                // la lumière traverse un peu les feuilles
}
