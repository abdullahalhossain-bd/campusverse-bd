class_name WorldMaterialLibrary
extends RefCounted
## Shared StandardMaterial3D pool to minimize material state changes and draw-call overhead
## across Android GL Compatibility devices.

var ground: StandardMaterial3D
var road: StandardMaterial3D
var courtyard: StandardMaterial3D
var grass: StandardMaterial3D
var building: StandardMaterial3D
var wall: StandardMaterial3D
var gate: StandardMaterial3D
var trunk: StandardMaterial3D
var foliage: StandardMaterial3D
var bench: StandardMaterial3D


func _init() -> void:
	ground = _make_mat(Color(0.32, 0.36, 0.30, 1.0), 0.95)
	road = _make_mat(Color(0.24, 0.25, 0.27, 1.0), 0.92)
	courtyard = _make_mat(Color(0.68, 0.64, 0.58, 1.0), 0.88)
	grass = _make_mat(Color(0.24, 0.48, 0.26, 1.0), 0.96)
	building = _make_mat(Color(0.76, 0.75, 0.72, 1.0), 0.85)
	wall = _make_mat(Color(0.62, 0.60, 0.56, 1.0), 0.90)
	gate = _make_mat(Color(0.18, 0.46, 0.36, 1.0), 0.80)
	trunk = _make_mat(Color(0.36, 0.24, 0.14, 1.0), 0.95)
	foliage = _make_mat(Color(0.18, 0.42, 0.22, 1.0), 0.92)
	bench = _make_mat(Color(0.45, 0.30, 0.18, 1.0), 0.86)


static func _make_mat(albedo: Color, roughness: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.roughness = roughness
	return mat
