// Les 16 matières des kits de Quaternius en un seul matériau : le numéro de matière est dans la transparence des sommets,
// leur couleur teinte la matière. Le relief est calculé ici, sans tangentes dans les modèles.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2DArray matieres : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray reliefs : filter_linear_mipmap, repeat_enable;
uniform float relief : hint_range(0.0, 2.0) = 1.0;
global uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
global uniform float mouille;

const float RUDE[16] = { 0.95, 0.82, 0.9, 0.92, 0.9, 0.9, 0.95, 0.72, 0.5, 0.75, 0.85, 0.97, 0.78, 0.48, 0.97, 0.7 };

varying vec3 teinte;
varying flat float couche;
varying vec3 ici;
varying vec3 droit;

void vertex() {
	teinte = OUTPUT_IS_SRGB ? COLOR.rgb * 2.0 : pow(COLOR.rgb * 2.0, vec3(2.2));      // (à moitié dans les sommets)
	couche = floor(COLOR.a * 255.0 / 16.0 + 0.5);
	ici = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	droit = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 t = texture(matieres, vec3(UV, couche)).rgb;
	int c = int(couche + 0.5);
	vec3 N = normalize(NORMAL);
	float creux = 1.0;
	if (c == 9) {                          // vigne : la feuille est découpée dans l'image
		if (t.r < 0.35) { discard; }
		t = vec3(1.0);
	} else if (c != 0) {
		vec3 n = texture(reliefs, vec3(UV, couche)).xyz * 2.0 - 1.0;
		vec3 px = dFdx(VERTEX);
		vec3 py = dFdy(VERTEX);
		vec2 ux = dFdx(UV);
		vec2 uy = dFdy(UV);
		vec3 a = cross(py, N);
		vec3 b = cross(N, px);
		vec3 T = a * ux.x + b * uy.x;
		vec3 B = a * ux.y + b * uy.y;
		creux = smoothstep(0.55, 0.98, n.z);
		float m = max(dot(T, T), dot(B, B));
		if (m > 0.0) {
			m = inversesqrt(m) * relief;
			N = normalize(T * (n.x * m) - B * (n.y * m) + N * max(n.z, 0.2));
		}
	}
	NORMAL = N;
	vec3 coul = t * teinte;
	if (c == 8 || c == 13) {               // le fer des kits est mauve : on le veut gris et sombre
		coul = mix(vec3(dot(coul, vec3(0.3, 0.55, 0.15))), coul, 0.25) * 0.55;
	}
	float rude = RUDE[c];
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	// bruit procédural : de grandes taches et des coulures, pour que deux murs voisins ne soient jamais pareils ; les creux accrochent
	// la lumière, les bosses polies luisent un peu
	vec2 q = abs(droit.y) > 0.6 ? ici.xz : vec2(ici.x + ici.z, ici.y * 0.55);
	vec4 g = texture(bruit, q / 7.3);
	vec4 f = texture(bruit, q / 1.9 + 0.43);
	float tache = g.r * 0.6 + f.a * 0.4;
	if (c != 9) {
		coul *= mix(vec3(0.80, 0.79, 0.77), vec3(1.16, 1.14, 1.10), tache);
		rude = clamp(rude + (0.5 - f.r) * 0.16 + (1.0 - creux) * 0.10 - creux * 0.06, 0.2, 1.0);
		AO = mix(0.55, 1.0, creux);
		AO_LIGHT_AFFECT = 0.25;
	}
	if (c == 14) { BACKLIGHT = coul * 0.55; }        // la toile laisse passer le soleil
	else if (c == 9) { BACKLIGHT = coul * 0.45; }
#endif
	if (mouille > 0.0 && (c == 7 || c == 11) && droit.y > 0.2) {       // les toits luisent sous la pluie (dedans, rien ne se mouille)
		coul *= mix(1.0, 0.66, mouille);
		rude = mix(rude, c == 7 ? 0.22 : 0.6, mouille);
	}
	ALBEDO = coul;
	ROUGHNESS = rude;
	METALLIC = (c == 8 || c == 13) ? 0.55 : 0.0;
	SPECULAR = 0.35;
}
