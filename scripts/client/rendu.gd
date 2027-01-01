class_name Rendu
extends RefCounted
## Les graphismes : ce que le jeu demande au moteur selon le niveau choisi (menu Échap, ou l'accueil).
##
## Deux moteurs de rendu. Sur PC, le rendu avancé de Godot (Forward+) : occlusion ambiante, ombres douces, lumière volumétrique,
## reflets. Dans un navigateur, sur un téléphone ou une vieille carte, le rendu compatible : tout ce qui n'y existe pas est
## simplement sauté, et le niveau reste à « Léger ».

const REGLAGES := "user://reglages.cfg"
const LEGER := 0
const BEAU := 1
const TRES_BEAU := 2
const NOMS := ["Léger", "Beau", "Très beau"]
const DIT := ["Ombres simples, pas de brume lumineuse ni de reflets, peu d'herbe.", "Ombres douces, ombre dans les creux, brume lumineuse, reflets dans l'eau, herbe.",
	"Comme « Beau », plus fin et plus loin, avec les reflets sur le sol mouillé. Pour une carte puissante."]

static var niveau := -1                # -1 : pas encore lu
static var herbe := true
static var _suivent: Array[Callable] = []


static func avance() -> bool:
	return RenderingServer.get_current_rendering_method() == "forward_plus"


static func lire() -> void:
	if niveau >= 0:
		return
	var c := ConfigFile.new()
	c.load(REGLAGES)
	niveau = clampi(int(c.get_value("affichage", "graphismes", BEAU)), LEGER, TRES_BEAU) if avance() else LEGER
	herbe = bool(c.get_value("affichage", "herbe", true))
	for a in OS.get_cmdline_user_args():           # essais : --graphismes=0
		if a.begins_with("--graphismes="):
			niveau = clampi(int(a.get_slice("=", 1)), LEGER, TRES_BEAU)


static func choisir(n: int, avec_herbe := herbe) -> void:
	niveau = clampi(n, LEGER, TRES_BEAU)
	herbe = avec_herbe
	var c := ConfigFile.new()
	c.load(REGLAGES)
	c.set_value("affichage", "graphismes", niveau)
	c.set_value("affichage", "herbe", herbe)
	c.save(REGLAGES)
	_suivent = _suivent.filter(func(f): return f.is_valid())
	for f in _suivent:
		f.call()


## f sera rappelée chaque fois que le niveau change.
static func suivre(f: Callable) -> void:
	_suivent.append(f)


## La qualité des ombres et des effets, pour toute la fenêtre.
static func regler_moteur(vp: Viewport) -> void:
	lire()
	if not avance():
		return
	var n := niveau
	RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 8192][n], true)
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, RenderingServer.SHADOW_QUALITY_SOFT_HIGH][n])
	RenderingServer.positional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM][n])
	RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_MEDIUM if n < 2 else RenderingServer.ENV_SSAO_QUALITY_HIGH, n < 2, 0.5, 2, 50.0, 220.0)
	RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_MEDIUM, true, 0.5, 4, 50.0, 220.0)
	RenderingServer.environment_set_volumetric_fog_volume_size(48 if n < 2 else 80, 48 if n < 2 else 64)
	RenderingServer.environment_set_volumetric_fog_filter_active(true)
	vp.positional_shadow_atlas_size = [0, 2048, 4096][n]
	vp.positional_shadow_atlas_16_bits = true
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][n]
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if n == 0 else Viewport.SCREEN_SPACE_AA_DISABLED
	vp.use_debanding = true


static func regler_air(e: Environment, soleil: DirectionalLight3D) -> void:
	lire()
	var beau := avance() and niveau >= BEAU
	e.tonemap_mode = Environment.TONE_MAPPER_AGX if beau else Environment.TONE_MAPPER_FILMIC
	e.tonemap_white = 6.0
	e.tonemap_exposure = 1.25 if beau else 1.0
	e.adjustment_enabled = beau
	e.adjustment_saturation = 1.18
	e.adjustment_contrast = 1.04
	e.ssao_enabled = beau
	e.ssao_radius = 1.1
	e.ssao_intensity = 2.4
	e.ssao_power = 1.4
	e.ssao_light_affect = 0.12
	e.ssil_enabled = beau and niveau == TRES_BEAU
	e.ssil_radius = 4.0
	e.ssil_intensity = 0.8
	e.glow_enabled = beau
	e.glow_intensity = 0.55
	e.glow_strength = 1.0
	e.glow_bloom = 0.0
	e.glow_hdr_threshold = 1.15
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	e.volumetric_fog_enabled = beau
	e.volumetric_fog_length = 90.0 if niveau == TRES_BEAU else 64.0
	e.volumetric_fog_detail_spread = 1.6
	e.volumetric_fog_anisotropy = 0.45
	e.volumetric_fog_ambient_inject = 0.05
	e.volumetric_fog_sky_affect = 0.0
	if beau:
		soleil.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		soleil.directional_shadow_max_distance = 110.0 if niveau == BEAU else 190.0
		soleil.directional_shadow_split_1 = 0.07
		soleil.directional_shadow_split_2 = 0.2
		soleil.directional_shadow_split_3 = 0.48
		soleil.directional_shadow_blend_splits = niveau == TRES_BEAU
		soleil.light_angular_distance = 0.55          # le soleil a une largeur : nette au pied du mur, l'ombre se fond en s'éloignant
		soleil.shadow_blur = 1.0
		soleil.shadow_bias = 0.05
		soleil.shadow_normal_bias = 2.0
	else:
		soleil.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		soleil.directional_shadow_max_distance = 70.0
		soleil.light_angular_distance = 0.0
		soleil.shadow_blur = 1.5
		soleil.shadow_bias = 0.06
		soleil.shadow_normal_bias = 5.0        # sans cela, les murs éclairés de biais se couvrent de hachures (ombres d'eux-mêmes)
