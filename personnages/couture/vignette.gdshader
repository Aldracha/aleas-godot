// Aperçu à plat d'une étoffe ou d'un motif, dans les boutons de l'atelier de couture.
shader_type canvas_item;
uniform sampler2D motif : filter_linear_mipmap, repeat_enable, hint_default_black;
uniform sampler2D etoffe : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform vec3 fond : source_color = vec3(0.8);
uniform vec3 m1 : source_color = vec3(0.9, 0.8, 0.5);
uniform vec3 m2 : source_color = vec3(0.95, 0.93, 0.88);
uniform vec3 m3 : source_color = vec3(0.3, 0.4, 0.55);
uniform vec2 rep = vec2(1.0);
uniform float trame = 0.0;
void fragment() {
	vec3 m = texture(motif, UV * rep).rgb;
	vec3 c = mix(mix(mix(fond, m1, m.r), m2, m.g), m3, m.b);
	c *= mix(1.0, 0.40 + 0.72 * texture(etoffe, UV * 1.0).b, trame);
	COLOR = vec4(c, 1.0);
}
