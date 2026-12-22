extends SceneTree
## Previa dos moradores. Uso: godot --rendering-method gl_compatibility -s tools/previa_gente.gd -- saida.png todos|poses|rosto [nome]
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	root.size = Vector2i(1600, 900)
	root.msaa_3d = Viewport.MSAA_4X
	var w := WorldEnvironment.new()
	w.environment = Environment.new()
	w.environment.background_mode = Environment.BG_COLOR
	w.environment.background_color = Color(0.36, 0.42, 0.36)
	w.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	w.environment.ambient_light_color = Color(0.8, 0.88, 1.0)
	w.environment.ambient_light_energy = 0.8
	w.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	root.add_child(w)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-42, 145, 0)
	sol.light_energy = 1.8
	sol.shadow_enabled = true
	root.add_child(sol)
	var chao := MeshInstance3D.new()
	chao.mesh = PlaneMesh.new()
	chao.mesh.size = Vector2(60, 60)
	var mc := StandardMaterial3D.new()
	mc.albedo_color = Color(0.24, 0.22, 0.15)
	chao.material_override = mc
	root.add_child(chao)
	var cam := Camera3D.new()
	cam.fov = 24
	root.add_child(cam)
	await process_frame
	var l := []
	if a[1] == "poses":
		for p in [["parado", 0.0, 1.0], ["andar", 0.02, 1.0], ["andar", 0.27, 1.0], ["andar", 0.52, 1.0], ["andar", 0.77, 1.0], ["sentar", 0.0, 1.0], ["lavrar", 0.0, 1.05], ["lavrar", 0.0, 1.75], ["rachar", 0.0, 1.35], ["rachar", 0.0, 2.2], ["aticar", 0.0, 1.0], ["deitar", 0.0, 1.0]]:
			l.append([a[2] if a.size() > 2 else "bento", p])
	else:
		for n in Gente.FICHAS:
			l.append([n, ["parado", 0.0, 1.0]])
	for i in l.size():
		var m := Morador.new()
		m.montar(l[i][0])
		root.add_child(m)
		var lin := i / 6
		m.position = Vector3((i % 6 - 2.5) * 1.35, 0, lin * -0.1 + (0.0 if lin == 0 else 3.0))
		m.rotation.y = PI + (0.9 if a[1] == "poses" else -0.15)
		if l[i][1][0] == "deitar":
			m.transform = Transform3D(Basis(m.basis.x, Vector3.BACK, Vector3.DOWN) if false else Basis(Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(0, -1, 0)), m.position + Vector3(0.8, 0.2, 0))
		m.pose = l[i][1][0]
		m.vel = Morador.VEL if m.pose == "andar" else 0.0
		m.posar(0.0)
		m.mistura = 1.0
		m.fase = l[i][1][1]
		m.t = l[i][1][2]
		m.vel *= 0.9999
		m.posar(0.0)
	if a[1] == "rosto":
		var k: int = Gente.FICHAS.keys().find(a[2])
		var c := root.get_child(root.get_child_count() - l.size() + k) as Morador
		var cab := c.position + Vector3(0, c.pos[Morador.CABECA].y + 0.05, 0)
		cam.position = cab + Vector3(0.15, 0.03, 1.5)
		cam.look_at(cab)
	else:
		cam.position = Vector3(0, 4.2, 14)
		cam.look_at(Vector3(0, 0.75, 1.0))
	for k in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(a[0])
	quit()
