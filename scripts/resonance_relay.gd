extends StaticBody3D

const ACTIVE_DURATION := 4.6
const RECHARGE_DURATION := 13.0
const PULSE_INTERVAL := 1.35
const PULSE_RADIUS := 5.25
const PULSE_DAMAGE := 12.0
const NETWORK_LINK_RANGE := 14.25
const NETWORK_CHARGE_PER_PULSE := 0.42
const NETWORK_CHARGE_THRESHOLD := 1.0
const NETWORK_ACTIVE_DURATION := 3.8

var relay_index := 0
var accent_color := Color(0.08, 0.82, 0.76)
var active_timer := 0.0
var recharge_timer := 0.0
var pulse_timer := 0.0
var pulse_phase := 0.0
var pulse_visual_timer := 0.0
var network_charge := 0.0
var network_source: Node3D
var overdrive_amplified := false
var activator: Node3D

var core_material: StandardMaterial3D
var pulse_ring: MeshInstance3D
var pulse_material: StandardMaterial3D


func configure(index: int, relay_accent: Color) -> void:
	relay_index = index
	accent_color = relay_accent


func _ready() -> void:
	name = "ResonanceRelay_%02d" % (relay_index + 1)
	add_to_group("resonance_relays")
	_build_relay()


func _build_relay() -> void:
	var collision := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.46
	shape.height = 1.5
	collision.shape = shape
	collision.position.y = 0.75
	add_child(collision)

	var dark := _material(Color(0.045, 0.06, 0.064))
	var metal := _material(Color(0.23, 0.26, 0.25))
	var trim := _material(accent_color.darkened(0.25), accent_color * 0.5)
	core_material = _material(Color(0.34, 0.16, 0.075), Color(0.48, 0.12, 0.025) * 0.5)

	var pad := CylinderMesh.new()
	pad.top_radius = 0.82
	pad.bottom_radius = 0.88
	pad.height = 0.18
	pad.radial_segments = 8
	_add_visual(pad, Vector3(0, 0.09, 0), metal)

	var lower_ring := TorusMesh.new()
	lower_ring.inner_radius = 0.68
	lower_ring.outer_radius = 0.76
	lower_ring.rings = 20
	lower_ring.ring_segments = 6
	_add_visual(lower_ring, Vector3(0, 0.2, 0), trim)

	var pedestal := BoxMesh.new()
	pedestal.size = Vector3(0.5, 0.92, 0.5)
	_add_visual(pedestal, Vector3(0, 0.72, 0), dark)

	var front_plate := BoxMesh.new()
	front_plate.size = Vector3(0.36, 0.54, 0.045)
	_add_visual(front_plate, Vector3(0, 0.74, -0.27), trim)

	for side in [-1.0, 1.0]:
		var brace := BoxMesh.new()
		brace.size = Vector3(0.12, 0.7, 0.16)
		var brace_instance := _add_visual(brace, Vector3(side * 0.34, 0.66, 0), metal)
		brace_instance.rotation.z = side * -0.18

	var core := SphereMesh.new()
	core.radius = 0.22
	core.height = 0.42
	core.radial_segments = 8
	core.rings = 5
	_add_visual(core, Vector3(0, 1.36, 0), core_material)

	var crown := TorusMesh.new()
	crown.inner_radius = 0.22
	crown.outer_radius = 0.27
	crown.rings = 18
	crown.ring_segments = 6
	_add_visual(crown, Vector3(0, 1.36, 0), trim)

	pulse_material = _material(Color(accent_color.r, accent_color.g, accent_color.b, 0.68), accent_color)
	pulse_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pulse_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var pulse_mesh := TorusMesh.new()
	pulse_mesh.inner_radius = 0.91
	pulse_mesh.outer_radius = 1.0
	pulse_mesh.rings = 28
	pulse_mesh.ring_segments = 8
	pulse_ring = _add_visual(pulse_mesh, Vector3(0, 0.23, 0), pulse_material)
	pulse_ring.rotation.x = PI / 2.0
	pulse_ring.visible = false


func _material(color: Color, glow: Color = Color.BLACK) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.58
	if glow != Color.BLACK:
		material.emission_enabled = true
		material.emission = glow
	return material


func _add_visual(mesh: Mesh, position: Vector3, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = position
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	return instance


func activate_from_player(user: Node3D) -> bool:
	if get_state_code() != 0:
		return false
	activator = user
	overdrive_amplified = is_instance_valid(user) and float(user.get("overdrive_timer")) > 0.0
	_active_start(ACTIVE_DURATION, 0.32)
	return true


func _active_start(duration: float, first_pulse_delay: float) -> void:
	network_charge = 0.0
	network_source = null
	active_timer = duration
	recharge_timer = RECHARGE_DURATION
	pulse_timer = first_pulse_delay
	pulse_phase = 0.0


func receive_network_charge(source: Node3D, amount: float, user: Node3D) -> bool:
	var current_state := get_state_code()
	if source == self or current_state == 1 or current_state == 2:
		return false
	network_source = source
	activator = user
	overdrive_amplified = is_instance_valid(source) and bool(source.get("overdrive_amplified"))
	if is_instance_valid(user):
		overdrive_amplified = overdrive_amplified or float(user.get("overdrive_timer")) > 0.0
	network_charge = minf(NETWORK_CHARGE_THRESHOLD, network_charge + amount)
	if network_charge >= NETWORK_CHARGE_THRESHOLD:
		_active_start(NETWORK_ACTIVE_DURATION, 0.28)
	return true


func get_state_code() -> int:
	if active_timer > 0.0:
		return 2
	if recharge_timer > 0.0:
		return 1
	if network_charge > 0.0:
		return 3
	return 0


func _process(delta: float) -> void:
	recharge_timer = maxf(0.0, recharge_timer - delta)
	if active_timer > 0.0:
		active_timer = maxf(0.0, active_timer - delta)
		pulse_timer -= delta
		pulse_phase += delta * 4.4
		var core_glow := 1.35 if overdrive_amplified else 0.9
		core_material.emission = accent_color * (core_glow + sin(pulse_phase * 1.7) * 0.25)
		if pulse_visual_timer > 0.0:
			pulse_visual_timer = maxf(0.0, pulse_visual_timer - delta)
			var pulse_progress := 1.0 - pulse_visual_timer / 0.55
			pulse_ring.visible = true
			var pulse_scale := 0.9 + pulse_progress * 4.3
			pulse_ring.scale = Vector3(pulse_scale, pulse_scale, 1.0)
			var pulse_alpha := 0.82 if overdrive_amplified else 0.68
			var pulse_glow := 1.0 if overdrive_amplified else 0.7
			pulse_material.albedo_color = Color(accent_color.r, accent_color.g, accent_color.b, (1.0 - pulse_progress) * pulse_alpha)
			pulse_material.emission = accent_color * ((1.0 - pulse_progress) * pulse_glow)
		else:
			pulse_ring.visible = true
			var idle_scale := 0.92 + sin(pulse_phase) * 0.06
			pulse_ring.scale = Vector3(idle_scale, idle_scale, 1.0)
			pulse_material.albedo_color = Color(accent_color.r, accent_color.g, accent_color.b, 0.3 if overdrive_amplified else 0.24)
			pulse_material.emission = accent_color * (0.34 if overdrive_amplified else 0.18)
		if pulse_timer <= 0.0 and active_timer > 0.0:
			_emit_pulse()
			pulse_timer = PULSE_INTERVAL
	else:
		pulse_visual_timer = 0.0
		pulse_ring.scale = Vector3.ONE
		if network_charge > 0.0 and recharge_timer <= 0.0:
			pulse_ring.visible = true
			pulse_material.albedo_color = Color(accent_color.r, accent_color.g, accent_color.b, 0.12 + network_charge * 0.18)
			pulse_material.emission = accent_color * (0.12 + network_charge * 0.24)
			var charge_scale := 0.82 + network_charge * 0.12
			pulse_ring.scale = Vector3(charge_scale, charge_scale, 1.0)
			core_material.emission = accent_color * (0.28 + network_charge * 0.55)
		else:
			pulse_ring.visible = false
			core_material.emission = Color(0.24, 0.065, 0.018)


func _send_network_charge() -> void:
	var next_relay: Node3D
	var best_distance := NETWORK_LINK_RANGE
	for candidate in get_tree().get_nodes_in_group("resonance_relays"):
		var relay := candidate as Node3D
		if not is_instance_valid(relay) or relay == self or not relay.has_method("receive_network_charge"):
			continue
		var relay_state := int(relay.call("get_state_code"))
		if relay_state != 0 and relay_state != 3:
			continue
		var distance := global_position.distance_to(relay.global_position)
		if distance < best_distance:
			best_distance = distance
			next_relay = relay
	if is_instance_valid(next_relay):
		var charge_amount := NETWORK_CHARGE_PER_PULSE * (1.45 if overdrive_amplified else 1.0)
		next_relay.call("receive_network_charge", self, charge_amount, activator)


func _emit_pulse() -> void:
	pulse_visual_timer = 0.55
	var hit_count := 0
	for candidate in get_tree().get_nodes_in_group("hostiles"):
		var enemy := candidate as Node3D
		if not is_instance_valid(enemy) or bool(enemy.get("is_defeated")):
			continue
		var offset := enemy.global_position - global_position
		var pulse_radius := PULSE_RADIUS * (1.22 if overdrive_amplified else 1.0)
		if absf(offset.y) > 2.2 or Vector2(offset.x, offset.z).length() > pulse_radius:
			continue
		if not enemy.has_method("take_damage"):
			continue
		var pulse_damage := PULSE_DAMAGE * (1.5 if overdrive_amplified else 1.0)
		enemy.call("take_damage", pulse_damage)
		if enemy.has_method("receive_melee_hit"):
			var push_direction := Vector3(offset.x, 0.0, offset.z).normalized()
			enemy.call("receive_melee_hit", push_direction, 4.8 if overdrive_amplified else 4.0)
		hit_count += 1

	if is_instance_valid(activator) and activator.has_method("on_relay_pulse"):
		activator.call("on_relay_pulse", hit_count)
	_send_network_charge()
