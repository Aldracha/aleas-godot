// Une étoffe cousue : sa teinte, son tissage, et un motif de trois couleurs qui se répète. UV en mètres. Sur la poitrine
// (COLOR.r = 1), un emblème. L'envers se voit dans les manches et sous les jupes. Notes : docs/couture.md
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec3 fond : source_color = vec3(0.8);
uniform vec3 envers : source_color = vec3(0.5);
uniform sampler2D etoffe : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D motif : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_black;
uniform sampler2D embleme : filter_linear_mipmap_anisotropic, repeat_disable, hint_default_black;
uniform vec3 m1 : source_color;
uniform vec3 m2 : source_color;
uniform vec3 m3 : source_color;
uniform vec3 fil = vec3(0.0);            // 1 : cette couleur du motif est un fil de métal
uniform vec4 pose = vec4(1.0, 0.0, 0.0, 0.0);   // répétitions par mètre, angle
uniform vec3 e1 : source_color;
uniform vec3 e2 : source_color;
uniform vec3 e3 : source_color;
uniform vec3 efil = vec3(0.0);
uniform vec2 eou = vec2(0.0, 0.0);       // hauteur du centre sous le cou, taille ; 0 : pas d'emblème
uniform float grain = 10.0;              // répétitions du tissage par mètre
uniform float metal = 0.0;
uniform float lustre = 0.0;              // liseré clair à contre-jour : velours, soie, laine
uniform float eclat = 0.35;

varying vec2 zone;

void vertex() {
	zone = COLOR.rg;
}

void fragment() {
	vec4 g = texture(etoffe, UV * grain);
	float ca = cos(pose.y);
	float sa = sin(pose.y);
	vec3 m = texture(motif, mat2(vec2(ca, sa), vec2(-sa, ca)) * UV * pose.x).rgb;
	vec3 c = fond;
	float or_ = metal * 0.35;
	c = mix(c, m1, m.r);
	c = mix(c, m2, m.g);
	c = mix(c, m3, m.b);
	or_ = mix(or_, 1.0, clamp(dot(m, fil), 0.0, 1.0));
	if (eou.y > 0.0 && zone.x > 0.5) {
		vec2 p = (UV - vec2(0.0, eou.x)) / eou.y + 0.5;
		if (all(greaterThan(p, vec2(0.0))) && all(lessThan(p, vec2(1.0)))) {
			vec3 e = texture(embleme, p).rgb;
			c = mix(c, e1, e.r);
			c = mix(c, e2, e.g);
			c = mix(c, e3, e.b);
			or_ = mix(or_, dot(e, efil), clamp(e.r + e.g + e.b, 0.0, 1.0));
		}
	}
	c *= 0.40 + 0.62 * g.b;
	if (!FRONT_FACING) {
		c = envers * (0.40 + 0.62 * g.b) * 0.62;
		or_ = 0.0;
	}
	vec3 N = normalize(NORMAL);
	vec2 n = g.xy * 2.0 - 1.0;
	vec3 px = dFdx(VERTEX);
	vec3 py = dFdy(VERTEX);
	vec2 ux = dFdx(UV);
	vec2 uy = dFdy(UV);
	vec3 va = cross(py, N);
	vec3 vb = cross(N, px);
	vec3 T = va * ux.x + vb * uy.x;
	vec3 B = va * ux.y + vb * uy.y;
	float l = max(dot(T, T), dot(B, B));
	float loin = clamp(1.0 - length(vec2(length(ux), length(uy))) * grain * 3.0, 0.0, 1.0);     // de loin, le tissage ne se voit plus
	if (l > 0.0) {
		l = inversesqrt(l);
		N = normalize(T * (n.x * l * loin) - B * (n.y * l * loin) + N * sqrt(max(1.0 - dot(n, n) * loin, 0.05)));
	}
	NORMAL = N;
	ALBEDO = min(c, vec3(1.0));
	ROUGHNESS = clamp(mix(g.a, 0.34, or_), 0.1, 1.0);
	METALLIC = or_ * 0.75;
	SPECULAR = eclat;
	RIM = lustre;
	RIM_TINT = 0.75;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	BACKLIGHT = ALBEDO * 0.10 * (1.0 - or_);
#endif
}
