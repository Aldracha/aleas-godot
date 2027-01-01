// Perles, boutons, pierres, breloques, rubans : la couleur est dans les sommets ; UV.x : part de métal, UV.y : rugosité.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
varying vec3 teinte;
void vertex() {
	teinte = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));
}
void fragment() {
	ALBEDO = teinte;
	METALLIC = UV.x;
	ROUGHNESS = UV.y;
	SPECULAR = 0.5;
	CLEARCOAT = UV.y < 0.25 ? 0.6 : 0.0;
	CLEARCOAT_ROUGHNESS = 0.1;
}
