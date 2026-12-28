class_name Accessoires
extends RefCounted
## Accessoires des gestes de travail (lot 2) : ce que le personnage a devant lui ou en main pendant qu'il travaille.
## Faits par code, comme les autres modèles (Formes._prim). « sol » : posés devant le personnage (repère du personnage,
## +Z devant) ; « main_d » et « main_g » : dans la main, l'avant-bras pendant vers -Y.

static var _cache := {}

const DESCRIPTION := {
	"taille_pierre": {"sol": ["bloc_pierre"], "main_d": "maillet", "main_g": "burin", "cache_outil": true},
	"scie": {"sol": ["buche_treteaux"], "main_d": "scie", "cache_outil": true},
	"rabot": {"sol": ["etabli_planche", "rabot"], "cache_outil": true},
	"marteau": {"main_d": "marteau", "cache_outil": true},
	"arrose": {"main_d": "arrosoir", "sol": ["gouttes"], "cache_outil": true},
	"recolte": {"main_d": "faucille", "main_g": "gerbe", "cache_outil": true},
	"seme": {"main_g": "sac_semence", "sol": ["graines"], "cache_outil": true},
	"tissage": {"main_d": "navette", "cache_outil": true},
	"cuisine": {"main_d": "louche", "cache_outil": true},
	"creuse": {"main_d": "pelle", "cache_outil": true},
	"arc": {"main_g": "arc", "cache_outil": true},
	"trait": {"sol": ["seau_lait"], "cache_outil": true},
	"boire": {"cache_outil": true},
	"manger": {"main_d": "bouchee", "cache_outil": true},
	"mains": {"cache_outil": true},
	"cueille": {"cache_outil": true},
}


static func pour(geste: String) -> Dictionary:
	return DESCRIPTION.get(geste, {})


static func instance(nom: String) -> Node3D:
	if nom in ["gouttes", "graines"]:
		return _particules(nom)
	var mi := MeshInstance3D.new()
	mi.name = nom
	if not _cache.has(nom):
		_cache[nom] = _mesh(nom)
	mi.mesh = _cache[nom]
	mi.material_override = Formes.materiau()
	match nom:
		"bloc_pierre":
			mi.position = Vector3(0, 0, 0.62)
		"buche_treteaux":
			mi.position = Vector3(0, 0, 0.6)
		"etabli_planche":
			mi.position = Vector3(0, 0, 0.75)
		"rabot":
			mi.position = Vector3(0, 0.83, 0.55)
		"seau_lait":
			mi.position = Vector3(0, 0, 0.5)
	return mi


static func _t(x: float, y: float, z: float, r := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(r), Vector3(x, y, z))


static func _mesh(nom: String) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var bois := Color("8a6440")
	var fonce := Color("5a3d26")
	var fer := Color("8d9298")
	match nom:
		"bloc_pierre":
			Formes._prim(st, Formes._boite(Vector3(0.62, 0.5, 0.42)), _t(0, 0.25, 0), Color("a59d8e"), 0.03)
			Formes._prim(st, Formes._boite(Vector3(0.5, 0.12, 0.34)), _t(0.03, 0.55, 0.02), Color("bdb5a4"), 0.02)
			for k in 5:
				Formes._prim(st, Formes._boite(Vector3(0.07, 0.04, 0.06)), _t(-0.35 + k * 0.17, 0.02, 0.28 - 0.05 * (k % 2)), Color("b3ab9b"), 0.0)
		"maillet":
			Formes._prim(st, Formes._cyl(0.018, 0.018, 0.28, 6), _t(0, 0, 0.1, Vector3(PI / 2, 0, 0)), bois)
			Formes._prim(st, Formes._cyl(0.055, 0.055, 0.15, 8), _t(0, 0, 0.24), Color("9a7650"))
		"burin":
			Formes._prim(st, Formes._cyl(0.014, 0.02, 0.24, 6), _t(0, -0.06, 0.03, Vector3(-0.35, 0, 0)), fer)
		"buche_treteaux":
			for x in [-0.42, 0.42]:
				for sg in [-1.0, 1.0]:
					Formes._prim(st, Formes._boite(Vector3(0.06, 0.78, 0.06)), _t(x, 0.36, sg * 0.12, Vector3(sg * 0.42, 0, 0)), fonce)
			Formes._prim(st, Formes._cyl(0.13, 0.13, 1.35, 9), _t(0, 0.72, 0, Vector3(0, 0, PI / 2)), Color("6e4b2e"))
			for x in [-0.68, 0.68]:
				Formes._prim(st, Formes._cyl(0.115, 0.115, 0.02, 9), _t(x, 0.72, 0, Vector3(0, 0, PI / 2)), Color("d2b27c"))
			Formes._prim(st, Formes._boite(Vector3(0.6, 0.02, 0.4)), _t(-0.1, 0.01, 0.05), Color("d8bd86"))
		"scie":
			Formes._prim(st, Formes._boite(Vector3(0.035, 0.13, 0.05)), _t(0, 0, 0.02), bois)
			Formes._prim(st, Formes._boite(Vector3(0.008, 0.11, 0.62)), _t(0, -0.02, 0.34), fer)
			for k in 9:
				Formes._prim(st, Formes._boite(Vector3(0.008, 0.03, 0.03)), _t(0, -0.085, 0.08 + k * 0.065, Vector3(PI / 4, 0, 0)), fer)
		"etabli_planche":
			for x in [-0.28, 0.28]:
				for z in [-0.4, 0.4]:
					Formes._prim(st, Formes._boite(Vector3(0.09, 0.7, 0.09)), _t(x, 0.35, z), fonce)
			Formes._prim(st, Formes._boite(Vector3(0.75, 0.07, 1.05)), _t(0, 0.73, 0), bois)
			Formes._prim(st, Formes._boite(Vector3(0.24, 0.04, 1.2)), _t(0, 0.785, 0.02), Color("d8b984"))
			for k in 6:
				Formes._prim(st, Formes._boite(Vector3(0.05, 0.03, 0.05)), _t(-0.3 + 0.11 * k, 0.78, -0.35 + 0.13 * k), Color("e4cb9a"))
		"rabot":
			Formes._prim(st, Formes._boite(Vector3(0.08, 0.07, 0.26)), _t(0, 0.02, 0), Color("7a5636"))
			Formes._prim(st, Formes._boite(Vector3(0.05, 0.1, 0.015)), _t(0, 0.09, 0.02, Vector3(-0.6, 0, 0)), fer)
			Formes._prim(st, Formes._boite(Vector3(0.03, 0.09, 0.04)), _t(0, 0.09, -0.09), fonce)
		"marteau":
			Formes._prim(st, Formes._cyl(0.017, 0.017, 0.32, 6), _t(0, 0, 0.12, Vector3(PI / 2, 0, 0)), bois)
			Formes._prim(st, Formes._boite(Vector3(0.05, 0.16, 0.055)), _t(0, 0, 0.27), fer)
		"arrosoir":
			Formes._prim(st, Formes._cyl(0.13, 0.1, 0.24, 9), _t(0, -0.16, 0.05, Vector3(1.05, 0, 0)), Color("7a5636"))
			Formes._prim(st, Formes._cyl(0.135, 0.135, 0.03, 9), _t(0, -0.13, 0.1, Vector3(1.05, 0, 0)), fer)
			Formes._prim(st, Formes._cyl(0.11, 0.11, 0.02, 9), _t(0, -0.105, 0.15, Vector3(1.05, 0, 0)), Color("5f9fc8"))
		"faucille":
			Formes._prim(st, Formes._cyl(0.018, 0.018, 0.16, 6), _t(0, 0, 0.04, Vector3(PI / 2, 0, 0)), bois)
			for k in 7:
				var a := -0.4 + k * 0.42
				Formes._prim(st, Formes._boite(Vector3(0.085, 0.012, 0.03)), _t(0.16 - cos(a) * 0.16, 0, 0.14 + sin(a) * 0.17 + 0.06, Vector3(0, a + PI / 2, 0)), fer)
		"gerbe":
			for k in 7:
				Formes._prim(st, Formes._boite(Vector3(0.014, 0.42, 0.014)), _t(-0.04 + 0.014 * k, -0.05, 0.03 * (k % 3), Vector3(0.08 * (k % 3), 0, 0.12 * (k - 3))), Color("d3b257"))
				Formes._prim(st, Formes._boite(Vector3(0.03, 0.09, 0.03)), _t(-0.04 + 0.014 * k - 0.026 * (k - 3), 0.19, 0.03 * (k % 3), Vector3(0.08 * (k % 3), 0, 0.12 * (k - 3))), Color("e2c56a"))
		"sac_semence":
			Formes._prim(st, Formes._boule(0.14, 8, 5), _t(0, -0.1, 0.04), Color("b59a6a"))
			Formes._prim(st, Formes._cyl(0.09, 0.11, 0.06, 8), _t(0, 0.0, 0.04), Color("a38859"))
		"navette":
			Formes._prim(st, Formes._boite(Vector3(0.05, 0.03, 0.2)), _t(0, -0.02, 0.08), Color("b98d5a"))
			Formes._prim(st, Formes._boite(Vector3(0.03, 0.035, 0.1)), _t(0, -0.015, 0.08), Color("e6dcc2"))
		"louche":
			Formes._prim(st, Formes._cyl(0.012, 0.012, 0.42, 6), _t(0, -0.05, 0.18, Vector3(1.9, 0, 0)), bois)
			Formes._prim(st, Formes._boule(0.05, 7, 4), _t(0, -0.13, 0.38), fonce)
		"pelle":
			# bras tendu, « devant » est -Y dans la main : le manche part vers l'avant et le bas
			Formes._prim(st, Formes._cyl(0.02, 0.02, 1.15, 6), _t(0, -0.3, 0.0, Vector3(0.12, 0, 0)), bois)
			Formes._prim(st, Formes._boite(Vector3(0.2, 0.28, 0.03)), _t(0, -0.98, -0.08, Vector3(0.12, 0, 0)), fer)
		"arc":
			# le bras est tendu sur le côté : l'arc est en travers de la main (axe X), la corde côté corps (+Y)
			for k in 9:
				var b := -1.0 + k * 0.25
				Formes._prim(st, Formes._boite(Vector3(0.17, 0.028, 0.03)), _t(sin(b) * 0.66, (1.0 - cos(b)) * 0.55, 0.0, Vector3(0, 0, b)), Color("7a5232"))
			var corde := (1.0 - cos(1.0)) * 0.55
			for sg in [-1.0, 1.0]:
				Formes._prim(st, Formes._boite(Vector3(0.62, 0.006, 0.006)), _t(sg * 0.28, corde + 0.12, 0, Vector3(0, 0, -sg * 0.42)), Color("e8e0cc"))
			Formes._prim(st, Formes._boite(Vector3(0.012, 0.72, 0.012)), _t(0, 0.16, 0), Color("c9a66b"))
		"seau_lait":
			Formes._prim(st, Formes._cyl(0.15, 0.12, 0.26, 9), _t(0, 0.13, 0), Color("8a6440"))
			Formes._prim(st, Formes._cyl(0.135, 0.135, 0.02, 9), _t(0, 0.24, 0), Color("f3eee0"))
		# sacs portés sur le dos (repère du buste, collés au dos : -Z est derrière)
		"Item_Out_Besace":
			Formes._prim(st, Formes._boite(Vector3(0.34, 0.26, 0.11)), _t(0.05, 0.2, -0.07), Color("a58a5c"), 0.03)
			Formes._prim(st, Formes._boite(Vector3(0.35, 0.12, 0.125)), _t(0.05, 0.29, -0.07), Color("8f7449"))
			Formes._prim(st, Formes._boite(Vector3(0.045, 0.72, 0.02)), _t(-0.02, 0.38, -0.012, Vector3(0, 0, -0.62)), Color("7a5a38"))
		"Item_Out_SacCuir":
			Formes._prim(st, Formes._boite(Vector3(0.4, 0.46, 0.2)), _t(0, 0.34, -0.115), Color("7c5030"), 0.04)
			Formes._prim(st, Formes._boite(Vector3(0.42, 0.14, 0.22)), _t(0, 0.55, -0.115), Color("65401f"))
			Formes._prim(st, Formes._cyl(0.07, 0.07, 0.44, 8), _t(0, 0.67, -0.11, Vector3(0, 0, PI / 2)), Color("9a8a6a"))
			for x in [-0.1, 0.1]:
				Formes._prim(st, Formes._boite(Vector3(0.03, 0.16, 0.01)), _t(x, 0.47, -0.228), Color("c9a86a"))
		"Item_Out_SacToile":
			Formes._prim(st, Formes._boule(0.21, 9, 6), _t(0, 0.3, -0.17), Color("b7a279"), 0.06)
			Formes._prim(st, Formes._cyl(0.06, 0.13, 0.14, 8), _t(0, 0.53, -0.14), Color("a08a60"))
			Formes._prim(st, Formes._cyl(0.075, 0.075, 0.03, 8), _t(0, 0.56, -0.14), Color("6f5636"))
		"Item_Out_Hotte":
			Formes._prim(st, Formes._cyl(0.27, 0.17, 0.66, 9), _t(0, 0.42, -0.24), Color("a98748"), 0.02)
			for y in [0.16, 0.32, 0.48, 0.64]:
				Formes._prim(st, Formes._cyl(0.18 + 0.15 * y, 0.17 + 0.15 * y, 0.035, 9), _t(0, y + 0.02, -0.24), Color("86683a"))
			Formes._prim(st, Formes._cyl(0.25, 0.25, 0.02, 9), _t(0, 0.745, -0.24), Color("4f3d22"))
		"bouchee":
			Formes._prim(st, Formes._boite(Vector3(0.09, 0.06, 0.08)), _t(0, -0.03, 0.03), Color("c99a5a"))
	st.generate_normals()
	return st.commit()


static func _particules(nom: String) -> Node3D:
	var f := CPUParticles3D.new()
	f.name = nom
	var eau := nom == "gouttes"
	f.amount = 26 if eau else 14
	f.lifetime = 0.55
	f.position = Vector3(-0.2, 0.75, 0.75) if eau else Vector3(-0.25, 0.95, 0.5)
	f.direction = Vector3(0, -0.2, 1)
	f.spread = 22.0 if eau else 38.0
	f.initial_velocity_min = 0.7
	f.initial_velocity_max = 1.5
	f.gravity = Vector3(0, -7.0, 0)
	var bm := BoxMesh.new()
	bm.size = Vector3(0.025, 0.05, 0.025) if eau else Vector3(0.022, 0.022, 0.022)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("7fb8dc") if eau else Color("d9bf72")
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.material = m
	f.mesh = bm
	return f
