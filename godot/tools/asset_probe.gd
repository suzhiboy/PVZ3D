extends SceneTree

## Offline asset probe. Prints per-model mesh / triangle / material / texture
## counts so the asset inventory can be regenerated from a single command:
##     godot --headless --path . --script res://tools/asset_probe.gd

func _collect(n: Node) -> Array:
	var out: Array = []
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		out.append_array(_collect(c))
	return out

func _mesh_tris(m: Mesh) -> int:
	if m == null:
		return 0
	var t := 0
	for s in range(m.get_surface_count()):
		var a := m.surface_get_arrays(s)
		if a.is_empty():
			continue
		var idx = a[Mesh.ARRAY_INDEX]
		if idx == null:
			var v = a[Mesh.ARRAY_VERTEX]
			if v != null:
				t += v.size() / 3
		else:
			t += idx.size() / 3
	return t

func _tex_of(mat: Material) -> Array:
	var out: Array = []
	if mat == null:
		return out
	for p in mat.get_property_list():
		if p.type == TYPE_OBJECT and str(p.hint_string).contains("Texture"):
			var v = mat.get(p.name)
			if v != null and v is Texture:
				out.append(v)
	return out

func _stats(root: Node) -> Dictionary:
	var mis := _collect(root)
	var tris := 0
	var mat_ids := {}
	var tex_ids := {}
	var mesh_ids := {}
	for mi in mis:
		var m: Mesh = (mi as MeshInstance3D).mesh
		if m == null:
			continue
		mesh_ids[m.get_instance_id()] = true
		tris += _mesh_tris(m)
		var inst := mi as MeshInstance3D
		var cand: Array = []
		if inst.has_method("get_surface_override_material"):
			for s in range(m.get_surface_count()):
				var so := inst.get_surface_override_material(s)
				if so != null:
					cand.append(so)
		for s in range(m.get_surface_count()):
			var sm := m.surface_get_material(s)
			if sm != null:
				cand.append(sm)
		if inst.material_override != null:
			cand.append(inst.material_override)
		if inst.material_overlay != null:
			cand.append(inst.material_overlay)
		for mat in cand:
			mat_ids[mat.get_instance_id()] = true
			for t in _tex_of(mat):
				tex_ids[t.get_instance_id()] = true
	return {
		"nodes": mis.size(),
		"meshes": mesh_ids.size(),
		"tris": tris,
		"mats": mat_ids.size(),
		"texs": tex_ids.size(),
	}

func _emit(tag: String, kind: String, st: Dictionary) -> void:
	print("%s|%s|%d|%d|%d|%d|%d" % [
		tag, kind, st.nodes, st.meshes, st.tris, st.mats, st.texs,
	])

func _initialize() -> void:
	print("# tag|kind|mesh_nodes|unique_meshes|triangles|materials|textures")
	for kind in Data.PLANTS.keys():
		var rig := Art.plant_model(kind)
		if rig == null or rig.root == null:
			print("PLANT|%s|ERR" % kind)
			continue
		_emit("PLANT", kind, _stats(rig.root))
		rig.root.free()
	for kind in Data.ZOMBIES.keys():
		var rig := Art.zombie_model(kind)
		if rig == null or rig.root == null:
			print("ZOMBIE|%s|ERR" % kind)
			continue
		_emit("ZOMBIE", kind, _stats(rig.root))
		rig.root.free()
	var extra := {
		"mower": Art.mower_model(),
		"sun": Art.sun_model(),
		"pea": Art.pea_model(false),
		"pea_frozen": Art.pea_model(true),
		"coin": Art.coin_model(),
	}
	for k in extra.keys():
		var n: Node = extra[k] as Node
		if n == null:
			print("PROP|%s|ERR" % k)
			continue
		_emit("PROP", k, _stats(n))
		n.free()
	for k in ["melon", "kernel"]:
		var n := Art.lob_model(k, false)
		if n == null:
			print("PROP|lob_%s|ERR" % k)
			continue
		_emit("PROP", "lob_" + k, _stats(n))
		n.free()
	for sky in ["dawn", "noon", "night", "pool"]:
		var w := WorldBuilder.new()
		get_root().add_child(w)
		w.build(sky)
		_emit("WORLD", sky, _stats(w))
		w.free()
	quit(0)
