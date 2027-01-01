// Vu depuis l'atelier des mines : le terrain n'est plus qu'un voile, avec une ligne tous les 5 m de hauteur et le tracé des eaux.
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D hauteurs : filter_linear, repeat_disable;
uniform float taille = 1024.0;
uniform float mer = 2.0;
varying vec3 ici;

void vertex() {
	ici = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	ici.y = textureLod(hauteurs, (ici.xz + 0.5) / taille, 0.0).r;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(ici, 1.0)).xyz;
}

void fragment() {
	float h = textureLod(hauteurs, (ici.xz + 0.5) / taille, 0.0).r;
	float d = fwidth(h);
	float x = abs(fract(h / 5.0 - 0.5) - 0.5) * 5.0;
	float l = 1.0 - smoothstep(0.0, max(d * 1.4, 0.02), x);
	float dix = abs(fract(h / 25.0 - 0.5) - 0.5) * 25.0;
	float gros = 1.0 - smoothstep(0.0, max(d * 2.2, 0.03), dix);
	float eau = step(h, mer);
	float loin = smoothstep(420.0, 160.0, length(VERTEX));
	ALBEDO = mix(vec3(0.55, 0.72, 0.60), vec3(0.35, 0.62, 0.85), eau);
	ALPHA = (max(l * 0.30, gros * 0.55) * smoothstep(4.0, 1.0, d) + 0.05 + eau * 0.08) * loin;
}
