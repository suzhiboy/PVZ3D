extends RefCounted

## UndeadSculpt's local pivots remain the animation controls. The rendered body
## uses a single rigid skin, with separate batches for detachable equipment and
## the passenger. Only the skeleton and its pose belong to a particular unit.
class Puppet extends Skeleton3D:
	var controls: Array[Node3D] = []
	var equipment: MeshInstance3D
	var passenger: MeshInstance3D

	func add_joints(node: Node3D, parent_bone := -1) -> void:
		for child in node.get_children():
			if not child is Node3D or child is MeshInstance3D:
				continue
			var label := String(child.name)
			if label in ["Elbow", "Knee"]:
				label = ("Left" if String(node.name).begins_with("Left") else "Right") + label
			var bone := add_bone(label)
			controls.append(child)
			set_bone_parent(bone, parent_bone)
			set_bone_rest(bone, child.transform)
			add_joints(child, bone)


class Costume:
	var skin: Skin
	var body: ArrayMesh
	var equipment: ArrayMesh
	var passenger: ArrayMesh


static var _costumes: Dictionary[String, Costume] = {}


static func bind(rig: Art.ZombieRig, kind: String) -> Skeleton3D:
	var puppet := Puppet.new()
	puppet.name = "Skeleton3D"
	puppet.add_joints(rig.root)
	if not _costumes.has(kind):
		_costumes[kind] = _bake(rig, puppet)
	var costume := _costumes[kind]
	var paint := rig.parts[0].material_override
	for part in rig.parts:
		part.free()
	rig.parts.clear()
	for mesh in [costume.body, costume.equipment, costume.passenger]:
		if mesh == null:
			continue
		var part := MeshInstance3D.new()
		part.name = mesh.resource_name
		part.mesh = mesh
		part.skin = costume.skin
		part.skeleton = ^".."
		part.material_override = paint
		puppet.add_child(part)
		rig.parts.append(part)
		if mesh == costume.equipment:
			puppet.equipment = part
		elif mesh == costume.passenger:
			puppet.passenger = part
	sync(rig, puppet)
	rig.root.add_child(puppet)
	return puppet


static func sync(rig: Art.ZombieRig, skeleton: Skeleton3D) -> void:
	var puppet := skeleton as Puppet
	if puppet == null:
		return
	for i in puppet.controls.size():
		puppet.set_bone_pose(i, puppet.controls[i].transform)
	if puppet.equipment:
		puppet.equipment.visible = rig.gear.visible
	if puppet.passenger:
		puppet.passenger.visible = rig.passenger.visible


static func _bake(rig: Art.ZombieRig, puppet: Puppet) -> Costume:
	var body: Array[MeshInstance3D] = []
	var equipment: Array[MeshInstance3D] = []
	var passenger: Array[MeshInstance3D] = []
	for part in rig.parts:
		if rig.gear.is_ancestor_of(part):
			equipment.append(part)
		elif rig.passenger and rig.passenger.is_ancestor_of(part):
			passenger.append(part)
		else:
			# The sled and the mech deliberately omit some of the driver's limbs.
			var node := part.get_parent() as Node3D
			while node != rig.root and node.visible:
				node = node.get_parent() as Node3D
			if node == rig.root:
				body.append(part)
	var costume := Costume.new()
	costume.skin = puppet.create_skin_from_rest_transforms()
	costume.body = _merge(puppet, body, "BodySkin")
	costume.equipment = _merge(puppet, equipment, "EquipmentSkin")
	costume.passenger = _merge(puppet, passenger, "PassengerSkin")
	return costume


## Each sculpted piece is local to its joint. Bake vertices into the common
## rest space once, then let the inverse bind matrices undo that transform.
static func _merge(puppet: Puppet, parts: Array[MeshInstance3D], label: String) -> ArrayMesh:
	if parts.is_empty():
		return null
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	for part in parts:
		var joint := puppet.controls.find(part.get_parent())
		var rest := puppet.get_bone_global_rest(joint) * part.transform
		var src := part.mesh.surface_get_arrays(0)
		var offset := vertices.size()
		vertices.append_array(rest * (src[Mesh.ARRAY_VERTEX] as PackedVector3Array))
		colors.append_array(src[Mesh.ARRAY_COLOR])
		var normal_basis := rest.basis.inverse().transposed()
		var n: PackedVector3Array = src[Mesh.ARRAY_NORMAL]
		bones.resize(vertices.size() * 4)
		weights.resize(vertices.size() * 4)
		for i in n.size():
			normals.append((normal_basis * n[i]).normalized())
			bones[(offset + i) * 4] = joint
			weights[(offset + i) * 4] = 1.0
		var triangles: PackedInt32Array = src[Mesh.ARRAY_INDEX]
		for index in triangles:
			indices.append(offset + index)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	var mesh := ArrayMesh.new()
	mesh.resource_name = label
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
