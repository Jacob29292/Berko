// L'étalonnage Navigx, partie « écran » : vignette très douce et grain de papier presque invisible.
// (La partie couleur — courbe en S, saturation protégée, ombres sarcelle / lumières chaudes — est une table 3D
// appliquée par l'Environment : voir NavigxStyle._etalonnage(). Elle ne relit pas l'écran, donc la mer transparente
// et les effets restent intacts.) Ce rectangle est sur un CanvasLayer sous l'interface : rien ne touche l'UI.
shader_type canvas_item;
render_mode blend_mul, unshaded;

uniform bool actif = true;
uniform float vignette : hint_range(0.0, 0.5) = 0.16;   // assombrissement des coins (jamais noir)
uniform float grain : hint_range(0.0, 0.05) = 0.012;    // 0 = sans grain

void fragment() {
	if (!actif) {
		COLOR = vec4(1.0);
	} else {
		vec2 d = (SCREEN_UV - 0.5) * vec2(1.0, 0.82);
		float v = smoothstep(0.32, 0.78, length(d) * 1.15);
		// Bruit « gradient entrelacé » (pas de sin) : stable et sans motif visible.
		float h = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
		float m = (1.0 - vignette * v) * (1.0 - grain * h);
		COLOR = vec4(vec3(clamp(m, 0.0, 1.0)), 1.0);
	}
}
