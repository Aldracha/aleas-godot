// Les poussières et le pollen ne se voient que dans le soleil : éclairés comme un objet, ils s'éteignent à l'ombre.
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, ambient_light_disabled, specular_disabled, diffuse_lambert_wrap;

varying float vif;

void vertex() {
	float g = float(INSTANCE_ID) * 0.217;
	vif = 0.45 + 0.55 * sin(TIME * (0.9 + fract(g * 7.0)) + g * 50.0);
	mat4 face = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	float t = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * face * mat4(vec4(t, 0.0, 0.0, 0.0), vec4(0.0, t, 0.0, 0.0), vec4(0.0, 0.0, t, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	ALBEDO = vec3(1.0, 0.94, 0.8) * max(vif, 0.0) * smoothstep(1.0, 0.1, r) * COLOR.a;
	ROUGHNESS = 1.0;
	BACKLIGHT = vec3(1.0);
}
