// Les gouttes qui éclatent au sol, autour de l'œil : tout se calcule ici, d'après la carte des hauteurs (rien à faire pour le processeur).
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled;

global uniform vec3 clarte;
uniform sampler2D hauteurs : filter_linear, repeat_disable;
uniform float taille = 1024.0;
uniform float niveau = 7.0;
uniform float rayon = 14.0;
varying float age;

void vertex() {
	float i = float(INSTANCE_ID);
	float t = TIME * 2.6 + fract(i * 0.618) * 10.0;
	float tour = floor(t);
	age = fract(t);
	vec2 a = fract(sin(vec2(i * 12.9898 + tour * 3.17, i * 78.233 + tour * 7.91)) * 43758.5453);
	vec2 o = INV_VIEW_MATRIX[3].xz;
	vec2 p = o + vec2(cos(a.x * 6.2832), sin(a.x * 6.2832)) * sqrt(a.y) * rayon;
	float y = max(textureLod(hauteurs, (p + 0.5) / taille, 0.0).r, niveau) + 0.02;
	float g = 0.05 + 0.07 * age;
	vec3 d = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 w = vec3(p.x, y, p.y) + d * VERTEX.x * g * 2.0 + vec3(0.0, (VERTEX.y + 0.5) * g * 1.3, 0.0);
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	MODELVIEW_MATRIX = mat4(1.0);
}

void fragment() {
	// une petite couronne
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float c = abs(length(vec2(p.x, p.y * 1.3)) - (0.35 + 0.5 * age));
	ALBEDO = vec3(0.85, 0.92, 1.0) * clarte * 1.2;
	ALPHA = smoothstep(0.16, 0.0, c) * (1.0 - age) * 0.5;
}
