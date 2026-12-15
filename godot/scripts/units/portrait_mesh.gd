extends RefCounted

## Geometry only. The textures and materials remain shared with the original
## normal zombie by Florenkin / PVZ_3d. Regenerate with tools/bake_portrait.gd.
const FACE: ArrayMesh = preload("res://assets/zombies/portrait_head.res")
const HAIR: ArrayMesh = preload("res://assets/zombies/portrait_hair.res")
const BARE_HEADS := ["imp", "gargantuar", "ladder", "catapult", "snorkel", "bungee"]


static func mount(rig: Art.ZombieRig, source: Mesh, kind := "") -> void:
	var skeleton := rig.root.get_node("Skeleton3D") as Skeleton3D
	var head := skeleton.find_bone("Head")
	var jaw := skeleton.find_bone("Jaw")
	var rest := skeleton.get_bone_global_rest(head)
	# Vertices are already in head space, so only the jaw pivot needs undoing.
	var skin := Skin.new()
	skin.add_bind(head, Transform3D.IDENTITY)
	skin.add_bind(jaw, skeleton.get_bone_rest(jaw).affine_inverse())
	for mesh in [FACE, HAIR]:
		if mesh == HAIR and kind not in BARE_HEADS:
			continue
		var part := MeshInstance3D.new()
		part.name = "Portrait" if mesh == FACE else "Hair"
		part.mesh = mesh
		part.skin = skin
		part.skeleton = ^".."
		var bounds: AABB = rest * mesh.get_aabb()
		part.custom_aabb = bounds.expand(bounds.position - Vector3.UP * 0.045)
		part.extra_cull_margin = 2.0 if kind in ["snorkel", "digger"] else 0.8
		for i in mesh.get_surface_count():
			part.set_surface_override_material(i, source.surface_get_material(i if mesh == FACE else 7))
		skeleton.add_child(part)
		rig.parts.append(part)
