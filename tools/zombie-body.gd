extends SceneTree

## Offline build, after Godot 4.7 has imported the original Florenkin rig.
## godot --headless --path godot -s <absolute-path>/tools/zombie-body.gd -- --test=bake
## See godot/assets/zombies/normal_zombie_CREDITS.md for attribution.
const SOURCE := "res://assets/zombies/normal_zombie_animated.glb"
const OUTPUT := "res://assets/zombies/field_body.res"
# Minimum LOD per material, in source order. Preserve the small face details.
const LEVELS := [3, 0, 1, 1, 1, 0, 0, 2, 2, 3, 2, 2, 1, 1, 3, 2, 1, 2, 3, 1, 1, 2, 4]
const HEAD := 5
const JAW := 6
const NECK := 4
var portrait: Script


func _initialize() -> void:
	portrait = load(get_script().resource_path.get_base_dir().path_join("bake_portrait.gd"))
	var actor := (load(SOURCE) as PackedScene).instantiate()
	var instance := actor.find_child("Zombie_SkinnedBody", true, false) as MeshInstance3D
	var source := instance.mesh as ArrayMesh
	var mesh := ArrayMesh.new()
	mesh.resource_name = "FieldBody"
	assert(instance.skin.get_bind_name(HEAD) == "Head" and instance.skin.get_bind_name(JAW) == "Jaw")
	assert(instance.skin.get_bind_name(NECK) == "Neck" and source.get_surface_count() == LEVELS.size())
	var surfaces: Array = source.get("_surfaces")
	var vertices := 0
	var triangles := 0
	for i in surfaces.size():
		var s: Dictionary = surfaces[i]
		assert(s.name == source.surface_get_material(i).resource_name)
		_compact(s, i)
		vertices += s.vertex_count
		triangles += int(s.index_count / 3)
	mesh.set("_surfaces", surfaces)
	assert(mesh.get_surface_count() == source.get_surface_count())
	for i in mesh.get_surface_count():
		assert(mesh.surface_get_name(i) == source.surface_get_name(i))
		assert(mesh.surface_get_material(i) == null)
		assert(mesh.surface_get_array_len(i) == surfaces[i].vertex_count)
		assert(mesh.surface_get_array_index_len(i) == surfaces[i].index_count)
		var weights: PackedFloat32Array = mesh.surface_get_arrays(i)[Mesh.ARRAY_WEIGHTS]
		for k in range(0, weights.size(), 4):
			var total := weights[k] + weights[k + 1] + weights[k + 2] + weights[k + 3]
			assert(absf(total - 1.0) < 0.0001, "Invalid skin weight in surface %d" % i)
	var err := ResourceSaver.save(mesh, OUTPUT, ResourceSaver.FLAG_COMPRESS)
	print("[field_body] vertices=", vertices, " triangles=", triangles, " surfaces=", surfaces.size(), " save=", error_string(err))
	actor.free()
	quit(err)


## Keep the imported LOD thresholds and reuse the union of their vertices.
## Work on the Godot 4.7 packed format to preserve original UVs, skin weights
## and octahedrally encoded normals/tangents without unpacking and requantizing.
func _compact(s: Dictionary, surface: int) -> void:
	var count: int = s.vertex_count
	assert(s.vertex_data.size() == 20 * count and s.attribute_data.size() == 8 * count)
	assert(s.skin_data.size() == 16 * count)
	var indices: PackedByteArray = s.index_data
	var lods: Array = s.lods
	var first: int = LEVELS[surface] * 2
	if first > 0:
		indices = lods[first - 1]
	lods = lods.slice(first)
	var remap := PackedInt32Array()
	remap.resize(count)
	remap.fill(-1)
	var used := PackedInt32Array()
	s.index_data = _indices(indices, remap, used)
	s.index_count = int(s.index_data.size() / 2)
	for i in range(1, lods.size(), 2):
		lods[i] = _indices(lods[i], remap, used)
	s.lods = lods
	var vertex: PackedByteArray = s.vertex_data
	var xyz := PackedByteArray()
	var normal_tangent := PackedByteArray()
	var uv := PackedByteArray()
	var skin := PackedByteArray()
	var attributes: PackedByteArray = s.attribute_data
	var bones: PackedByteArray = s.skin_data
	for old in used:
		xyz.append_array(vertex.slice(old * 12, old * 12 + 12))
		var offset := count * 12 + old * 8
		normal_tangent.append_array(vertex.slice(offset, offset + 8))
		uv.append_array(attributes.slice(old * 8, old * 8 + 8))
		skin.append_array(bones.slice(old * 16, old * 16 + 16))
	if surface <= 6:
		_correct_jaw(surface, xyz, skin)
	xyz.append_array(normal_tangent)
	s.vertex_count = used.size()
	s.vertex_data = xyz
	s.skin_data = skin
	s.attribute_data = uv
	s.erase("material")


func _indices(data: PackedByteArray, remap: PackedInt32Array, used: PackedInt32Array) -> PackedByteArray:
	var stride := 4 if remap.size() >= 65536 else 2
	var result := PackedByteArray()
	result.resize(int(data.size() / stride) * 2)
	var dst := 0
	for offset in range(0, data.size(), stride):
		var old := data.decode_u16(offset) if stride == 2 else data.decode_u32(offset)
		if remap[old] == -1:
			remap[old] = used.size()
			used.append(old)
		assert(remap[old] < 65535)
		result.encode_u16(dst, remap[old])
		dst += 2
	return result


func _correct_jaw(surface: int, xyz: PackedByteArray, skin: PackedByteArray) -> void:
	var basis := Basis(Vector3.UP, PI * 0.5) * 0.69
	var positions := xyz.to_float32_array()
	for i in range(int(positions.size() / 3)):
		var off := i * 16
		# Surface 0 also contains hands, knee patches and the neck connector.
		# Only the skull component was originally blended to Neck.
		if surface == 0 and skin.decode_u16(off) != NECK and skin.decode_u16(off + 2) != NECK:
			continue
		var p := basis * Vector3(positions[i * 3], positions[i * 3 + 1], positions[i * 3 + 2])
		var amount := roundi(portrait.jaw_weight(surface, p) * 65535.0)
		skin.encode_u16(off, HEAD)
		skin.encode_u16(off + 2, JAW)
		skin.encode_u32(off + 4, 0)
		skin.encode_u16(off + 8, 65535 - amount)
		skin.encode_u16(off + 10, amount)
		skin.encode_u32(off + 12, 0)
