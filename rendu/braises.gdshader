// Un lit de braises : du charbon noir, des fentes qui rougeoient et respirent.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley;

global uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform float vif = 1.0;               // 0 : éteint, de la cendre

varying vec3 ici;

void vertex() {
	ici = VERTEX;
}

void fragment() {
	float n = texture(bruit, ici.xz * 0.9).r * 0.6 + texture(bruit, ici.xz * 2.3 + 0.4).a * 0.4;
	float r = length(ici.xz);
	float souffle = 0.72 + 0.28 * sin(TIME * 1.3 + n * 9.0) * sin(TIME * 0.7 + ici.x * 5.0);
	float feu = smoothstep(0.46, 0.66, n + (0.30 - r) * 0.45) * souffle * vif;
	ALBEDO = mix(mix(vec3(0.30, 0.29, 0.28), vec3(0.035, 0.03, 0.03), vif * 0.85 + 0.1), vec3(0.20, 0.03, 0.01), feu);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = mix(vec3(0.9, 0.07, 0.005), vec3(1.0, 0.42, 0.07), feu) * feu * 2.6;
}
