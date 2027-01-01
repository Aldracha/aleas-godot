// L'eau du lac et des rivières : vagues faites de bruit, fond qui s'efface avec la profondeur, écume au bord, ronds de pluie,
// et le reflet du paysage. Sur PC ce reflet est une vraie image prise par une deuxième caméra, en miroir sous la surface
// (scripts/client/reflet.gd) ; ailleurs, l'eau ne reflète que le ciel.
shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, diffuse_burley, specular_schlick_ggx;

global uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
global uniform float mouille;
uniform sampler2D hauteurs : filter_linear, repeat_disable;       // hauteur du sol, un point par mètre
uniform sampler2D reflet : filter_linear, repeat_disable;
uniform float miroir = 0.0;                                       // 1 : « reflet » est à jour
global uniform float niveau_miroir;                               // la hauteur du plan que « reflet » montre
uniform float taille = 1024.0;
uniform vec3 claire : source_color = vec3(0.20, 0.40, 0.38);
uniform vec3 profonde : source_color = vec3(0.025, 0.10, 0.13);
uniform vec3 ecume : source_color = vec3(0.86, 0.92, 0.93);

varying vec3 monde;
varying vec2 courant;                  // vitesse de l'eau (UV2) : les rivières du mode créatif
varying vec3 droit;

void vertex() {
	monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	courant = UV2;
	droit = NORMAL;
}

float houle(vec2 p, float t) {
	return texture(bruit, p * 0.055 + vec2(t * 0.010, t * 0.006)).r * 1.0
		+ texture(bruit, p * 0.13 - vec2(t * 0.011, -t * 0.014)).a * 0.42
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
		+ texture(bruit, p * 0.41 + vec2(-t * 0.021, t * 0.017)).r * 0.13
#endif
		;
}

// la houle emportée par le courant : deux vagues qui se relaient, pour que le dessin avance sans s'étirer
vec2 pentes(vec2 p, float t, float e) {
	float h0 = houle(p, t);
	return vec2(houle(p + vec2(e, 0.0), t) - h0, houle(p + vec2(0.0, e), t) - h0) / e;
}

vec2 gouttes(vec2 p, float t) {
	vec2 n = vec2(0.0);
	for (int k = 0; k < 2; k++) {
		vec2 q = p * (k == 0 ? 1.9 : 2.9) + float(k) * 7.3;
		vec2 c = floor(q);
		vec2 a = fract(sin(vec2(dot(c, vec2(127.1, 311.7)), dot(c, vec2(269.5, 183.3)))) * 43758.5453);
		vec2 d = fract(q) - 0.5 - (a - 0.5) * 0.5;
		float age = fract(t * (0.8 + 0.5 * a.x) + a.y);
		float r = length(d);
		n += d / max(r, 0.01) * sin((r - age * 0.42) * 46.0) * smoothstep(0.07, 0.0, abs(r - age * 0.42)) * (1.0 - age);
	}
	return n;
}

void fragment() {
	vec2 p = monde.xz;
	float t = TIME;
	float loin = length(VERTEX);
	float fond = monde.y - textureLod(hauteurs, (p + 0.5) / taille, 0.0).r;
	// la pente des vagues, plus calme au bord
	float e = 0.35;
	float vite = length(courant);
	float raide = smoothstep(0.985, 0.80, droit.y);                    // rapides et chutes
	float a0 = 0.0;
	float a1 = 0.0;
	float relais = 1.0;
	vec2 pente;
	if (vite > 0.05) {
		a0 = fract(t * 0.4);
		a1 = fract(t * 0.4 + 0.5);
		relais = abs(a0 * 2.0 - 1.0);
		pente = mix(pentes(p - courant * a0 * 2.5, t, e), pentes(p - courant * a1 * 2.5 + 7.3, t, e), relais) * (1.0 + vite * 0.9 + raide * 2.0);
	} else {
		pente = pentes(p, t, e);
	}
	pente *= mix(0.35, 1.0, smoothstep(0.0, 0.8, fond)) * 0.26 / (1.0 + loin * 0.006);
	if (mouille > 0.3 && loin < 35.0) {
		pente += gouttes(p, t) * 0.22 * smoothstep(35.0, 12.0, loin) * smoothstep(0.3, 0.9, mouille);
	}
	vec3 n = normalize(normalize(droit) + vec3(-pente.x, 0.0, -pente.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float fres = 0.02 + 0.98 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0);

	float d = max(fond, 0.0);
	vec3 c = mix(claire, profonde, 1.0 - exp(-d * 1.1));
	float a = mix(0.28, 0.965, 1.0 - exp(-d * 1.35));
	// l'écume : un liseré qui va et vient au bord
	float va = sin(t * 0.8 + texture(bruit, p * 0.05).r * 12.0) * 0.05;
	float g = texture(bruit, p * 0.32 + vec2(t * 0.02, -t * 0.013)).r * 0.6 + texture(bruit, p * 0.9 - vec2(t * 0.017, 0.0)).b * 0.4;
	float mousse = smoothstep(0.30 + va, 0.03, fond) * smoothstep(0.38, 0.62, g) * 0.75;
	if (vite > 0.05) {                 // des traînées d'écume filent avec l'eau, blanches dans les rapides
		float f0 = texture(bruit, (p - courant * a0 * 2.5) * 0.21).r * 0.6 + texture(bruit, (p - courant * a0 * 2.5) * 0.83).a * 0.4;
		float f1 = texture(bruit, (p - courant * a1 * 2.5 + 7.3) * 0.21).r * 0.6 + texture(bruit, (p - courant * a1 * 2.5 + 7.3) * 0.83).a * 0.4;
		float f = mix(f0, f1, relais);
		mousse = max(mousse, smoothstep(0.80 - 0.45 * raide - 0.10 * clamp(vite - 0.4, 0.0, 1.0), 0.95 - 0.30 * raide, f) * (0.35 + 0.6 * raide));
	}
	c = mix(c, ecume, mousse);
	a = max(a, mousse);
	a = mix(a, 1.0, fres * (1.0 - mousse));
	a *= smoothstep(-0.02, 0.07, fond);

#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	c = mix(c, vec3(0.16, 0.36, 0.44), 0.4);           // pas de reflet : une eau plus claire
#endif
	ALBEDO = c * (1.0 - 0.6 * fres);
	ALPHA = clamp(a, 0.0, 1.0);
	ROUGHNESS = mix(0.06, 0.16, smoothstep(20.0, 160.0, loin)) + mousse * 0.5;
	SPECULAR = 0.5 * (1.0 - mousse * 0.7);
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	float meme = smoothstep(0.5, 0.15, abs(monde.y - niveau_miroir));       // une autre eau, plus haute ou plus basse, garde le ciel
	if (miroir > 0.5 && meme > 0.0) {
		// la caméra miroir est tête en bas : on lit l'image à l'envers, un peu déplacée par les vagues
		vec2 uv = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) + vec2(n.x, n.z) * vec2(0.5, -0.9) * 0.16 / (1.0 + loin * 0.02);
		vec3 r = textureLod(reflet, clamp(uv, vec2(0.002), vec2(0.998)), 0.0).rgb;
		RADIANCE = vec4(r, meme * (1.0 - raide));
	}
#endif
}
