// Un chemin posé sur le sol d'une galerie : la matière du sol (pavés, dalles, terre…), au bord irrégulier. Le maillage suit la trame
// du sol de la mine ; UV2 porte la distance au bord du chemin et celle à la paroi.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

global uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform sampler2D matiere : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_enable, hint_normal;
uniform float echelle = 0.3;
uniform float use = 0.0;               // un chemin usé laisse voir la roche par endroits
uniform float net = 0.0;               // 1 : bord net (pavés, dalles) ; 0 : bord fondu (terre, sable)
uniform vec3 teinte : source_color = vec3(1.0);
uniform float atelier = 0.0;

varying vec3 ici;

void vertex() {
	ici = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 g = texture(bruit, ici.xz / 5.1);
	vec4 f = texture(bruit, ici.xz / 1.3);
	float d = UV2.x + (g.r - 0.5) * 0.45 + (f.a - 0.5) * 0.3;
	float a = mix(smoothstep(0.30, -0.30, d), smoothstep(0.05, -0.05, d), net);
	a *= 1.0 - use * smoothstep(0.45, 0.75, g.a);
	a *= step(UV2.y, -0.02);                         // rien dans la roche
	vec3 c = texture(matiere, ici.xz * echelle).rgb * teinte;
	ALBEDO = c * (0.72 + 0.42 * g.r);
	ALPHA = a;
	ROUGHNESS = 0.92;
	SPECULAR = 0.3;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	vec2 r = texture(relief, ici.xz * echelle).rg * 2.0 - 1.0;
	vec3 n = normalize(normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz) + vec3(r.x, 0.0, -r.y) * 0.8);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
#endif
	AO = mix(mix(0.5, 1.0, COLOR.r), 1.0, atelier);
	AO_LIGHT_AFFECT = 0.0;
}
