## Меши-заглушки в палитре базы (PROJECT_FACTS §3): куб и квад одним ArrayMesh, вся поверхность — одна
## ячейка палитры 8×8 (столбец слева, ряд снизу).
class_name PaletteMesh
extends RefCounted

const PALETTE := preload("res://assets/materials/M_Palette.tres")

static var cube: Array = BoxMesh.new().get_mesh_arrays()
static var quad: Array = QuadMesh.new().get_mesh_arrays() # лицом к +z — к камере 2D


## Часть меша: массивы куба или квада и его место.
static func part(arrays: Array, at := Transform3D.IDENTITY) -> Array:
	return [arrays, at]


static func build(parts: Array, column: int, row: int) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for p in parts:
		var at: Transform3D = p[1]
		var turn := at.basis.inverse().transposed() # нормали при неравном масштабе
		var first := vertices.size()
		for v in p[0][Mesh.ARRAY_VERTEX]:
			vertices.append(at * v)
		for n in p[0][Mesh.ARRAY_NORMAL]:
			normals.append((turn * n).normalized())
		for i in p[0][Mesh.ARRAY_INDEX]:
			indices.append(first + i)
	var mesh := ArrayMesh.new()
	if vertices.is_empty():
		return mesh # опустевшая ячейка — пустой меш
	var uv := PackedVector2Array()
	uv.resize(vertices.size())
	uv.fill(Vector2((column + 0.5) / 8, 1 - (row + 0.5) / 8)) # v в Godot — сверху
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Дочерний узел вида с мешем в материале палитры.
static func spawn(parent: Node3D, mesh: Mesh, name: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = name
	node.mesh = mesh
	node.material_override = PALETTE
	parent.add_child(node)
	return node
