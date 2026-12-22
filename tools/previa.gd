extends SceneTree
## Previa das poses: godot --display-driver x11 --rendering-method gl_compatibility -s tools/previa.gd -- saida.png [especies]
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	root.size = Vector2i(1500, 1000)
	var w := WorldEnvironment.new()
	w.environment = Environment.new()
	w.environment.background_mode = Environment.BG_COLOR
	w.environment.background_color = Color(0.42, 0.5, 0.42)
	w.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	w.environment.ambient_light_color = Color(0.8, 0.88, 1.0)
	w.environment.ambient_light_energy = 0.9
	w.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	root.add_child(w)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-48, 50, 0)
	sol.light_energy = 2.2
	sol.shadow_enabled = true
	root.add_child(sol)
	var chao := MeshInstance3D.new()
	chao.mesh = PlaneMesh.new()
	chao.mesh.size = Vector2(60, 60)
	var mc := StandardMaterial3D.new()
	mc.albedo_color = Color(0.2, 0.2, 0.12)
	chao.material_override = mc
	root.add_child(chao)
	var cam := Camera3D.new()
	cam.fov = 21
	root.add_child(cam)
	await process_frame
	var n := 0
	for e: String in (a[1].split(",") if a.size() > 1 else ["cervo", "cerva", "javali", "coelho"]):
		var u := 0.28 if e == "coelho" else (0.75 if e == "javali" else 1.0)
		var i := 0
		for pose in [["parado", 0.0, 0.0], ["pastar", 0.0, 0.0], ["alerta", 0.0, 0.0], ["andar", 1.0, 0.4], ["fugir", 9.0, 0.25], ["fugir", 9.0, 0.75], ["morto", 0.0, 0.0]]:
			var b := Bicho.new()
			b.montar(e)
			root.add_child(b)
			b.position = Vector3((i % 4 - 1.5) * 2.7 * u, 0, (i / 4) * -3.4 * u + n * 100.0)
			b.rotation.y = -PI * 0.5 + (0.0 if i < 5 else 0.5)
			b.estado = pose[0]
			for k in 60:
				b.posar(0.05)
			b.vel = pose[1]
			for k in 20:
				b.posar(0.05)
			b.fase = pose[2]
			b.vel *= 0.999
			b.posar(0.0)
			i += 1
		chao.position = Vector3(0, 0, n * 100.0)
		cam.position = Vector3(0, 2.6, 13.5) * u + Vector3(0, 0, n * 100.0)
		cam.look_at(Vector3(0, 0.9, -1.2) * u + Vector3(0, 0, n * 100.0))
		for k in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(a[0].replace(".png", "_%s.png" % e))
		n += 1
		for b in root.get_children():
			if b is Bicho:
				b.queue_free()
	print("previa pronta ", RenderingServer.get_video_adapter_name())
	quit()
