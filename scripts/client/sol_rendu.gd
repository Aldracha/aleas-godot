class_name SolRendu
extends RefCounted
## Le dessin du sol : on part du programme que Terrain3D écrit pour ses réglages, et on y ajoute ce qui manque.
##   - des lectures qui ne sortent jamais des tableaux (sinon, au bord de la carte, certains pilotes tombent) ;
##   - du bruit procédural : de grandes taches claires ou sombres, plus vertes ou plus sèches, et un grain fin, pour qu'on ne voie
##     plus la même image se répéter ;
##   - la pluie : sol foncé et luisant, flaques dans les creux plats, ronds des gouttes (« mouille », réglé par MondeVisuel).

const ENTETE := """
global uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
global uniform float mouille;
uniform float flaques = 1.0;

// les ronds que font les gouttes : une goutte par case, chacune à son heure
vec2 al_gouttes(vec2 p, float t) {
	vec2 n = vec2(0.0);
	for (int k = 0; k < 2; k++) {
		vec2 q = p * (k == 0 ? 3.1 : 4.7) + float(k) * 7.3;
		vec2 c = floor(q);
		vec2 a = fract(sin(vec2(dot(c, vec2(127.1, 311.7)), dot(c, vec2(269.5, 183.3)))) * 43758.5453);
		vec2 d = fract(q) - 0.5 - (a - 0.5) * 0.5;
		float age = fract(t * (0.8 + 0.5 * a.x) + a.y);
		float r = length(d);
		float onde = sin((r - age * 0.42) * 46.0) * smoothstep(0.07, 0.0, abs(r - age * 0.42)) * (1.0 - age);
		n += d / max(r, 0.01) * onde;
	}
	return n;
}
"""

const FIN := """
	// --- Aléas : bruit procédural
	vec2 al_p = v_vertex.xz;
	vec4 al_g = texture(bruit, al_p / 97.0);
	vec4 al_m = texture(bruit, al_p / 23.0 + 0.37);
	float al_f = texture(bruit, al_p / 3.1).g;
	float al_vert = smoothstep(0.02, 0.14, mat.albedo_height.g - max(mat.albedo_height.r, mat.albedo_height.b));      // c'est de l'herbe
	vec3 al_teinte = mix(vec3(0.80, 0.88, 0.82), vec3(1.16, 1.07, 0.86), al_g.r * 0.65 + al_m.a * 0.35);
	al_teinte = mix(vec3(0.90 + 0.20 * al_m.r), al_teinte, al_vert);
	al_teinte *= 0.94 + 0.12 * al_f;
	mat.albedo_height.rgb *= al_teinte;
	roughness = clamp(roughness + (al_m.r - 0.5) * 0.12, 0.05, 1.0);
	// --- la pluie
	float al_flaque = 0.0;
	if (mouille > 0.001) {
		float al_plat = smoothstep(0.985, 0.999, w_normal.y);
		float al_niveau = smoothstep(0.52, 0.86, al_m.a * 0.6 + al_g.r * 0.4) * mouille * al_plat * flaques;
		al_flaque = smoothstep(0.0, 0.16, al_niveau * 0.95 - mat.albedo_height.a * 0.75) * (1.0 - 0.75 * al_vert);
		mat.albedo_height.rgb *= mix(1.0, mix(0.62, 0.42, al_flaque), mouille);
		roughness = mix(roughness, mix(roughness * 0.55, 0.04, al_flaque), mouille);
		if (al_flaque > 0.01 && v_vertex_xz_dist < 30.0) {
			vec2 al_r = al_gouttes(al_p, TIME) * 0.35 * al_flaque * smoothstep(30.0, 12.0, v_vertex_xz_dist) * smoothstep(0.5, 0.9, mouille);
			normal_map = mix(normal_map, vec3(0.5 + al_r.x * 0.5, 0.5 + al_r.y * 0.5, 1.0), al_flaque);
		} else {
			normal_map = mix(normal_map, vec3(0.5, 0.5, 1.0), al_flaque);
		}
	}
"""


static func programme(brut: String, niveau_eau := 0.0) -> String:
	if not brut.contains("ALBEDO = mat.albedo_height.rgb * color_map.rgb;"):
		return ""                                # un autre Terrain3D : on ne touche à rien
	var s := brut
	s = s.replace("_region_map[pos.y * _region_map_size + pos.x]", "_region_map[clamp(pos.y * _region_map_size + pos.x, 0, 1023)]")
	s = s.replace("_region_locations[layer_index]", "_region_locations[max(layer_index, 0)]")
	s = s.replace("_region_locations[index.z]", "_region_locations[max(index.z, 0)]")
	# dans le miroir de l'eau (Reflet), le lit de la rivière remonte à la surface et montre son envers : on ne le voit plus
	s = s.replace("v_vertex.y = h;", "v_vertex.y = ((CAMERA_VISIBLE_LAYERS & 131072u) == 0u && (CAMERA_VISIBLE_LAYERS & 65536u) != 0u) ? max(h, %.3f) : h;" % niveau_eau)
	s = s.replace("struct material {", ENTETE + "\nstruct material {")
	s = s.replace("ALBEDO = mat.albedo_height.rgb * color_map.rgb;", FIN + "\n ALBEDO = mat.albedo_height.rgb * color_map.rgb;")
	s = s.replace("SPECULAR = specular;", "SPECULAR = mix(specular, 0.5, max(mouille * 0.6, al_flaque));")
	return s


## À appeler quand le relief est dans la scène.
static func poser(terrain: Node3D, niveau_eau := 0.0) -> void:
	var mat: Resource = terrain.get_material()
	var s := programme(RenderingServer.shader_get_code(mat.get_shader_rid()), niveau_eau)
	if s == "":
		return
	var sh := Shader.new()
	sh.code = s
	mat.set_shader_override(sh)
	mat.set_shader_override_enabled(true)
