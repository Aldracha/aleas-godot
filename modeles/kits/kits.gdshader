// Les 16 matières des kits de Quaternius en un seul matériau : le numéro de matière est dans la transparence des sommets,
// leur couleur teinte la matière. Le relief est calculé ici, sans tangentes dans les modèles.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2DArray matieres : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray reliefs : filter_linear_mipmap, repeat_enable;
uniform float relief : hint_range(0.0, 2.0) = 1.0;

const float RUDE[16] = { 0.95, 0.82, 0.9, 0.92, 0.9, 0.9, 0.95, 0.72, 0.5, 0.75, 0.85, 0.97, 0.78, 0.48, 0.97, 0.7 };

varying vec3 teinte;
varying flat float couche;

void vertex() {
	teinte = OUTPUT_IS_SRGB ? COLOR.rgb * 2.0 : pow(COLOR.rgb * 2.0, vec3(2.2));      // (à moitié dans les sommets)
	couche = floor(COLOR.a * 255.0 / 16.0 + 0.5);
}

void fragment() {
	vec3 t = texture(matieres, vec3(UV, couche)).rgb;
	int c = int(couche + 0.5);
	vec3 N = normalize(NORMAL);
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
		float m = max(dot(T, T), dot(B, B));
		if (m > 0.0) {
			m = inversesqrt(m) * relief;
			N = normalize(T * (n.x * m) - B * (n.y * m) + N * max(n.z, 0.2));
		}
	}
	NORMAL = N;
	ALBEDO = t * teinte;
	ROUGHNESS = RUDE[c];
	METALLIC = (c == 8 || c == 13) ? 0.45 : 0.0;
	SPECULAR = 0.35;
}
