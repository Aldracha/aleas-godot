// Le ciel, en haute dynamique (HDR) : il éclaire le monde et s'y reflète, comme une photo HDRI, mais il suit l'heure, la saison et la
// météo. Dégradé, halo et disque du soleil, lune, étoiles, et deux couches de nuages faites d'un bruit qui défile.
shader_type sky;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
render_mode use_half_res_pass;            // les nuages se calculent en demi-finesse ; le rendu simple ne sait pas le faire
#endif

global uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform vec3 haut : source_color = vec3(0.3, 0.5, 0.85);
uniform vec3 horizon : source_color = vec3(0.72, 0.78, 0.82);
uniform vec3 sol : source_color = vec3(0.3, 0.32, 0.3);
uniform vec3 vers_soleil = vec3(0.0, 1.0, 0.0);
uniform vec3 couleur_soleil : source_color = vec3(1.0, 0.95, 0.88);
uniform vec3 vers_lune = vec3(0.0, -1.0, 0.0);
uniform float jour = 1.0;
uniform float aube = 0.0;
uniform float couvert = 0.35;        // 0 : ciel vide ; 1 : bouché
uniform float temps = 0.0;
uniform float brume = 0.0;          // épaisseur de la brume au-dessus de nos têtes : elle mange l'horizon, puis tout le ciel
uniform float eclat = 1.0;

float alea(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float amas(vec2 p) {
	float a = textureLod(bruit, p, 0.0).r * 0.58 + textureLod(bruit, p * 2.7 + 0.31, 0.0).a * 0.27 + textureLod(bruit, p * 7.1 + 0.7, 0.0).r * 0.15;
	return a;
}

vec3 fond(vec3 d) {
	float h = max(d.y, 0.0);
	vec3 c = mix(horizon, haut, 1.0 - pow(1.0 - h, 2.6));
	c = mix(c, horizon * 1.04, exp(-h * 14.0) * 0.6);
	float s = max(dot(d, vers_soleil), 0.0);
	// la lumière s'étale autour du soleil, et rougit l'horizon de son côté au lever et au coucher
	c += couleur_soleil * (pow(s, 6.0) * 0.10 + pow(s, 90.0) * 0.35) * jour * (1.0 - couvert * 0.75);
	c += vec3(1.0, 0.42, 0.16) * aube * pow(s, 3.0) * exp(-h * 5.0) * 0.55 * (1.0 - couvert * 0.6);
	if (d.y < 0.0) { c = mix(horizon, sol, smoothstep(0.0, 0.35, -d.y)); }
	return c;
}

vec4 nuages(vec3 d) {
	// les nuages : densité en transparence, lumière en couleur
	vec4 n = vec4(0.0);
	if (d.y > 0.015) {
		vec2 p = d.xz / (d.y + 0.16) * 0.085 + vec2(temps * 0.0011, temps * 0.0004);
		float a = amas(p);
		float seuil = mix(0.80, 0.16, couvert);
		float dens = smoothstep(seuil, seuil + mix(0.20, 0.34, couvert), a);
		// plus épais vers le soleil : plus sombre
		vec2 vs = vers_soleil.xz * 0.012;
		float ombre = clamp((amas(p + vs) - a) * 3.2 + 0.5, 0.0, 1.0);
		float s = max(dot(d, vers_soleil), 0.0);
		vec3 clair = mix(horizon * 1.15, couleur_soleil * 1.25, 0.6 * jour) * mix(0.16, 1.0, jour);
		vec3 creux = mix(haut, horizon, 0.65) * mix(0.55, 0.42, couvert);
		vec3 c = mix(clair, creux, ombre * (0.55 + 0.35 * couvert) + smoothstep(0.5, 1.0, dens) * 0.22);
		c += couleur_soleil * pow(s, 14.0) * (1.0 - dens) * 0.9 * jour;            // le bord s'illumine devant le soleil
		c += vec3(1.0, 0.45, 0.22) * aube * pow(s, 2.0) * 0.5;
		n = vec4(c, dens * smoothstep(0.015, 0.16, d.y) * 0.96);
	}
	return n;
}

void sky() {
	vec3 d = EYEDIR;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	if (AT_HALF_RES_PASS) {
		vec4 n = nuages(d);
		COLOR = n.rgb;
		ALPHA = n.a;
	} else
#endif
	{
		vec3 c = fond(d);
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
		vec4 n = HALF_RES_COLOR;
#else
		vec4 n = nuages(d);
#endif
		if (!AT_CUBEMAP_PASS) {
			float nuit = (1.0 - jour) * (1.0 - smoothstep(0.42, 0.8, couvert) * 0.97);          // ni lune ni étoiles sous un ciel bouché
			if (nuit > 0.02 && d.y > 0.0) {
				vec3 g = d * 190.0;
				vec3 q = floor(g);
				float a = alea(q);
				if (a > 0.9965) {
					float r = length(fract(g) - 0.5);
					float scint = 0.75 + 0.25 * sin(temps * 3.0 + a * 900.0);
					c += vec3(0.85, 0.9, 1.0) * smoothstep(0.34, 0.0, r) * scint * nuit * (a - 0.9965) * 900.0 * smoothstep(0.0, 0.2, d.y) * 0.5;
				}
				// une traînée pâle, la voie lactée
				float v = exp(-pow(dot(d, normalize(vec3(0.5, 0.35, -0.8))) * 3.4, 2.0));
				c += vec3(0.10, 0.11, 0.17) * v * (textureLod(bruit, vec2(d.x + d.z * 0.6, d.y * 1.2) * 0.8, 0.0).r * 0.6 + textureLod(bruit, vec2(d.z - d.x * 0.4, d.y) * 2.3, 0.0).a * 0.4) * nuit * 0.34;
				float l = dot(d, vers_lune);
				float disque = smoothstep(0.99955, 0.99968, l);
				c += vec3(0.85, 0.9, 1.0) * (disque * (1.5 - 0.6 * textureLod(bruit, d.xz * 12.0, 0.0).a) + pow(max(l, 0.0), 700.0) * 0.16 + pow(max(l, 0.0), 30.0) * 0.03) * nuit;
			}
			float s = dot(d, vers_soleil);
			c += couleur_soleil * smoothstep(0.99975, 0.99990, s) * 14.0 * step(0.0, d.y) * jour * (1.0 - couvert * 0.9);
		}
		c = mix(c, n.rgb, n.a);
		// la brume : on en traverse d'autant plus qu'on regarde bas ; sa couleur est celle qui noie les lointains, rien ne se découpe
		c = mix(c, horizon, 1.0 - exp(-brume / (max(d.y, 0.0) + 0.03)));
		COLOR = c * eclat;
	}
}
