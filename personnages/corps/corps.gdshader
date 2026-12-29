// Peau, tissus, cuir, cheveux, yeux et métal d'un personnage, en un seul matériau : la couleur est dans les sommets,
// la matière dans leur transparence (en dixièmes) ; le grain et les marques du visage viennent de deux petites images.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D marques : source_color, filter_linear_mipmap;
uniform sampler2D matieres : filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 teinte;
varying float matiere;

void vertex() {
	teinte = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));
	matiere = COLOR.a * 10.0;
}

void fragment() {
	vec3 c = teinte;
	int m = int(matiere + 0.5);
	float rude = 0.88;
	float metal = 0.0;
	float brillant = 0.3;
	if (m == 0) {                        // peau : cicatrices, tatouages, taches de rousseur
		vec4 a = texture(marques, UV);
		vec4 b = texture(marques, UV2);
		c = mix(c, c * 0.35 + a.rgb * 0.65, a.a);
		c = mix(c, c * 0.35 + b.rgb * 0.65, b.a);
		rude = 0.62;
		brillant = 0.35;
	} else if (m == 4) {                 // yeux
		rude = 0.18;
		brillant = 0.5;
	} else if (m == 5) {                 // métal
		rude = 0.38;
		metal = 0.7;
	} else {
		vec4 g = texture(matieres, UV * (m == 8 ? 1.6 : 1.0));
		float grain = m == 2 ? g.g : (m == 3 || m == 6 ? g.b : (m == 7 ? g.a * (0.7 + 0.4 * g.r) : g.r));
		c *= 0.55 + 0.62 * grain;
		if (m == 2) { rude = 0.62; }
		if (m == 3) { rude = 0.55; brillant = 0.4; }
		if (m == 8) { rude = 0.42; metal = 0.55; }
	}
	if (!FRONT_FACING) { c *= 0.55; }
	ALBEDO = c;
	ROUGHNESS = rude;
	METALLIC = metal;
	SPECULAR = brillant;
}
