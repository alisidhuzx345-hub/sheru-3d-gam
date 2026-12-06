extends Node3D

# --- GAME STATE & VARIABLES ---
var score: int = 0
var is_driving: bool = false
var is_night: bool = false
var is_raining: bool = false
var nitro: float = 100.0
var is_boosting: bool = false
var cam_yaw: float = 0.0
var cam_pitch: float = -0.35

# --- NODES ---
var player: CharacterBody3D
var car: CharacterBody3D
var cam_pivot: Node3D
var camera: Camera3D
var sun: DirectionalLight3D
var world_env: WorldEnvironment
var rain_particles: GPUParticles3D
var headlights: Node3D
var npc_cars: Array = []
var pedestrians: Array = []
var coins: Array = []

# --- UI NODES ---
var score_label: Label
var nitro_bar: ProgressBar
var drive_btn: Button
var boost_btn: Button
var horn_btn: Button
var radar_control: Control
var pause_panel: Panel

# --- AUDIO ---
var audio_player: AudioStreamPlayer
var playback: AudioStreamGeneratorPlayback

func _ready():
	setup_environment()
	setup_audio()
	build_city()
	spawn_player()
	spawn_car()
	spawn_traffic_and_npcs()
	spawn_coins()
	setup_ui()

func setup_environment():
	world_env = WorldEnvironment.new()
	var env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky = Sky.new()
	var sky_mat = ProceduralSkyMaterial.new()
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.8
	world_env.environment = env
	add_child(world_env)

	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.shadow_enabled = true
	add_child(sun)

	# Rain System
	rain_particles = GPUParticles3D.new()
	rain_particles.amount = 1500
	rain_particles.lifetime = 1.2
	rain_particles.emitting = false
	var p_mat = ParticleProcessMaterial.new()
	p_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	p_mat.emission_box_extents = Vector3(40, 1, 40)
	p_mat.direction = Vector3(0, -1, 0)
	p_mat.initial_velocity_min = 25.0
	p_mat.initial_velocity_max = 35.0
	rain_particles.process_material = p_mat
	var mesh = BoxMesh.new()
	mesh.size = Vector3(0.05, 0.8, 0.05)
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(0.6, 0.8, 1.0, 0.6)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material = mat
	rain_particles.draw_pass_1 = mesh
	rain_particles.position = Vector3(0, 25, 0)
	add_child(rain_particles)

func setup_audio():
	audio_player = AudioStreamPlayer.new()
	var gen = AudioStreamGenerator.new()
	gen.mix_rate = 22050
	gen.buffer_length = 0.2
	audio_player.stream = gen
	add_child(audio_player)
	audio_player.play()
	playback = audio_player.get_stream_playback()

func play_tone(freq: float, duration: float):
	if not playback:
		return
	var sample_rate = 22050.0
	var frames = int(sample_rate * duration)
	for i in range(min(frames, playback.get_frames_available())):
		var t = float(i) / sample_rate
		var sample = sin(TAU * freq * t) * 0.3 * (1.0 - float(i) / frames)
		playback.push_frame(Vector2(sample, sample))

func build_city():
	# Ground
	var ground = StaticBody3D.new()
	var col = CollisionShape3D.new()
	var box = BoxShape3D.new()
	box.size = Vector3(300, 1, 300)
	col.shape = box
	ground.add_child(col)
	
	var mesh_inst = MeshInstance3D.new()
	var plane = PlaneMesh.new()
	plane.size = Vector2(300, 300)
	var g_mat = StandardMaterial3D.new()
	g_mat.albedo_color = Color(0.18, 0.2, 0.22)
	plane.material = g_mat
	mesh_inst.mesh = plane
	mesh_inst.position.y = 0.5
	ground.add_child(mesh_inst)
	add_child(ground)

	# Roads & Buildings
	var rng = RandomNumberGenerator.new()
	rng.seed = 42
	for x in range(-100, 120, 40):
		for z in range(-100, 120, 40):
			if abs(x) < 25 and abs(z) < 25:
				continue
			var b_height = rng.randf_range(12.0, 45.0)
			var b_body = StaticBody3D.new()
			b_body.position = Vector3(x, b_height / 2.0 + 0.5, z)
			var b_col = CollisionShape3D.new()
			var b_shape = BoxShape3D.new()
			b_shape.size = Vector3(18, b_height, 18)
			b_col.shape = b_shape
			b_body.add_child(b_col)

			var b_mesh = MeshInstance3D.new()
			var b_box = BoxMesh.new()
			b_box.size = Vector3(18, b_height, 18)
			var b_mat = StandardMaterial3D.new()
			b_mat.albedo_color = Color(rng.randf_range(0.2, 0.7), rng.randf_range(0.2, 0.7), rng.randf_range(0.3, 0.8))
			b_box.material = b_mat
			b_mesh.mesh = b_box
			b_body.add_child(b_mesh)
			add_child(b_body)

func spawn_player():
	player = CharacterBody3D.new()
	player.position = Vector3(0, 2, 0)
	var col = CollisionShape3D.new()
	var cap = CapsuleShape3D.new()
	cap.radius = 0.5
	cap.height = 1.8
	col.shape = cap
	player.add_child(col)

	# White Lion Character Visuals ("Sheru Bhai")
	var body_mesh = MeshInstance3D.new()
	var body_box = BoxMesh.new()
	body_box.size = Vector3(0.9, 1.1, 0.6)
	var white_fur = StandardMaterial3D.new()
	white_fur.albedo_color = Color(0.95, 0.95, 0.98)
	body_box.material = white_fur
	body_mesh.mesh = body_box
	player.add_child(body_mesh)

	# Lion Head & Golden Mane
	var mane_mesh = MeshInstance3D.new()
	var mane_sphere = SphereMesh.new()
	mane_sphere.radius = 0.55
	var gold_mat = StandardMaterial3D.new()
	gold_mat.albedo_color = Color(0.95, 0.75, 0.2)
	mane_sphere.material = gold_mat
	mane_mesh.mesh = mane_sphere
	mane_mesh.position = Vector3(0, 0.85, 0)
	player.add_child(mane_mesh)

	# Camera Pivot
	cam_pivot = Node3D.new()
	cam_pivot.position = Vector3(0, 1.5, 0)
	player.add_child(cam_pivot)

	camera = Camera3D.new()
	camera.position = Vector3(0, 2.5, 6.5)
	camera.rotation_degrees = Vector3(-15, 0, 0)
	cam_pivot.add_child(camera)

	add_child(player)

func spawn_car():
	car = CharacterBody3D.new()
	car.position = Vector3(6, 1.2, 4)
	var col = CollisionShape3D.new()
	var box = BoxShape3D.new()
	box.size = Vector3(2.2, 1.2, 4.4)
	col.shape = box
	car.add_child(col)

	# Luxury Sports Car Body
	var chassis = MeshInstance3D.new()
	var c_box = BoxMesh.new()
	c_box.size = Vector3(2.2, 0.8, 4.4)
	var car_mat = StandardMaterial3D.new()
	car_mat.albedo_color = Color(0.9, 0.1, 0.15)
	car_mat.metallic = 0.8
	car_mat.roughness = 0.2
	c_box.material = car_mat
	chassis.mesh = c_box
	car.add_child(chassis)

	var cabin = MeshInstance3D.new()
	var cab_box = BoxMesh.new()
	cab_box.size = Vector3(1.8, 0.6, 2.2)
	var glass_mat = StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.1, 0.1, 0.15)
	cab_box.material = glass_mat
	cabin.mesh = cab_box
	cabin.position = Vector3(0, 0.65, -0.2)
	car.add_child(cabin)

	# Headlights
	headlights = Node3D.new()
	for side in [-0.7, 0.7]:
		var spot = SpotLight3D.new()
		spot.position = Vector3(side, 0.1, -2.2)
		spot.spot_range = 35.0
		spot.spot_angle = 35.0
		spot.light_energy = 4.0
		spot.visible = false
		headlights.add_child(spot)
	car.add_child(headlights)

	add_child(car)

func spawn_traffic_and_npcs():
	for i in range(6):
		var npc_car = MeshInstance3D.new()
		var box = BoxMesh.new()
		box.size = Vector3(2.0, 1.2, 4.0)
		var mat = StandardMaterial3D.new()
		mat.albedo_color = Color(0.2, 0.5, 0.9)
		box.material = mat
		npc_car.mesh = box
		npc_car.position = Vector3(-20 + i * 15, 1.1, -30 - i * 10)
		add_child(npc_car)
		npc_cars.append(npc_car)

	for i in range(8):
		var ped = MeshInstance3D.new()
		var cap = CapsuleMesh.new()
		cap.radius = 0.35
		cap.height = 1.6
		var mat = StandardMaterial3D.new()
		mat.albedo_color = Color(0.3, 0.8, 0.4)
		cap.material = mat
		ped.mesh = cap
		ped.position = Vector3(-15 + i * 8, 1.3, 15 + i * 5)
		add_child(ped)
		pedestrians.append(ped)

func spawn_coins():
	for i in range(25):
		var coin = MeshInstance3D.new()
		var cyl = CylinderMesh.new()
		cyl.top_radius = 0.6
		cyl.bottom_radius = 0.6
		cyl.height = 0.15
		var mat = StandardMaterial3D.new()
		mat.albedo_color = Color(1.0, 0.85, 0.0)
		mat.emission_enabled = true
		mat.emission = Color(0.8, 0.6, 0.0)
		cyl.material = mat
		coin.mesh = cyl
		coin.rotation_degrees.x = 90
		coin.position = Vector3(randf_range(-80, 80), 1.5, randf_range(-80, 80))
		add_child(coin)
		coins.append(coin)

func setup_ui():
	var canvas = CanvasLayer.new()
	add_child(canvas)

	# Top HUD
	score_label = Label.new()
	score_label.text = "SHERU COINS: 0"
	score_label.position = Vector2(20, 20)
	score_label.add_theme_font_size_override("font_size", 28)
	canvas.add_child(score_label)

	nitro_bar = ProgressBar.new()
	nitro_bar.position = Vector2(20, 65)
	nitro_bar.size = Vector2(220, 24)
	nitro_bar.value = 100
	canvas.add_child(nitro_bar)

	# Environment Buttons
	var night_btn = Button.new()
	night_btn.text = "Night"
	night_btn.position = Vector2(260, 20)
	night_btn.size = Vector2(90, 45)
	night_btn.pressed.connect(toggle_night)
	canvas.add_child(night_btn)

	var rain_btn = Button.new()
	rain_btn.text = "Rain"
	rain_btn.position = Vector2(360, 20)
	rain_btn.size = Vector2(90, 45)
	rain_btn.pressed.connect(toggle_rain)
	canvas.add_child(rain_btn)

	# Touch Movement Buttons (Left Side)
	create_touch_btn(canvas, "W", Vector2(100, 460), "move_forward")
	create_touch_btn(canvas, "S", Vector2(100, 580), "move_back")
	create_touch_btn(canvas, "A", Vector2(30, 520), "move_left")
	create_touch_btn(canvas, "D", Vector2(170, 520), "move_right")

	# Action Buttons (Right Side)
	drive_btn = Button.new()
	drive_btn.text = "CAR"
	drive_btn.position = Vector2(850, 440)
	drive_btn.size = Vector2(95, 65)
	drive_btn.pressed.connect(toggle_drive)
	canvas.add_child(drive_btn)

	var jump_btn = create_touch_btn(canvas, "JUMP", Vector2(960, 520), "jump")

	boost_btn = Button.new()
	boost_btn.text = "NITRO"
	boost_btn.position = Vector2(850, 520)
	boost_btn.size = Vector2(95, 65)
	boost_btn.button_down.connect(func(): is_boosting = true)
	boost_btn.button_up.connect(func(): is_boosting = false)
	canvas.add_child(boost_btn)

	horn_btn = Button.new()
	horn_btn.text = "HORN"
	horn_btn.position = Vector2(960, 440)
	horn_btn.size = Vector2(95, 65)
	horn_btn.pressed.connect(func(): play_tone(320.0, 0.25))
	canvas.add_child(horn_btn)

func create_touch_btn(parent: Node, label_text: String, pos: Vector2, action: String) -> Button:
	var btn = Button.new()
	btn.text = label_text
	btn.position = pos
	btn.size = Vector2(65, 65)
