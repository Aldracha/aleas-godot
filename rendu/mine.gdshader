// La roche des galeries : l'image de la roche posée sur les trois faces, son relief, et du bruit. Sur le sol, de la terre battue et du
// gravier. Le jour qui entre par la bouche est dans la couleur des sommets : plus on s'enfonce, moins l'air éclaire.
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

global uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform sampler2D roche : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D terre : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : filter_linear_mipmap, repeat_enable, hint_normal;
uniform vec3 teinte : source_color = vec3(0.5, 0.42, 0.37);
uniform float atelier = 0.0;           // 1 : on dessine la mine d'en haut, tout est clair

varying vec3 ici;
varying vec3 droit;

void vertex() {
	ici = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	droit = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 w = pow(abs(droit), vec3(4.0));
	w /= w.x + w.y + w.z;
	const float ECH = 0.42;
	vec3 r = texture(roche, ici.zy * ECH).rgb * w.x + texture(roche, ici.xz * ECH).rgb * w.y + texture(roche, ici.xy * ECH).rgb * w.z;
	float clair = dot(r, vec3(0.3, 0.55, 0.15));
	vec4 g = texture(bruit, (ici.xz + ici.y * 0.7) / 6.3);
	vec4 f = texture(bruit, vec2(ici.x + ici.z, ici.y * 1.3) / 1.7);
	vec3 mur = teinte * (0.35 + clair * 1.5) * (0.72 + 0.5 * g.r) * (0.85 + 0.3 * f.a);
	// des veines plus claires, en travers
	mur = mix(mur, teinte * 1.7, smoothstep(0.80, 0.92, 1.0 - abs(sin(ici.y * 2.2 + g.r * 7.0 + ici.x * 0.15))) * 0.16);
	vec3 t = texture(terre, ici.xz * 0.3).rgb;
	vec3 bas = mix(t, teinte * (0.5 + 0.9 * clair), 0.45) * (0.70 + 0.5 * g.a);
	float sol = COLOR.g;
	ALBEDO = mix(mur, bas, sol);
	ROUGHNESS = mix(0.72 - 0.25 * g.r, 0.95, sol);
	SPECULAR = 0.35;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	vec2 nx = texture(relief, ici.zy * ECH).rg * 2.0 - 1.0;
	vec2 ny = texture(relief, ici.xz * ECH).rg * 2.0 - 1.0;
	vec2 nz = texture(relief, ici.xy * ECH).rg * 2.0 - 1.0;
	vec3 n = normalize(droit + (vec3(0.0, nx.y, nx.x) * w.x + vec3(ny.x, 0.0, ny.y) * w.y + vec3(nz.x, nz.y, 0.0) * w.z) * mix(0.9, 0.5, sol));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
#endif
	AO = mix(mix(0.5, 1.0, COLOR.r), 1.0, atelier);
	AO_LIGHT_AFFECT = 0.0;
}
