// Kit Navigx — le matériau du lointain (NavigxLointain) : la couleur des sommets, éclairée par sommet (peu coûteux), et
// SA PROPRE brume par couche (sortie FOG) au lieu de celle du style (qui effaçait les collines et les crêtes) : l'air prend de plus en
// plus de place avec la distance (près : presque rien ; 1 km : la moitié ; 3 km : les trois quarts), mais une crête garde
// toujours un quart de sa couleur : elle se lit sur le ciel. La couleur de l'air (« air ») est celle de l'horizon du style,
// recopiée par NavigxLointain à chaque changement (aube, nuit).
shader_type spatial;
render_mode vertex_lighting, specular_disabled, cull_back;   // (un reflet calculé par sommet faisait des points de lumière)

uniform vec4 air : source_color = vec4(0.82, 0.68, 0.7, 1.0);
uniform float air_max = 0.76;       // la part d'air au plus loin
uniform float air_distance = 1000.0; // m : à cette distance, ~60 % de air_max

varying float part_air;

void vertex() {
	// Garde-fous (un NaN fait un disque lumineux dans le halo) : normale nulle, couleur négative.
	NORMAL = length(NORMAL) > 0.0001 ? normalize(NORMAL) : vec3(0.0, 1.0, 0.0);
	vec3 monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float d = length(monde.xz - CAMERA_POSITION_WORLD.xz);
	// Près du terrain, la même brume que le style (début 50 m, fin 1,5 km, courbe 0,6 : pas de saut de teinte au bord du
	// sol peint) ; plus loin, notre courbe, plus douce : une crête garde un quart de sa couleur.
	float style = pow(clamp((d - 50.0) / 1450.0, 0.0, 1.0), 0.6);
	part_air = min(style, air_max * (1.0 - exp(-d / air_distance)));
}

void fragment() {
	vec3 c = pow(clamp(COLOR.rgb, 0.0, 1.0), vec3(2.2));   // couleurs du kit écrites en sRGB
	ALBEDO = c;
	FOG = vec4(air.rgb, part_air);   // remplace la brume du style pour ce matériau
	ROUGHNESS = 1.0;
}
