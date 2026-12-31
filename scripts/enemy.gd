extends CharacterBody3D

var health := 100.0
var attack_timer := 0.0
var player: CharacterBody3D

func _ready() -> void:
	var collision := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.48
	shape.height = 1.6
	collision.shape = shape
	add_child(collision)
	var body := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.48
	mesh.height = 1.6
	body.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.32, 0.12, 0.1)
	mat.emission_enabled = true
	mat.emission = Color(0.12, 0.015, 0.008)
	body.material_override = mat
	add_child(body)
	var eye := MeshInstance3D.new()
	var eye_mesh := SphereMesh.new()
	eye_mesh.radius = 0.16
	eye_mesh.height = 0.32
	eye.mesh = eye_mesh
	var eye_mat := StandardMaterial3D.new()
	eye_mat.albedo_color = Color(1.0, 0.18, 0.04)
	eye_mat.emission_enabled = true
	eye_mat.emission = Color(1.0, 0.04, 0.01)
	eye.material_override = eye_mat
	eye.position = Vector3(0, 0.28, -0.4)
	add_child(eye)
	player = get_tree().current_scene.get_node_or_null("Player") as CharacterBody3D

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		player = get_tree().current_scene.get_node_or_null("Player") as CharacterBody3D
		return
	var offset := player.global_position - global_position
	if offset.length() > 1.5:
		var dir := offset.normalized()
		velocity.x = dir.x * 3.8
		velocity.z = dir.z * 3.8
		look_at(Vector3(player.global_position.x, global_position.y, player.global_position.z), Vector3.UP)
	else:
		velocity.x = 0.0
		velocity.z = 0.0
		attack_timer -= delta
		if attack_timer <= 0.0:
			attack_timer = 0.9
			if player.has_method("damage"):
				player.damage(8.0)
	velocity.y -= 18.0 * delta
	move_and_slide()

func take_damage(amount: float) -> void:
	health -= amount
	if health <= 0.0:
		queue_free()
