// Fumée, neige, feuilles : un carré tourné vers l'œil, rongé par du bruit (« trouble ») et éclairé par l'air du moment (« clarte »).
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled;

global uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
global uniform vec3 clarte;
uniform float trouble = 0.0;          // 0 : rond net ; 1 : volute
uniform float feuille = 0.0;          // 1 : une feuille au lieu d'un rond

varying vec2 graine;

void vertex() {
	float a = INSTANCE_CUSTOM.x;
	graine = vec2(fract(INSTANCE_CUSTOM.x * 1.7 + float(INSTANCE_ID) * 0.37), float(INSTANCE_ID) * 0.217);
	mat4 face = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	face = face * mat4(vec4(cos(a), -sin(a), 0.0, 0.0), vec4(sin(a), cos(a), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	if (feuille > 0.5) { face[1] *= 0.35 + 0.65 * abs(sin(TIME * 2.3 + graine.y * 40.0)); }        // elle tournoie
	face *= mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * face;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a;
	if (feuille > 0.5) {
		a = smoothstep(1.0, 0.85, abs(p.x) / max(0.02, 0.62 * (1.0 - p.y * p.y)));
	} else if (trouble > 0.0) {
		float n = texture(bruit, UV * 0.32 + graine + vec2(0.0, TIME * 0.02)).r * 0.65 + texture(bruit, UV * 0.9 - graine).a * 0.35;
		a = smoothstep(1.0, 0.15, r + (n - 0.5) * 1.5 * trouble) * smoothstep(1.0, 0.75, r);
	} else {
		a = smoothstep(1.0, 0.35, r);
	}
	ALBEDO = COLOR.rgb * clarte;
	ALPHA = a * COLOR.a;
}
