// Une langue de feu : un carré dressé qui tourne autour de son axe pour faire face à l'œil. Le feu y monte, rongé par du bruit, en trois
// tons francs (rouge, orange, jaune pâle) dans la manière des modèles du jeu. Il couvre ce qui est derrière (il se voit de jour) et
// déborde (HDR), pour que le halo du rendu l'attrape.
shader_type spatial;
render_mode blend_premul_alpha, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;

global uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform float graine = 0.0;
uniform float force = 1.3;
uniform float vite = 1.0;
uniform float large = 1.0;             // 1 : une torche ; davantage : un foyer, plus large que haut

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 oeil = normalize(INV_VIEW_MATRIX[3].xyz - o);
	vec3 axe = normalize(MODEL_MATRIX[1].xyz);
	axe = normalize(axe - oeil * dot(axe, oeil) * 0.55);             // vu de haut, il se redresse un peu vers nous
	vec3 cote = normalize(cross(axe, oeil));
	float l = length(MODEL_MATRIX[0].xyz);
	float h = length(MODEL_MATRIX[1].xyz);
	vec3 w = o + cote * VERTEX.x * l + axe * VERTEX.y * h;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
}

void fragment() {
	float y = 1.0 - UV.y;
	float t = TIME * vite + graine * 17.0;
	// la langue ondule, de plus en plus vers la pointe
	float onde = texture(bruit, vec2(graine + 0.13, y * 0.16 - t * 0.21)).r - 0.5;
	float x = (UV.x * 2.0 - 1.0) + onde * 1.15 * y + sin(t * 5.3 - y * 4.0) * 0.10 * y;
	// une goutte : ventrue en bas, effilée en haut
	float ventre = (0.80 * sqrt(clamp(y * 7.0, 0.0, 1.0)) * pow(1.0 - y, 0.72) + 0.02);
	float d = abs(x) / ventre;
	// ce qui monte dedans et la déchire
	float n = texture(bruit, vec2(x * 0.16 * large + graine, y * 0.20 - t * 0.46)).r * 0.62 + texture(bruit, vec2(x * 0.42 * large - graine, y * 0.44 - t * 0.83)).a * 0.38;
	float f = 1.0 - d * d * 0.85 - y * 0.50 + (n - 0.5) * (0.55 + 2.1 * y);
	f *= smoothstep(1.0, 0.82, y) * smoothstep(1.0, 0.8, abs(UV.x * 2.0 - 1.0));
	float a = smoothstep(0.10, 0.20, f);
	float orange = smoothstep(0.28, 0.46, f);
	float jaune = smoothstep(0.64, 0.86, f);
	vec3 c = mix(vec3(0.95, 0.085, 0.008), vec3(1.0, 0.30, 0.025), orange);
	c = mix(c, vec3(1.0, 0.68, 0.20), jaune);
	float eclat = mix(0.75, 1.15, orange) + 0.55 * jaune;
	a *= smoothstep(0.0, 0.06, y);
	ALBEDO = c * eclat * force * a;
	ALPHA = a * mix(0.62, 0.9, orange);
}
