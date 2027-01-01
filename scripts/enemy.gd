extends CharacterBody3D

signal defeated

enum AttackState { CHASE, WINDUP, RECOVERY }

var max_health := 100.0
var health := 100.0
var move_speed := 4.2
var attack_damage := 9.0
var attack_interval := 0.9
var attack_cooldown := 0.35
var windup_timer := 0.0
var recovery_timer := 0.0
var stagger_timer := 0.0
var attack_state := AttackState.CHASE
var attack_warning := false
var player: CharacterBody3D
var body_collision: CollisionShape3D
var dash_pass_timer: Timer

var core_material: StandardMaterial3D
var core_ring_material: StandardMaterial3D
var health_fill: MeshInstance3D
var health_bar_root: Node3D
var attack_ring: MeshInstance3D
var visual_root: Node3D
var orbit_root: Node3D
var core_ring: MeshInstance3D
var anim_time := 0.0
var health_bar_timer := 0.0
var hit_reaction_timer := 0.0
var visual_base_scale := Vector3.ONE
var is_defeated := false
var variant_id := 0
var type_name := "SENTINEL"
var attack_range := 2.45
var windup_duration := 0.48
var hit_sound_timer := 0.0
var core_normal_emission := Color(1.0, 0.045, 0.008)
var route_target_level := -1
var route_ramp_side := 1.0
var stuck_timer := 0.0
var avoidance_bias := -1.0
var limb_pivots: Array[Node3D] = []
var knee_pivots: Array[Node3D] = []
var limb_phase_offsets: Array[float] = []
var limb_rest_positions: Array[Vector3] = []
var limb_rest_rotations: Array[Vector3] = []
var knee_rest_rotations: Array[Vector3] = []

const FLOOR_SPLIT_Y := 2.7
const RING_CENTER := 22.1
const RING_SIDE_LENGTH := 44.2
const RING_LENGTH := 176.8

func configure_for_wave(wave: int, enemy_variant: int = 0) -> void:
	var pressure := maxi(0, wave - 1)
	variant_id = clampi(enemy_variant, 0, 2)
	match variant_id:
		0:
			type_name = "SENTINEL"
			max_health = 100.0 + float(pressure) * 8.0
			move_speed = minf(4.2 + float(pressure) * 0.13, 5.4)
			attack_damage = minf(9.0 + float(pressure) * 0.8, 14.0)
			attack_interval = maxf(0.58, 0.9 - float(pressure) * 0.025)
			attack_range = 2.45
			windup_duration = 0.48
			core_normal_emission = Color(1.0, 0.045, 0.008)
		1:
			type_name = "SKITTER"
			max_health = 66.0 + float(pressure) * 5.0
			move_speed = minf(6.7 + float(pressure) * 0.12, 8.0)
			attack_damage = minf(7.0 + float(pressure) * 0.55, 11.0)
			attack_interval = maxf(0.48, 0.68 - float(pressure) * 0.018)
			attack_range = 1.8
			windup_duration = 0.31
			core_normal_emission = Color(0.12, 0.85, 0.68)
		2:
			type_name = "BULWARK"
			max_health = 190.0 + float(pressure) * 15.0
			move_speed = minf(2.55 + float(pressure) * 0.07, 3.2)
			attack_damage = minf(18.0 + float(pressure) * 1.0, 24.0)
			attack_interval = maxf(0.9, 1.32 - float(pressure) * 0.025)
			attack_range = 3.0
			windup_duration = 0.78
			core_normal_emission = Color(1.0, 0.42, 0.06)
	health = max_health

func _ready() -> void:
	add_to_group("hostiles")
	body_collision = CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.38 if variant_id != 2 else 0.58
	shape.height = 1.62 if variant_id != 2 else 2.05
	body_collision.shape = shape
	add_child(body_collision)
	_build_body()
	_build_health_bar()
	_build_attack_indicator()
	player = get_tree().current_scene.get_node_or_null("Player") as CharacterBody3D

func begin_dash_pass_through(duration: float = 0.24) -> void:
	if is_defeated or not is_instance_valid(body_collision):
		return
	body_collision.set_deferred("disabled", true)
	if is_instance_valid(dash_pass_timer):
		dash_pass_timer.stop()
		dash_pass_timer.queue_free()
	dash_pass_timer = Timer.new()
	dash_pass_timer.one_shot = true
	dash_pass_timer.wait_time = maxf(duration, 0.06)
	dash_pass_timer.timeout.connect(_end_dash_pass_through)
	add_child(dash_pass_timer)
	dash_pass_timer.start()


func _end_dash_pass_through() -> void:
	if not is_defeated and is_instance_valid(body_collision):
		body_collision.set_deferred("disabled", false)
	if is_instance_valid(dash_pass_timer):
		dash_pass_timer.queue_free()
	dash_pass_timer = null


func _material(color: Color, glow: Color = Color.BLACK) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.68
	if glow != Color.BLACK:
		material.emission_enabled = true
		material.emission = glow
	return material

func _biomass_material(base_color: Color, vein_color: Color, scale: float = 3.2) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/enemy_biomass.gdshader")
	material.set_shader_parameter("base_color", base_color)
	material.set_shader_parameter("vein_color", vein_color)
	material.set_shader_parameter("surface_scale", scale)
	material.set_shader_parameter("metalness", 0.12)
	material.set_shader_parameter("roughness", 0.78)
	return material

func _play_sfx(sound_name: String) -> void:
	var manager := get_tree().current_scene.get_node_or_null("AudioManager")
	if not is_instance_valid(manager):
		return
	if manager.has_method("play_sfx_at"):
		manager.call("play_sfx_at", sound_name, global_position)
	elif manager.has_method("play_sfx"):
		manager.call("play_sfx", sound_name)

func _part(parent: Node3D, mesh: Mesh, pos: Vector3, material: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = pos
	instance.rotation = rot
	instance.material_override = material
	parent.add_child(instance)
	return instance

func _box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh

func _build_body() -> void:
	visual_root = Node3D.new()
	visual_root.position.y = 0.16
	add_child(visual_root)

	var shell_color := Color(0.12, 0.16, 0.17)
	var armor_color := Color(0.29, 0.31, 0.28)
	var vein_color := Color(0.32, 0.12, 0.08)
	if variant_id == 1:
		shell_color = Color(0.07, 0.2, 0.16)
		armor_color = Color(0.18, 0.34, 0.27)
		vein_color = Color(0.05, 0.48, 0.3)
	elif variant_id == 2:
		shell_color = Color(0.23, 0.19, 0.13)
		armor_color = Color(0.42, 0.33, 0.2)
		vein_color = Color(0.7, 0.3, 0.07)
	var shell := _biomass_material(shell_color, vein_color, 3.7)
	var armor := _biomass_material(armor_color, shell_color.darkened(0.25), 5.4)
	var dark := _material(Color(0.035, 0.045, 0.05))
	var cable := _biomass_material(Color(0.2, 0.095, 0.07), vein_color, 7.2)
	core_material = _material(Color(0.85, 0.2, 0.07), core_normal_emission)
	if variant_id == 1:
		core_material.albedo_color = Color(0.15, 0.88, 0.62)
	elif variant_id == 2:
		core_material.albedo_color = Color(1.0, 0.56, 0.12)
	visual_root.scale = Vector3.ONE
	if variant_id == 1:
		visual_root.scale = Vector3(0.82, 1.08, 0.82)
	elif variant_id == 2:
		visual_root.scale = Vector3(1.32, 1.2, 1.32)
	visual_base_scale = visual_root.scale

	var shell_mesh := CylinderMesh.new()
	shell_mesh.top_radius = 0.23
	shell_mesh.bottom_radius = 0.4
	shell_mesh.height = 0.82
	shell_mesh.radial_segments = 6
	_part(visual_root, shell_mesh, Vector3(0, 0.22, 0), shell)

	var lens_socket := _part(visual_root, _box(Vector3(0.34, 0.34, 0.12)), Vector3(0, 0.22, -0.27), dark)
	lens_socket.rotation.z = PI / 4.0
	var lens_mesh := SphereMesh.new()
	lens_mesh.radius = 0.16
	lens_mesh.height = 0.22
	_part(visual_root, lens_mesh, Vector3(0, 0.22, -0.36), core_material)

	core_ring_material = _material(Color(0.08, 0.55, 0.5), Color(0.05, 0.62, 0.56))
	core_ring_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var eye_ring_mesh := TorusMesh.new()
	eye_ring_mesh.inner_radius = 0.18
	eye_ring_mesh.outer_radius = 0.225
	eye_ring_mesh.rings = 20
	eye_ring_mesh.ring_segments = 6
	core_ring = MeshInstance3D.new()
	core_ring.mesh = eye_ring_mesh
	core_ring.position = Vector3(0, 0.22, -0.375)
	core_ring.material_override = core_ring_material
	visual_root.add_child(core_ring)
	var ring_tick_mesh := BoxMesh.new()
	ring_tick_mesh.size = Vector3(0.075, 0.045, 0.045)
	_part(core_ring, ring_tick_mesh, Vector3(0.2, 0, 0), core_ring_material)

	var visor := _box(Vector3(0.34, 0.045, 0.035))
	_part(visual_root, visor, Vector3(0, 0.47, -0.24), armor)

	orbit_root = Node3D.new()
	orbit_root.position = Vector3(0, 0.2, 0)
	visual_root.add_child(orbit_root)

	for i in range(3):
		var angle := TAU * float(i) / 3.0
		var fin_pivot := Node3D.new()
		fin_pivot.rotation.y = angle
		orbit_root.add_child(fin_pivot)
		_part(fin_pivot, _box(Vector3(0.16, 0.68, 0.12)), Vector3(0.47, 0.02, 0), armor, Vector3(0, 0, -0.24))
		_part(fin_pivot, _box(Vector3(0.21, 0.12, 0.16)), Vector3(0.47, -0.3, 0), shell)
		_part(fin_pivot, _box(Vector3(0.045, 0.31, 0.045)), Vector3(0.47, -0.02, -0.075), cable)

	for i in range(3):
		var angle := TAU * float(i) / 3.0
		var tendril := CylinderMesh.new()
		tendril.top_radius = 0.025
		tendril.bottom_radius = 0.075
		tendril.height = 0.58
		tendril.radial_segments = 5
		var point := Vector3(cos(angle) * 0.2, -0.48, sin(angle) * 0.2)
		var strand := _part(visual_root, tendril, point, cable)
		strand.rotation.z = cos(angle) * 0.18
		strand.rotation.x = sin(angle) * 0.18

	_part(visual_root, _box(Vector3(0.07, 0.27, 0.07)), Vector3(0, 0.75, 0), dark)
	var antenna_tip := SphereMesh.new()
	antenna_tip.radius = 0.07
	antenna_tip.height = 0.14
	_part(visual_root, antenna_tip, Vector3(0, 0.91, 0), core_material)
	_part(visual_root, _box(Vector3(0.18, 0.23, 0.16)), Vector3(0, 0.08, 0.32), dark)

	# Rear carapace, side braces and dorsal ridges give the Sentinel a less symmetrical profile.
	var rear_mesh := SphereMesh.new()
	rear_mesh.radius = 0.39
	rear_mesh.height = 0.68
	rear_mesh.radial_segments = 7
	rear_mesh.rings = 5
	var rear_shell := _part(visual_root, rear_mesh, Vector3(0, 0.22, 0.19), shell)
	rear_shell.scale = Vector3(0.95, 1.0, 0.68)
	for side in [-1.0, 1.0]:
		var shoulder := _part(visual_root, _box(Vector3(0.18, 0.42, 0.2)), Vector3(side * 0.39, 0.18, -0.02), armor)
		shoulder.rotation.z = -side * 0.28
		var tendon := CylinderMesh.new()
		tendon.top_radius = 0.025
		tendon.bottom_radius = 0.045
		tendon.height = 0.52
		tendon.radial_segments = 5
		var tendon_part := _part(visual_root, tendon, Vector3(side * 0.31, -0.28, 0.16), cable)
		tendon_part.rotation.z = side * 0.22
		_part(visual_root, _box(Vector3(0.065, 0.11, 0.16)), Vector3(side * 0.31, -0.06, -0.31), dark, Vector3(0, 0, side * 0.3))
	for i in range(4):
		var ridge := _part(visual_root, _box(Vector3(0.22 - float(i) * 0.025, 0.055, 0.12)), Vector3(0, 0.51 - float(i) * 0.13, 0.32), armor)
		ridge.rotation.z = 0.12 if i % 2 == 0 else -0.12
	for i in range(4):
		var angle := TAU * float(i) / 4.0
		var satellite_mesh := SphereMesh.new()
		satellite_mesh.radius = 0.045
		satellite_mesh.height = 0.09
		satellite_mesh.radial_segments = 6
		satellite_mesh.rings = 3
		_part(visual_root, satellite_mesh, Vector3(cos(angle) * 0.29, 0.22 + sin(angle) * 0.2, -0.31), core_ring_material)

	_build_variant_parts(shell, armor, dark, cable)

func _build_variant_parts(shell: Material, armor: Material, dark: Material, cable: Material) -> void:
	limb_pivots.clear()
	knee_pivots.clear()
	limb_phase_offsets.clear()
	limb_rest_positions.clear()
	limb_rest_rotations.clear()
	knee_rest_rotations.clear()

	if variant_id == 1:
		# Skitter: six narrow, two-joint limbs with a quick alternating gait.
		_add_segmented_limbs(6, 0.38, 0.58, 0.36, 0.115, shell, armor, dark, cable)
		for side in [-1.0, 1.0]:
			var crest := _part(visual_root, _box(Vector3(0.07, 0.44, 0.08)), Vector3(side * 0.13, 0.76, -0.06), armor)
			crest.rotation.z = side * -0.42
			_part(visual_root, _box(Vector3(0.10, 0.16, 0.20)), Vector3(side * 0.24, 0.38, 0.20), dark, Vector3(0, 0, side * 0.28))
	elif variant_id == 2:
		# Bulwark: four thick articulated supports beneath the expanded shield chassis.
		_add_segmented_limbs(4, 0.34, 0.47, 0.49, 0.205, shell, armor, dark, cable)
		_part(visual_root, _box(Vector3(0.9, 0.68, 0.18)), Vector3(0, 0.16, -0.43), armor, Vector3(0.08, 0.0, 0.0))
		_part(visual_root, _box(Vector3(0.58, 0.13, 0.12)), Vector3(0, 0.52, -0.48), dark)
		_part(visual_root, _box(Vector3(0.72, 0.09, 0.10)), Vector3(0, -0.23, -0.47), shell)
		for side in [-1.0, 1.0]:
			var shoulder := _part(visual_root, _box(Vector3(0.36, 0.55, 0.36)), Vector3(side * 0.52, 0.28, 0.02), armor)
			shoulder.rotation.z = -side * 0.18
			var horn_mesh := CylinderMesh.new()
			horn_mesh.top_radius = 0.015
			horn_mesh.bottom_radius = 0.13
			horn_mesh.height = 0.58
			horn_mesh.radial_segments = 5
			var horn := _part(visual_root, horn_mesh, Vector3(side * 0.52, 0.62, -0.08), dark)
			horn.rotation.z = -side * 0.72
			_part(visual_root, _box(Vector3(0.18, 0.12, 0.21)), Vector3(side * 0.36, -0.18, -0.38), shell)
	else:
		# Sentinel: four compact, offset limbs expose the central glowing sensor.
		_add_segmented_limbs(4, 0.38, 0.54, 0.31, 0.145, shell, armor, dark, cable)
		for side in [-1.0, 1.0]:
			_part(visual_root, _box(Vector3(0.12, 0.22, 0.28)), Vector3(side * 0.43, -0.02, 0.12), armor, Vector3(0, 0, side * 0.24))
			_part(visual_root, _box(Vector3(0.08, 0.06, 0.21)), Vector3(side * 0.43, -0.14, 0.16), cable)

func _add_segmented_limbs(count: int, upper_length: float, lower_length: float, hip_radius: float, limb_width: float, shell: Material, armor: Material, dark: Material, cable: Material) -> void:
	for i in range(count):
		var angle := TAU * float(i) / float(count) + PI / 4.0
		var radial := Vector3(cos(angle), 0.0, sin(angle))
		var hip := Node3D.new()
		hip.name = "LimbPivot_%02d" % i
		hip.position = Vector3(radial.x * hip_radius, -0.12, radial.z * hip_radius)
		hip.rotation = Vector3(radial.z * 0.18, 0.0, -radial.x * 0.18)
		visual_root.add_child(hip)
		limb_pivots.append(hip)
		limb_rest_positions.append(hip.position)
		limb_rest_rotations.append(hip.rotation)
		limb_phase_offsets.append((PI if i % 2 == 1 else 0.0) + angle * 0.34)

		var upper_mesh := CylinderMesh.new()
		upper_mesh.top_radius = limb_width * 0.30
		upper_mesh.bottom_radius = limb_width * 0.62
		upper_mesh.height = upper_length
		upper_mesh.radial_segments = 6
		_part(hip, upper_mesh, Vector3(0, -upper_length * 0.5, 0), cable)
		_part(hip, _box(Vector3(limb_width * 1.45, upper_length * 0.42, limb_width * 0.72)), Vector3(0, -upper_length * 0.47, -limb_width * 0.13), armor, Vector3(0, 0, radial.x * 0.12))

		var knee := Node3D.new()
		knee.name = "KneePivot_%02d" % i
		knee.position = Vector3(0, -upper_length, 0)
		hip.add_child(knee)
		knee_pivots.append(knee)
		knee_rest_rotations.append(knee.rotation)
		var joint_mesh := SphereMesh.new()
		joint_mesh.radius = limb_width * 0.72
		joint_mesh.height = limb_width * 1.35
		joint_mesh.radial_segments = 6
		joint_mesh.rings = 4
		_part(knee, joint_mesh, Vector3.ZERO, dark)
		_part(knee, _box(Vector3(limb_width * 1.55, limb_width * 0.62, limb_width * 1.15)), Vector3(0, -limb_width * 0.1, -limb_width * 0.16), armor)

		var lower_mesh := CylinderMesh.new()
		lower_mesh.top_radius = limb_width * 0.18
		lower_mesh.bottom_radius = limb_width * 0.43
		lower_mesh.height = lower_length
		lower_mesh.radial_segments = 5
		_part(knee, lower_mesh, Vector3(0, -lower_length * 0.5, 0), shell)
		_part(knee, _box(Vector3(limb_width * 0.9, lower_length * 0.45, limb_width * 0.5)), Vector3(0, -lower_length * 0.48, -limb_width * 0.09), cable)
		_part(knee, _box(Vector3(limb_width * 1.5, limb_width * 0.38, limb_width * 1.9)), Vector3(0, -lower_length, -limb_width * 0.12), armor)
		for toe in [-1.0, 1.0]:
			_part(knee, _box(Vector3(limb_width * 0.38, limb_width * 0.22, limb_width * 0.72)), Vector3(toe * limb_width * 0.42, -lower_length, -limb_width * 0.68), dark, Vector3(0, 0, toe * -0.18))

func _animate_limb_rig(delta: float, movement: float, winding_up: bool) -> void:
	var gait_speed := 10.5 if variant_id == 1 else (3.4 if variant_id == 2 else 6.4)
	var swing_amount := 0.66 if variant_id == 1 else (0.22 if variant_id == 2 else 0.38)
	var lift_amount := 0.13 if variant_id == 1 else (0.045 if variant_id == 2 else 0.075)
	var motion_weight := 0.1 + clampf(movement, 0.0, 1.0) * 0.9
	for i in range(limb_pivots.size()):
		var phase := anim_time * gait_speed + limb_phase_offsets[i]
		var swing := sin(phase)
		var lift := maxf(0.0, cos(phase)) * lift_amount * movement
		var hip := limb_pivots[i]
		var rest_position := limb_rest_positions[i]
		var rest_rotation := limb_rest_rotations[i]
		hip.position = hip.position.lerp(rest_position + Vector3(0, lift, 0), delta * 12.0)
		var fold := 0.16 if winding_up else (0.04 if attack_state == AttackState.RECOVERY else 0.0)
		hip.rotation.x = rest_rotation.x + swing * swing_amount * motion_weight - fold
		hip.rotation.z = rest_rotation.z + cos(phase) * swing_amount * 0.28 * motion_weight
		var knee := knee_pivots[i]
		var knee_rest := knee_rest_rotations[i]
		var knee_bend := maxf(0.0, -swing) * (0.12 + movement * 0.48)
		knee.rotation.x = knee_rest.x + knee_bend + (0.18 if winding_up else 0.0)

func _build_attack_indicator() -> void:
	var warning_material := _material(Color(0.88, 0.19, 0.045, 0.72), Color(0.85, 0.09, 0.015))
	warning_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	warning_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var warning_mesh := TorusMesh.new()
	warning_mesh.inner_radius = 2.92
	warning_mesh.outer_radius = 3.08
	warning_mesh.rings = 28
	warning_mesh.ring_segments = 6
	attack_ring = MeshInstance3D.new()
	attack_ring.name = "AttackWarningRing"
	attack_ring.mesh = warning_mesh
	attack_ring.material_override = warning_material
	attack_ring.position = Vector3(0, -0.76, 0)
	attack_ring.rotation.x = PI / 2.0
	attack_ring.visible = false
	add_child(attack_ring)

func _build_health_bar() -> void:
	health_bar_root = Node3D.new()
	health_bar_root.position = Vector3(0, 1.43, 0)
	health_bar_root.visible = false
	add_child(health_bar_root)

	var background_material := _material(Color(0.02, 0.025, 0.027))
	background_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	background_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED

	var fill_material := _material(Color(0.92, 0.2, 0.08), Color(0.34, 0.025, 0.008))
	fill_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fill_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED

	var background_mesh := QuadMesh.new()
	background_mesh.size = Vector2(0.9, 0.09)
	var background := MeshInstance3D.new()
	background.mesh = background_mesh
	background.material_override = background_material
	health_bar_root.add_child(background)

	var fill_mesh := QuadMesh.new()
	fill_mesh.size = Vector2(0.84, 0.05)
	health_fill = MeshInstance3D.new()
	health_fill.mesh = fill_mesh
	health_fill.material_override = fill_material
	health_fill.position = Vector3(0, 0, 0.008)
	health_bar_root.add_child(health_fill)
	_update_health_bar()

func _update_health_bar() -> void:
	if not is_instance_valid(health_fill):
		return
	var ratio := clampf(health / maxf(max_health, 1.0), 0.0, 1.0)
	health_fill.scale.x = ratio
	health_fill.position.x = -0.42 * (1.0 - ratio)

func _physics_process(delta: float) -> void:
	if is_defeated:
		return
	if not is_instance_valid(player):
		player = get_tree().current_scene.get_node_or_null("Player") as CharacterBody3D
		return

	anim_time += delta
	var movement_intensity := clampf(Vector2(velocity.x, velocity.z).length() / maxf(move_speed, 0.1), 0.0, 1.0)
	var winding_up := attack_state == AttackState.WINDUP
	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	hit_reaction_timer = maxf(0.0, hit_reaction_timer - delta)
	hit_sound_timer = maxf(0.0, hit_sound_timer - delta)
	health_bar_timer = maxf(0.0, health_bar_timer - delta)
	if is_instance_valid(health_bar_root) and health_bar_timer <= 0.0:
		health_bar_root.visible = false

	if is_instance_valid(visual_root):
		var hover := sin(anim_time * (5.0 if winding_up else 2.8)) * (0.035 if winding_up else 0.075)
		var gait_frequency := 10.5 if variant_id == 1 else (3.4 if variant_id == 2 else 6.4)
		var stride_bob := absf(sin(anim_time * gait_frequency)) * 0.035 * movement_intensity
		visual_root.position.y = 0.16 + hover + stride_bob
		var windup_pulse := 0.035 * sin(anim_time * 23.0) if winding_up else 0.0
		var hit_pulse := 0.085 * clampf(hit_reaction_timer / 0.16, 0.0, 1.0)
		visual_root.scale = visual_base_scale * (1.0 + windup_pulse + hit_pulse)
		var attack_lean := -0.12 if winding_up else (0.18 if attack_state == AttackState.RECOVERY and recovery_timer > 0.25 else 0.0)
		visual_root.rotation.x = lerpf(visual_root.rotation.x, attack_lean, delta * 9.0)
		visual_root.rotation.z = lerpf(visual_root.rotation.z, sin(anim_time * 38.0) * 0.045 * clampf(hit_reaction_timer / 0.16, 0.0, 1.0), delta * 13.0)
	if is_instance_valid(core_ring):
		core_ring.rotation.z += delta * (2.4 if attack_state == AttackState.WINDUP else 0.8)
	if is_instance_valid(orbit_root):
		var spin_rate := 3.8 if attack_state == AttackState.WINDUP else 0.82
		orbit_root.rotation.y += delta * spin_rate
	_animate_limb_rig(delta, movement_intensity, winding_up)

	var target: Node3D = player
	var echo := get_tree().get_first_node_in_group("echo_decoy") as Node3D
	if is_instance_valid(echo):
		var echo_distance := global_position.distance_to(echo.global_position)
		var player_distance := global_position.distance_to(player.global_position)
		if echo_distance < 17.0 and echo_distance < player_distance + 6.0:
			target = echo

	var offset := target.global_position - global_position
	var distance := offset.length()
	var navigation_point := _navigation_point(target.global_position)
	var navigation_offset := navigation_point - global_position

	if target.is_in_group("echo_decoy"):
		attack_warning = false
		if distance <= 1.45:
			if not bool(target.get_meta("consumed", false)):
				target.set_meta("consumed", true)
				if is_instance_valid(player) and player.has_method("on_echo_consumed"):
					player.call("on_echo_consumed", target.global_position)
				target.queue_free()
			attack_state = AttackState.RECOVERY
			recovery_timer = 0.32
			velocity.x = 0.0
			velocity.z = 0.0
		else:
			attack_state = AttackState.CHASE
			_chase_target(navigation_offset, delta, target)
	elif stagger_timer > 0.0:
		stagger_timer = maxf(0.0, stagger_timer - delta)
		attack_warning = false
		attack_state = AttackState.RECOVERY
		recovery_timer = 0.0
		velocity.x = move_toward(velocity.x, 0.0, 30.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 30.0 * delta)
	elif attack_state == AttackState.WINDUP:
		attack_warning = true
		windup_timer -= delta
		velocity.x = move_toward(velocity.x, 0.0, 26.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 26.0 * delta)
		if is_instance_valid(core_material):
			var flash := 0.55 + 0.45 * absf(sin(anim_time * 19.0))
			core_material.emission = Color(1.0, 0.48 + 0.42 * flash, 0.025) * (1.1 + flash)
		if windup_timer <= 0.0:
			_perform_attack()
	elif attack_state == AttackState.RECOVERY:
		attack_warning = false
		recovery_timer -= delta
		velocity.x = move_toward(velocity.x, 0.0, 14.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 14.0 * delta)
		if recovery_timer <= 0.0:
			attack_state = AttackState.CHASE
			_set_core_normal()
	elif distance <= attack_range and attack_cooldown <= 0.0 and _has_line_of_sight_to(target):
		attack_state = AttackState.WINDUP
		attack_warning = true
		windup_timer = windup_duration
		attack_cooldown = attack_interval
		_play_sfx("enemy_windup")
	else:
		attack_warning = false
		_chase_target(navigation_offset, delta, target)

	if is_instance_valid(attack_ring):
		attack_ring.visible = attack_warning
		if attack_warning:
			var windup_progress := 1.0 - clampf(windup_timer / maxf(windup_duration, 0.01), 0.0, 1.0)
			var ring_scale := 0.62 + windup_progress * 0.38
			attack_ring.scale = Vector3.ONE * ring_scale

	var chase_position_before_move := global_position
	var commanded_horizontal_speed := Vector2(velocity.x, velocity.z).length()
	velocity.y -= 20.0 * delta
	move_and_slide()
	_update_stuck_recovery(chase_position_before_move, commanded_horizontal_speed, delta)

func _update_stuck_recovery(previous_position: Vector3, commanded_speed: float, delta: float) -> void:
	var moved := Vector2(global_position.x - previous_position.x, global_position.z - previous_position.z).length()
	if attack_state == AttackState.CHASE and commanded_speed > 1.0 and moved < delta * 0.38:
		stuck_timer += delta
	else:
		stuck_timer = maxf(0.0, stuck_timer - delta * 2.0)
	if stuck_timer >= 0.42:
		avoidance_bias *= -1.0
		stuck_timer = 0.0

func _navigation_point(target_position: Vector3) -> Vector3:
	var target_level := 2 if target_position.y > FLOOR_SPLIT_Y else 1
	var current_level := 2 if global_position.y > FLOOR_SPLIT_Y else 1
	var on_ramp := absf(global_position.x) < 3.2 and absf(global_position.z) > 5.2 and absf(global_position.z) < 15.2
	var ramp_side := 1.0 if global_position.z >= 0.0 else -1.0
	var lower_base := Vector3(0.0, 0.85, ramp_side * 5.8)
	var upper_top := Vector3(0.0, 3.85, ramp_side * 14.45)

	# Finish traversing the ramp even when the actor crosses the floor-height threshold mid-slope.
	if on_ramp:
		if target_level == 2 and global_position.y < 3.15:
			return upper_top
		if target_level == 1 and global_position.y > 1.35:
			return lower_base
		route_target_level = -1
		if target_level == 2:
			return _upper_ring_waypoint(target_position)
		return target_position

	if current_level == target_level:
		route_target_level = -1
		if current_level == 2:
			return _upper_ring_waypoint(target_position)
		return target_position

	if route_target_level != target_level:
		route_target_level = target_level
		route_ramp_side = _choose_ramp_side(target_position, current_level)
		lower_base = Vector3(0.0, 0.85, route_ramp_side * 5.8)
		upper_top = Vector3(0.0, 3.85, route_ramp_side * 14.45)

	if current_level == 1:
		if _horizontal_distance(global_position, lower_base) > 1.6:
			return lower_base
		return upper_top

	# The upper floor is a ring around an open atrium. Follow its perimeter to the ramp,
	# rather than steering diagonally through the empty centre.
	return _upper_ring_waypoint(upper_top)

func _choose_ramp_side(target_position: Vector3, current_level: int) -> float:
	var positive_base := Vector3(0.0, 0.85, 5.8)
	var negative_base := Vector3(0.0, 0.85, -5.8)
	var positive_top := Vector3(0.0, 3.85, 14.45)
	var negative_top := Vector3(0.0, 3.85, -14.45)
	var positive_cost := 0.0
	var negative_cost := 0.0
	if current_level == 1:
		positive_cost = _horizontal_distance(global_position, positive_base) + _horizontal_distance(target_position, positive_top)
		negative_cost = _horizontal_distance(global_position, negative_base) + _horizontal_distance(target_position, negative_top)
	else:
		positive_cost = _upper_ring_distance(positive_top) + _horizontal_distance(target_position, positive_base)
		negative_cost = _upper_ring_distance(negative_top) + _horizontal_distance(target_position, negative_base)
	if is_equal_approx(positive_cost, negative_cost):
		return 1.0 if target_position.z >= global_position.z else -1.0
	return 1.0 if positive_cost < negative_cost else -1.0

func _horizontal_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))

func _upper_ring_distance(target_position: Vector3) -> float:
	var current_s := _upper_ring_coordinate(global_position)
	var target_s := _upper_ring_coordinate(target_position)
	var clockwise_distance := fposmod(target_s - current_s, RING_LENGTH)
	return minf(clockwise_distance, RING_LENGTH - clockwise_distance)

func _upper_ring_waypoint(target_position: Vector3) -> Vector3:
	var current_s := _upper_ring_coordinate(global_position)
	var target_s := _upper_ring_coordinate(target_position)
	var clockwise_distance := fposmod(target_s - current_s, RING_LENGTH)
	if clockwise_distance < 0.8 or RING_LENGTH - clockwise_distance < 0.8:
		return target_position

	var clockwise := clockwise_distance <= RING_LENGTH * 0.5
	var path_distance := clockwise_distance if clockwise else RING_LENGTH - clockwise_distance
	var segment_index := floori(current_s / RING_SIDE_LENGTH)
	var boundary_s := float(segment_index + 1) * RING_SIDE_LENGTH if clockwise else float(segment_index) * RING_SIDE_LENGTH
	var distance_to_boundary := fposmod(boundary_s - current_s, RING_LENGTH) if clockwise else fposmod(current_s - boundary_s, RING_LENGTH)
	# If already at a corner, advance to the next one so the waypoint cannot cause jitter.
	if distance_to_boundary < 1.4:
		boundary_s = fposmod(boundary_s + (RING_SIDE_LENGTH if clockwise else -RING_SIDE_LENGTH), RING_LENGTH)
		distance_to_boundary += RING_SIDE_LENGTH
	if distance_to_boundary < path_distance - 1.2:
		return _upper_ring_point(boundary_s)
	return target_position

func _upper_ring_coordinate(position: Vector3) -> float:
	var x := clampf(position.x, -RING_CENTER, RING_CENTER)
	var z := clampf(position.z, -RING_CENTER, RING_CENTER)
	if absf(z) >= absf(x):
		if z >= 0.0:
			return x + RING_CENTER
		return RING_SIDE_LENGTH * 2.0 + RING_CENTER - x
	if x >= 0.0:
		return RING_SIDE_LENGTH + RING_CENTER - z
	return RING_SIDE_LENGTH * 3.0 + z + RING_CENTER

func _upper_ring_point(coordinate: float) -> Vector3:
	var s := fposmod(coordinate, RING_LENGTH)
	if s < RING_SIDE_LENGTH:
		return Vector3(-RING_CENTER + s, 3.85, RING_CENTER)
	if s < RING_SIDE_LENGTH * 2.0:
		return Vector3(RING_CENTER, 3.85, RING_CENTER - (s - RING_SIDE_LENGTH))
	if s < RING_SIDE_LENGTH * 3.0:
		return Vector3(RING_CENTER - (s - RING_SIDE_LENGTH * 2.0), 3.85, -RING_CENTER)
	return Vector3(-RING_CENTER, 3.85, -RING_CENTER + (s - RING_SIDE_LENGTH * 3.0))

func _has_line_of_sight_to(target: Node3D) -> bool:
	var ray_start := global_position + Vector3.UP * 0.6
	var ray_end := target.global_position + Vector3.UP * 0.6
	var exclusions: Array[RID] = [get_rid()]
	if target is CollisionObject3D:
		exclusions.append((target as CollisionObject3D).get_rid())
	var query := PhysicsRayQueryParameters3D.create(ray_start, ray_end)
	query.exclude = exclusions
	query.collision_mask = collision_mask
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func _avoid_obstacles(desired: Vector3, target: Node3D) -> Vector3:
	var space_state := get_world_3d().direct_space_state
	var ray_origin := global_position + Vector3.UP * 0.48
	var exclusions: Array[RID] = [get_rid()]
	if target is CollisionObject3D:
		exclusions.append((target as CollisionObject3D).get_rid())
	for ramp_body in get_tree().get_nodes_in_group("navigation_ramp"):
		if ramp_body is CollisionObject3D:
			exclusions.append((ramp_body as CollisionObject3D).get_rid())
	var probe_angles: Array[float] = [0.0, -0.42, 0.42, -0.82, 0.82, -1.18, 1.18, -1.52, 1.52]
	var best_direction := desired
	var best_score := -INF
	var probe_length := 3.8
	for angle in probe_angles:
		var candidate := desired.rotated(Vector3.UP, angle).normalized()
		var query := PhysicsRayQueryParameters3D.create(ray_origin, ray_origin + candidate * probe_length)
		query.exclude = exclusions
		query.collision_mask = collision_mask
		var hit := space_state.intersect_ray(query)
		var clearance := probe_length
		if not hit.is_empty():
			clearance = ray_origin.distance_to(hit["position"])
		var alignment := candidate.dot(desired)
		var clearance_score := clampf(clearance / probe_length, 0.0, 1.0)
		var side_bonus := 0.1 if not is_zero_approx(angle) and signf(angle) == avoidance_bias else 0.0
		var score := alignment * 1.8 + clearance_score * 1.8 + side_bonus
		if clearance < 0.95:
			score -= 1.0
		if score > best_score:
			best_score = score
			best_direction = candidate
	return best_direction

func _chase_target(offset: Vector3, delta: float, target: Node3D) -> void:
	var direction := Vector3(offset.x, 0.0, offset.z)
	if direction.length() <= 0.001:
		velocity.x = move_toward(velocity.x, 0.0, 18.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 18.0 * delta)
		return
	direction = direction.normalized()
	if variant_id == 1:
		var lateral := Vector3(-direction.z, 0.0, direction.x)
		direction = (direction + lateral * sin(anim_time * 4.8) * 0.18).normalized()
	direction = _avoid_obstacles(direction, target)
	velocity.x = move_toward(velocity.x, direction.x * move_speed, 22.0 * delta)
	velocity.z = move_toward(velocity.z, direction.z * move_speed, 22.0 * delta)
	look_at(Vector3(global_position.x + direction.x, global_position.y, global_position.z + direction.z), Vector3.UP)

func _perform_attack() -> void:
	attack_warning = false
	if is_instance_valid(attack_ring):
		attack_ring.visible = false
	attack_state = AttackState.RECOVERY
	recovery_timer = 0.58
	_set_core_normal()
	_play_sfx("enemy_attack")

	var offset := player.global_position - global_position
	var distance := offset.length()
	var direction := offset.normalized()
	var lunge_speed := 6.5
	if variant_id == 1:
		lunge_speed = 8.6
	elif variant_id == 2:
		lunge_speed = 4.6
	velocity.x = direction.x * lunge_speed
	velocity.z = direction.z * lunge_speed

	if distance <= attack_range + 0.75:
		var parried := false
		if player.has_method("resolve_parry"):
			parried = bool(player.call("resolve_parry", self))
		if not parried and player.has_method("damage"):
			player.call("damage", attack_damage)

func on_parried() -> void:
	if is_instance_valid(attack_ring):
		attack_ring.visible = false
	stagger_timer = 0.62
	hit_reaction_timer = 0.2
	attack_state = AttackState.RECOVERY
	recovery_timer = 0.0
	attack_warning = false
	if is_instance_valid(core_material):
		core_material.emission = Color(0.08, 1.0, 0.82) * 1.5
		var flash := create_tween()
		flash.tween_interval(0.22)
		flash.tween_callback(_set_core_normal)
	var away := global_position - player.global_position
	if away.length() > 0.01:
		var direction := away.normalized()
		velocity.x = direction.x * 5.0
		velocity.z = direction.z * 5.0

func receive_melee_hit(direction: Vector3, force: float) -> void:
	if is_defeated:
		return
	var resistance := 0.62 if variant_id == 2 else 1.0
	velocity.x += direction.x * force * resistance
	velocity.z += direction.z * force * resistance
	stagger_timer = maxf(stagger_timer, 0.34 if variant_id == 2 else 0.5)
	hit_reaction_timer = 0.24
	attack_state = AttackState.RECOVERY
	recovery_timer = 0.0
	attack_warning = false
	if is_instance_valid(attack_ring):
		attack_ring.visible = false

func _set_core_normal() -> void:
	if is_instance_valid(core_material):
		core_material.emission = core_normal_emission
	if is_instance_valid(core_ring_material):
		core_ring_material.emission = Color(0.05, 0.62, 0.56)

func take_damage(amount: float) -> void:
	if is_defeated:
		return
	health = maxf(0.0, health - amount)
	health_bar_timer = 2.7
	if is_instance_valid(health_bar_root):
		health_bar_root.visible = true
	stagger_timer = maxf(stagger_timer, 0.09)
	hit_reaction_timer = 0.16
	attack_state = AttackState.RECOVERY
	recovery_timer = 0.0
	attack_warning = false
	_update_health_bar()
	if is_instance_valid(core_material):
		core_material.emission = Color(1.0, 0.72, 0.42) * 1.35
	if is_instance_valid(core_ring_material):
		core_ring_material.emission = Color(0.1, 1.0, 0.88) * 1.4
	if hit_sound_timer <= 0.0:
		_play_sfx("impact")
		hit_sound_timer = 0.11
	var flash := create_tween()
	flash.tween_interval(0.08)
	flash.tween_callback(_set_core_normal)
	if health <= 0.0:
		is_defeated = true
		_play_sfx("enemy_death")
		defeated.emit()
		set_physics_process(false)
		for child in get_children():
			if child is CollisionShape3D:
				child.set_deferred("disabled", true)
		var death_tween := create_tween()
		death_tween.set_parallel(true)
		death_tween.tween_property(visual_root, "scale", Vector3(0.01, 0.01, 0.01), 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		death_tween.tween_property(visual_root, "rotation:z", PI * 0.6, 0.28)
		death_tween.tween_property(visual_root, "position:y", -0.25, 0.28)
		death_tween.chain().tween_callback(queue_free)
