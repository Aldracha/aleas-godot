// Ce qui brille : flammes des foyers, braises, lucioles. S'ajoute à l'image, et déborde (HDR) pour que le halo du rendu l'attrape.
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;

global uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform float trouble = 0.0;
uniform float force = 1.0;
uniform float clignote = 0.0;

varying vec2 graine;
varying float vif;

void vertex() {
	graine = vec2(fract(INSTANCE_CUSTOM.x * 1.7 + float(INSTANCE_ID) * 0.37), float(INSTANCE_ID) * 0.217);
	vif = mix(1.0, smoothstep(0.55, 1.0, sin(TIME * (1.1 + fract(graine.y * 7.0)) + graine.y * 50.0)), clignote);
	mat4 face = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	face *= mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * face;
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float a = smoothstep(1.0, 0.0, r);
	if (trouble > 0.0) {
		float n = texture(bruit, UV * vec2(0.5, 0.3) + graine + vec2(0.0, TIME * 0.55)).r;
		a = smoothstep(0.95, 0.1, r + (n - 0.45) * 1.7 * trouble) * smoothstep(1.0, 0.7, r);
	} else {
		a = a * a;
	}
	ALBEDO = COLOR.rgb * (a * COLOR.a * force * vif);
}
