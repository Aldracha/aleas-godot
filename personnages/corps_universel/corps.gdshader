// Peau, yeux, cheveux, tissus, cuir et métal d'un personnage en un seul matériau. Le numéro de matière est dans la transparence
// des sommets, leur couleur teinte la matière là où elle prend la teinte (transparence de la planche). Les marques du visage
// et du bras viennent d'une petite image à part. Relief calculé ici, sans tangentes.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2DArray matieres : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray reliefs : filter_linear_mipmap, repeat_enable;
uniform sampler2D marques : source_color, filter_linear_mipmap;

varying vec3 teinte;
varying flat float couche;
varying vec2 autre;

void vertex() {
	teinte = OUTPUT_IS_SRGB ? COLOR.rgb * 2.0 : pow(COLOR.rgb, vec3(2.2)) * 4.6;
	couche = floor(COLOR.a * 255.0 / 16.0 + 0.5);
	autre = CUSTOM0.xy;
}

void fragment() {
	int c = int(couche + 0.5);
	vec4 t = texture(matieres, vec3(UV, couche));
	vec4 r = texture(reliefs, vec3(UV, couche));
	vec3 a = t.rgb * mix(vec3(1.0), teinte, t.a);
	if (c < 4) {                           // peau : cicatrices, tatouages, taches de rousseur
		vec4 m1 = texture(marques, UV2);
		vec4 m2 = texture(marques, autre);
		a = mix(a, a * 0.35 + m1.rgb * 0.65, m1.a);
		a = mix(a, a * 0.35 + m2.rgb * 0.65, m2.a);
	}
	if (!FRONT_FACING) { a *= 0.55; }
	vec3 N = normalize(NORMAL);
	vec2 n = r.xy * 2.0 - 1.0;
	vec3 px = dFdx(VERTEX);
	vec3 py = dFdy(VERTEX);
	vec2 ux = dFdx(UV);
	vec2 uy = dFdy(UV);
	vec3 va = cross(py, N);
	vec3 vb = cross(N, px);
	vec3 T = va * ux.x + vb * uy.x;
	vec3 B = va * ux.y + vb * uy.y;
	float m = max(dot(T, T), dot(B, B));
	if (m > 0.0 && c != 8) {
		m = inversesqrt(m);
		N = normalize(T * (n.x * m) - B * (n.y * m) + N * sqrt(max(1.0 - dot(n, n), 0.05)));
	}
	NORMAL = N;
	ALBEDO = min(a, vec3(1.0));
	ROUGHNESS = clamp(r.b, 0.1, 1.0);
	METALLIC = r.a * 0.6;
	SPECULAR = c < 4 ? 0.3 : 0.35;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	BACKLIGHT = c < 4 ? vec3(0.34, 0.09, 0.05) : ALBEDO * 0.10 * (1.0 - METALLIC);      // oreilles et doigts rougissent devant le soleil
#endif
}
