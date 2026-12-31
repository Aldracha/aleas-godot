class_name Halos
extends MultiMeshInstance3D
## Une tache de clarté au sol sous les flammes trop nombreuses ou trop lointaines pour éclairer vraiment (Flamme.gerer) : de loin,
## une rue garde ses lumières. Un seul dessin pour toutes.

const MAX := 160

static var _seul: Halos


static func montrer(l: Array, cam: Camera3D) -> void:
	if l.is_empty() and (_seul == null or not is_instance_valid(_seul)):
		return
	if not is_instance_valid(_seul) or not _seul.is_inside_tree():
		if cam == null or not cam.is_inside_tree():
			return
		_seul = Halos.new()
		_seul._preparer()
		cam.get_viewport().add_child(_seul)
	_seul._placer(l)


func _preparer() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	top_level = true
	var q := PlaneMesh.new()
	q.size = Vector2(2, 2)
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float f = clamp(1.0 - r, 0.0, 1.0);
	ALBEDO = COLOR.rgb * f * f;
}
"""
	q.material = m
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = q
	multimesh.instance_count = MAX
	multimesh.visible_instance_count = 0
	custom_aabb = AABB(Vector3(-5000, -500, -5000), Vector3(10000, 1500, 10000))


func _placer(l: Array) -> void:
	var n := mini(l.size(), MAX)
	for k in n:
		var f: Flamme = l[k][1]
		var p: Vector3 = l[k][2]
		var r := f.portee * 0.55
		multimesh.set_instance_transform(k, Transform3D(Basis().scaled(Vector3(r, 1, r)), Vector3(p.x, p.y - f.pied + 0.06, p.z)))
		multimesh.set_instance_color(k, Color(0.34, 0.2, 0.08))
	multimesh.visible_instance_count = n
