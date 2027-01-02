// Une touffe d'herbe. Sa couleur part de celle du sol (même image, même bruit, même saison) pour s'y fondre au pied ; le vent et les
// passants la couchent ; chaque brin est tourné, allongé ou effacé au hasard, pour que deux touffes ne se ressemblent pas ; elle rapetisse au bord du cercle dessiné, si bien qu'on ne la voit ni apparaître ni disparaître.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

global uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
global uniform float mouille;
uniform vec3 pied : source_color = vec3(0.25, 0.345, 0.135);
uniform vec3 teinte = vec3(1.0);
uniform float portee = 40.0;
uniform float grandeur = 1.0;
uniform float neige = 0.0;
uniform vec4 passants[6];              // place et rayon de ceux qui marchent dedans

varying vec3 coul;
varying float haut;

float de(float n) { return fract(sin(n) * 43758.5453); }

void vertex() {
	vec3 ici = MODEL_MATRIX[3].xyz;
	// UV : le pied du brin dans la touffe ; UV2.x : lequel ; COLOR.a : le hasard de la touffe
	float brin = UV2.x * 91.7 + COLOR.a * 517.3;
	float tourne = (de(brin) - 0.5) * 3.4;
	float long = de(brin + 3.1) < 0.16 ? 0.0 : mix(0.5, 1.32, de(brin + 7.7));          // un sur six manque
	vec2 autour = (VERTEX.xz - UV) * mix(0.8, 1.2, long);
	float ct = cos(tourne);
	float st = sin(tourne);
	autour = vec2(ct * autour.x - st * autour.y, st * autour.x + ct * autour.y);
	VERTEX.xz = UV * mix(0.7, 1.9, de(brin + 12.9)) + autour * step(0.01, long);
	VERTEX.y *= long;
	NORMAL.xz = vec2(ct * NORMAL.x - st * NORMAL.z, st * NORMAL.x + ct * NORMAL.z);
	haut = clamp(VERTEX.y / 0.55, 0.0, 1.0);
	float loin = distance(ici.xz, MAIN_CAM_INV_VIEW_MATRIX[3].xz);
	float qui = fract(sin(dot(floor(ici.xz * 9.0), vec2(12.9898, 78.233))) * 43758.5453);
	float reste = smoothstep(portee, portee * 0.72, loin + qui * portee * 0.12) * grandeur;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX * vec3(1.0, reste, 1.0), 1.0)).xyz;
	// les mêmes taches que le sol (SolRendu)
	vec4 g = textureLod(bruit, ici.xz / 97.0, 0.0);
	vec4 m = textureLod(bruit, ici.xz / 23.0 + 0.37, 1.0);
	vec3 t = mix(vec3(0.80, 0.88, 0.82), vec3(1.16, 1.07, 0.86), g.r * 0.65 + m.a * 0.35);
	vec3 bas = pied * teinte * t * (OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2)));
	vec3 bout = bas * vec3(2.0, 1.75, 1.2) + vec3(0.012, 0.014, 0.0);
	coul = mix(bas * 0.85, bout, haut * haut * 0.55 + haut * 0.45) * (0.86 + 0.28 * qui);
	coul = mix(coul, vec3(0.80, 0.85, 0.92), neige * smoothstep(0.35, 0.95, haut) * 0.85);
	// le vent : de longues rafales qui courent sur le pré, et un frisson par brin
	float p = haut * haut * reste;
	float rafale = textureLod(bruit, ici.xz / 46.0 - vec2(TIME * 0.035, TIME * 0.021), 0.0).r;
	float cap = 0.53 + (g.a - 0.5) * 2.4 + (qui - 0.5) * 1.3;          // le vent tourne d'un pré à l'autre, et chaque touffe y cède à sa façon
	vec2 pousse = vec2(cos(cap), sin(cap)) * ((rafale - 0.40) * mix(0.18, 0.42, COLOR.a) + sin(TIME * 3.1 + w.x * 1.9 + w.z * 1.3 + qui * 6.0) * 0.035);
	for (int k = 0; k < 6; k++) {
		vec2 d = ici.xz - passants[k].xz;
		float l = length(d);
		float r = passants[k].w;
		if (l < r && abs(passants[k].y - ici.y) < 1.5) {
			float f = 1.0 - l / r;
			pousse = mix(pousse, d / max(l, 0.05) * 0.45, f);
			w.y -= p * f * 0.16;
		}
	}
	w.xz += pousse * p;
	w.y -= dot(pousse, pousse) * p * 0.35;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	NORMAL = normalize(mix(vec3(0.0, 1.0, 0.0), NORMAL, 0.22));
}

void fragment() {
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	NORMAL = normalize(mix(NORMAL, normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz), 0.7));
	ALBEDO = coul * mix(1.0, 0.72, mouille);
	ROUGHNESS = mix(0.82, 0.38, mouille);
	SPECULAR = 0.16 + 0.2 * mouille;
	BACKLIGHT = coul * vec3(0.9, 0.85, 0.35) * haut * 0.9;       // à contre-jour, les brins s'allument
}
