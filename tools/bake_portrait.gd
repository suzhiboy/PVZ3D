extends SceneTree

## Authoring only. Run after importing normal_zombie_animated.glb in Godot.
## godot --headless --path godot -s <absolute-path>/tools/bake_portrait.gd -- --test=bake
## Model by Florenkin / PVZ_3d. See assets/zombies/normal_zombie_CREDITS.md.
const SOURCE := "res://assets/zombies/normal_zombie_animated.glb"
const OUTPUT := "res://assets/zombies/portrait_%s.res"
const HEAD_OFFSET := Vector3(0.021, -1.167, -0.003)
const HEAD_SCALE := 0.86
const LOD := [2, 1, 1, 2, 2, 1, 1, 2]


## The source skull is a continuous shell. Feather the chin into the cheeks,
## keep each tooth rigid and deform the back of the mouth with the lower lip.
## p is measured in the game's actor space, facing +X, prior to costume fit.
static func jaw_weight(surface: int, p: Vector3) -> float:
	match surface:
		0:
			return smoothstep(0.0, 0.16, p.x) * (1.0 - smoothstep(1.155, 1.215, p.y)) \
				* (1.0 - smoothstep(0.13, 0.238, absf(p.z)))
		4: return 1.0 - smoothstep(1.165, 1.235, p.y)
		5: return 1.0
		6: return 1.0 if p.y < 1.20 else 0.0
	return 0.0


func _initialize() -> void:
	var actor := (load(SOURCE) as PackedScene).instantiate()
	var model := actor.find_children("*", "MeshInstance3D", true, false).front() as MeshInstance3D
	var face := ArrayMesh.new()
	var hair := ArrayMesh.new()
	for surface in LOD.size():
		_copy_surface(model, surface, hair if surface == 7 else face)
	actor.free()
	var result := OK
	var pieces := {"head": face, "hair": hair}
	for part in pieces:
		var mesh: ArrayMesh = pieces[part]
		var path := OUTPUT % part
		if ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS) != OK:
			push_error("Could not save " + path)
			result = FAILED
		print(path, " ", mesh.get_aabb())
	quit(result)


## These are the importer's existing decimated triangles. Vertices retain the
## source UVs, normals and tangent handedness, without re-encoding any texture.
func _copy_surface(model: MeshInstance3D, surface: int, out: ArrayMesh) -> void:
	var mesh := model.mesh
	var a := mesh.surface_get_arrays(surface)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var t: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]
	var source_bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var levels: Array = RenderingServer.mesh_get_surface(mesh.get_rid(), surface).lods
	var detail: int = LOD[surface]
	var remap: Dictionary[int, int] = {}
	var triangles := PackedInt32Array()
	var coarse := PackedInt32Array()
	var stride := 4 if v.size() >= 65536 else 2
	assert(detail < levels.size(), "Re-import the GLB with LODs enabled")
	for level in [detail, detail + 2]:
		if level >= levels.size():
			continue
		var bytes: PackedByteArray = levels[level].index_data
		var indices := triangles if level == detail else coarse
		for pos in range(0, bytes.size(), 3 * stride):
			if surface == 0:
				# All skull vertices have a Neck influence. Hands, legs and
				# the disconnected neck plug do not. Costumes have a neck.
				var first := bytes.decode_u32(pos) if stride == 4 else bytes.decode_u16(pos)
				if model.skin.get_bind_name(source_bones[4 * first]) != &"Neck" \
						and model.skin.get_bind_name(source_bones[4 * first + 1]) != &"Neck":
					continue
			for k in range(pos, pos + 3 * stride, stride):
				var idx := bytes.decode_u32(k) if stride == 4 else bytes.decode_u16(k)
				if not remap.has(idx):
					remap[idx] = remap.size()
				indices.append(remap[idx])
	var rotation := Basis(Vector3.UP, PI / 2.0)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var uvs := PackedVector2Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	for i in remap:
		var p := rotation * v[i] * 0.69
		var jaw := jaw_weight(surface, p)
		vertices.append(p * HEAD_SCALE + HEAD_OFFSET)
		normals.append(rotation * n[i])
		uvs.append(uv[i])
		var tangent := rotation * Vector3(t[4 * i], t[4 * i + 1], t[4 * i + 2])
		tangents.append_array(PackedFloat32Array([tangent.x, tangent.y, tangent.z, t[4 * i + 3]]))
		bones.append_array(PackedInt32Array([0, 1, 0, 0]))
		weights.append_array(PackedFloat32Array([1.0 - jaw, jaw, 0.0, 0.0]))
	var dst := []
	dst.resize(Mesh.ARRAY_MAX)
	dst[Mesh.ARRAY_VERTEX] = vertices
	dst[Mesh.ARRAY_NORMAL] = normals
	dst[Mesh.ARRAY_TANGENT] = tangents
	dst[Mesh.ARRAY_TEX_UV] = uvs
	dst[Mesh.ARRAY_BONES] = bones
	dst[Mesh.ARRAY_WEIGHTS] = weights
	dst[Mesh.ARRAY_INDEX] = triangles
	var lods := {}
	if coarse:
		var threshold := float(levels[detail + 2].edge_length) * HEAD_SCALE * 0.69
		lods[threshold] = coarse
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, dst, [], lods)
	out.surface_set_name(out.get_surface_count() - 1, mesh.surface_get_material(surface).resource_name)
	print(surface, " ", vertices.size(), " vertices, ", triangles.size() / 3, " / ", coarse.size() / 3, " triangles")
