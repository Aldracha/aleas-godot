// Arbres, plantes et roches du Stylized Nature MegaKit : une seule matière pour tout. Le numéro de la matière est dans la
// transparence des sommets ; une feuille d'arbre y porte sa clarté et un hasard, sa teinte vient de la palette et de la saison.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;

uniform sampler2DArray matieres : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 pin_sombre : source_color = vec3(0.07, 0.16, 0.09);
uniform vec3 pin_clair : source_color = vec3(0.30, 0.47, 0.20);
uniform vec3 feuillu_sombre : source_color = vec3(0.10, 0.20, 0.05);
uniform vec3 feuillu_clair : source_color = vec3(0.47, 0.60, 0.19);
uniform vec3 rond_sombre : source_color = vec3(0.09, 0.19, 0.07);
uniform vec3 rond_clair : source_color = vec3(0.40, 0.57, 0.20);
uniform float automne : hint_range(0.0, 1.0) = 0.0;        // les feuillus roussissent, chacun à sa façon
uniform float nu : hint_range(0.0, 1.0) = 0.0;             // ils perdent leurs feuilles
uniform float neige : hint_range(0.0, 1.0) = 0.0;          // blanc sur ce qui regarde le ciel
uniform vec3 herbe : source_color = vec3(1.0);             // teinte des herbes et des plantes
uniform float vent = 1.0;
global uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
global uniform float mouille;

varying vec3 teinte;
varying flat float couche;
varying float ciel;
varying vec3 monde;

float alea(vec2 p) {
	return fract(sin(dot(floor(p * 4.0), vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	couche = floor(COLOR.a * 255.0 / 16.0 + 0.5);
	int c = int(couche + 0.5);
	vec3 ici = MODEL_MATRIX[3].xyz;
	float qui = alea(ici.xz);
	vec3 brut = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));
	ciel = normalize(mat3(MODEL_MATRIX) * NORMAL).y;
	if (c == 4 || c == 6 || c == 7) {
		vec3 a = c == 4 ? pin_sombre : (c == 6 ? feuillu_sombre : rond_sombre);
		vec3 b = c == 4 ? pin_clair : (c == 6 ? feuillu_clair : rond_clair);
		float clair = COLOR.r;
		if (c != 4 && automne > 0.0) {
			// du jaune au rouge selon l'arbre, plus vert au cœur
			vec3 or_ = mix(vec3(0.72, 0.50, 0.07), mix(vec3(0.62, 0.24, 0.04), vec3(0.45, 0.09, 0.04), smoothstep(0.55, 0.9, qui)), smoothstep(0.2, 0.6, qui));
			b = mix(b, or_, automne * (0.65 + 0.35 * COLOR.g));
			a = mix(a, or_ * 0.32, automne * 0.8);
		}
		teinte = mix(a, b, clair) * (0.86 + 0.28 * COLOR.g) * mix(vec3(1.06, 1.0, 0.86), vec3(0.92, 1.0, 1.05), qui);
		if (c != 4 && COLOR.g < nu) {
			VERTEX = vec3(0.0);                    // feuille tombée
		}
	} else {
		teinte = brut * (c == 0 || c == 5 ? herbe * (0.9 + 0.2 * qui) : vec3(1.0));
	}
	monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// le vent : toute la plante penche un peu, les feuilles frémissent
	if (UV2.x > 0.0 && vent > 0.0) {
		vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float t = TIME;
		float houle = sin(t * 0.9 + ici.x * 0.13 + ici.z * 0.09) * 0.6 + sin(t * 2.1 + w.x * 0.5 + w.z * 0.4) * 0.4;
		float fremit = sin(t * 5.2 + UV2.y * 40.0 + w.x * 1.7) * 0.22;
		vec3 pousse = vec3(0.85, 0.0, 0.5) * (houle + 0.35 + fremit) * UV2.x * 0.16 * vent + vec3(0.0, fremit * UV2.x * 0.07 * vent, 0.0);
		VERTEX += pousse * mat3(MODEL_MATRIX) / max(dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz), 0.0001);
	}
}

void fragment() {
	int c = int(couche + 0.5);
	vec4 t = c == 0 ? vec4(1.0) : texture(matieres, vec3(UV, couche));
	if (c >= 4 && c <= 8) {
		// au loin l'image rapetisse et la découpe se mange : on la compense
		vec2 d = fwidth(UV) * 1024.0;
		float niveau = max(0.0, log2(max(max(d.x, d.y), 1.0)));
		if (t.a * (1.0 + niveau * 0.28) < 0.5) { discard; }
		if (!FRONT_FACING && c != 5) { NORMAL = -NORMAL; }       // une feuille s'éclaire comme la boule du feuillage, des deux côtés
	}
	vec3 coul = t.rgb * teinte;
	float blanc = neige * smoothstep(0.25, 0.7, ciel) * (c == 9 || c == 8 ? 0.0 : 0.92);
	bool feuille = (c >= 4 && c <= 8) || c == 0;
	float rude = c >= 9 ? 0.92 : 0.85;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	if (!feuille && c != 9) {
		// relief de l'écorce et de la pierre : le kit n'en a pas, on le lit dans la clarté de l'image
		const vec3 L = vec3(0.3, 0.55, 0.15);
		float pas = 1.0 / 512.0;
		float h = dot(t.rgb, L);
		vec2 pente = vec2(dot(texture(matieres, vec3(UV + vec2(pas, 0.0), couche)).rgb, L) - h, dot(texture(matieres, vec3(UV + vec2(0.0, pas), couche)).rgb, L) - h);
		vec3 N = normalize(NORMAL);
		vec3 a = cross(dFdy(VERTEX), N);
		vec3 b = cross(N, dFdx(VERTEX));
		vec3 T = a * dFdx(UV).x + b * dFdy(UV).x;
		vec3 B = a * dFdx(UV).y + b * dFdy(UV).y;
		float m = max(dot(T, T), dot(B, B));
		if (m > 0.0) { NORMAL = normalize(N - (T * pente.x + B * pente.y) * inversesqrt(m) * 5.0); }
		float g = texture(bruit, vec2(monde.x + monde.z, monde.y) / 2.7).r * 0.5 + texture(bruit, monde.xz / 6.1).a * 0.5;
		coul *= 0.80 + 0.40 * g;
		rude = clamp(rude + (0.5 - h) * 0.25, 0.4, 1.0);
		AO = clamp(0.55 + h * 0.9, 0.0, 1.0);
	}
#endif
	if (mouille > 0.0) {
		coul *= mix(1.0, feuille ? 0.85 : 0.62, mouille);
		rude = mix(rude, feuille ? 0.45 : 0.32, mouille);
	}
	ALBEDO = mix(coul, vec3(0.86, 0.9, 0.96), blanc);
	ROUGHNESS = rude;
	SPECULAR = feuille ? 0.12 + 0.2 * mouille : 0.25 + 0.2 * mouille;
	if (feuille) {
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
		BACKLIGHT = coul * vec3(0.95, 0.85, 0.35);  // translucidité : à contre-jour, la feuille s'allume, plus jaune
#else
		BACKLIGHT = coul * 0.35;                    // le soleil passe un peu au travers
#endif
	}
}
