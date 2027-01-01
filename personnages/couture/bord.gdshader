// Ce qu'on coud au bord d'un vêtement. UV.x : mètres le long du bord ; UV.y : de 0 (le bord) à 1.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform int genre = 0;                    // 0 galon, 1 dentelle, 2 franges, 3 fourrure
uniform vec3 fond : source_color = vec3(0.8);
uniform sampler2D motif : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_black;
uniform sampler2D etoffe : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 m1 : source_color;
uniform vec3 m2 : source_color;
uniform vec3 m3 : source_color;
uniform vec3 fil = vec3(0.0);
uniform float large = 0.03;               // largeur de la bande, en mètres
uniform float metal = 0.0;

void fragment() {
	vec2 u = vec2(UV.x / large, UV.y);
	vec3 c = fond;
	float or_ = metal;
	float rude = 0.85;
	if (genre == 0) {
		vec3 m = texture(motif, vec2(u.x / 4.0, u.y)).rgb;
		vec4 g = texture(etoffe, UV * vec2(1.0, large) * 24.0);
		c = mix(mix(mix(c, m1, m.r), m2, m.g), m3, m.b);
		or_ = mix(or_, 1.0, clamp(dot(m, fil), 0.0, 1.0));
		c *= 0.55 + 0.6 * g.b;
		c *= 0.72 + 0.28 * smoothstep(0.0, 0.07, min(u.y, 1.0 - u.y));
		rude = mix(0.72, 0.34, or_);
	} else if (genre == 1) {
		float a = texture(motif, vec2(u.x / 2.0, u.y)).r;
		ALPHA = a;
		ALPHA_SCISSOR_THRESHOLD = 0.42;
		c *= 0.80 + 0.2 * a;
		rude = mix(0.8, 0.4, or_);
	} else if (genre == 2) {
		float k = UV.x * 150.0;
		float h = fract(sin(floor(k) * 78.233) * 43758.5);
		ALPHA = u.y < 0.10 ? 1.0 : step(abs(fract(k) - 0.5), 0.40 - 0.12 * u.y) * step(u.y, 0.82 + 0.18 * h);
		ALPHA_SCISSOR_THRESHOLD = 0.5;
		c *= (0.7 + 0.45 * h) * (u.y < 0.10 ? 0.8 : 1.0);
	} else {
		vec4 g = texture(etoffe, vec2(UV.x * 7.0, UV.y * large * 7.0 * 2.5));
		c *= 0.35 + 1.0 * g.b;
		rude = 0.95;
		NORMAL = normalize(NORMAL + vec3((g.xy - 0.5) * 1.2, 0.0));
	}
	ALBEDO = (FRONT_FACING ? 1.0 : 0.7) * min(c, vec3(1.0));
	ROUGHNESS = rude;
	METALLIC = or_ * 0.75;
	SPECULAR = 0.35;
	if (genre == 3) { RIM = 0.5; RIM_TINT = 0.8; }
}
