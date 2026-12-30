// Les animaux de Quaternius : la couleur est dans les sommets (linéaire) ; transparence nulle : l'œil, qui peut luire.
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx;
uniform vec3 teinte = vec3(1.0);
uniform float pale : hint_range(0.0, 1.0) = 0.0;
uniform vec3 yeux : source_color = vec3(0.0);

void fragment() {
	vec3 c = COLOR.rgb;
	c = mix(c, vec3(0.35 + 0.6 * dot(c, vec3(0.4, 0.5, 0.1))), pale) * teinte;
	c = OUTPUT_IS_SRGB ? pow(c, vec3(0.4545)) : c;
	ALBEDO = c;
	EMISSION = COLOR.a < 0.5 ? yeux * 2.0 : vec3(0.0);
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
}
