class_name Floresta
extends Node3D
## Planta arvores, pedras e vegetacao rasteira. Tudo sai da semente do mundo, entao o
## salvamento so guarda o que foi removido.

const C := 32
const LADO := Terreno.TAM / C
const CEL := 24.0

var terreno: Terreno
var alcance_perto := 46.0
var alcance_longe := 260.0
var densidade := 1.0

var arv_pos := PackedVector3Array()
var arv_esc := PackedFloat32Array()
var arv_giro := PackedFloat32Array()
var arv_var := PackedByteArray()
var arv_vida := PackedByteArray()
var arv_ref := {}          # id -> [mm perto, indice, mm longe, indice, corpo, dono]
var pedras := {}           # id -> {no, vida}
var soltos := {}           # id -> {no, tipo}
var cortadas := {}
var quebradas := {}
var pegos := {}

var modelos: Array[ArrayMesh] = []
var altura_modelo := [17.0, 14.0, 13.0, 11.0]
var nos_perto: Array[MultiMeshInstance3D] = []
var nos_longe: Array[MultiMeshInstance3D] = []
var malha_capim: ArrayMesh
var malha_samambaia: ArrayMesh
var malha_arbusto: ArrayMesh
var mat_capim: ShaderMaterial
var mat_samambaia: ShaderMaterial
var mat_longe: ShaderMaterial
var celulas := {}
var tarefas: Array[int] = []
var cel_atual := Vector2i(9999, 9999)
var bocas: Array[Vector3] = []          # entradas de caverna: xz + angulo
var clareiras: Array[Vector3] = []      # vilas: xz + raio, sem arvores nem pedras (os numeros delas continuam existindo)
var areas_limpas: Array[Vector3] = []   # xz + raio: sem capim dentro das construcoes


func gerar(t: Terreno, semente: int) -> void:
	terreno = t
	_modelos()
	await _retratos()
	var r := RandomNumberGenerator.new()
	r.seed = semente * 31 + 5
	_plantar(r)
	_pedras(r)
	_arbustos(r)
	_soltos(r)


func _modelos() -> void:
	var pinho := Plantas.casca("casca_pinho")
	pinho.albedo_color = Color(0.62, 0.62, 0.62)
	var clara := Plantas.casca("casca_folhosa")
	var agulha := Plantas.folha("galho_abeto", 0.10, 0.0, Color(0.95, 1.0, 0.86))
	var folha := Plantas.folha("galho_folhas", 0.16, 0.0, Color(0.78, 0.82, 0.62))
	modelos = [
		Plantas.conifera(11, altura_modelo[0], pinho, agulha),
		Plantas.conifera(29, altura_modelo[1], pinho, agulha),
		Plantas.folhosa(5, altura_modelo[2], clara, folha),
		Plantas.folhosa(17, altura_modelo[3], clara, folha)]
	folha.set_shader_parameter("muda", 1.0)
	mat_capim = Plantas.folha("capim", 0.10, 32.0, Color(0.95, 0.95, 0.8))
	mat_capim.set_shader_parameter("muda", 0.55)
	mat_samambaia = Plantas.folha("samambaia", 0.08, 44.0)
	malha_capim = Plantas.capim(mat_capim)
	malha_samambaia = Plantas.samambaia(3, mat_samambaia)
	mat_samambaia.set_shader_parameter("muda", 0.6)
	var mat_arbusto := Plantas.folha("galho_folhas", 0.09, 85.0, Color(0.62, 0.72, 0.5))
	mat_arbusto.set_shader_parameter("muda", 0.9)
	malha_arbusto = Plantas.arbusto(8, mat_arbusto)


## Fotografa cada modelo uma vez para desenhar as arvores distantes.
func _retratos() -> void:
	mat_longe = ShaderMaterial.new()
	mat_longe.shader = load("res://shaders/longe.gdshader")
	if DisplayServer.get_name() == "headless":
		return
	var vp := SubViewport.new()
	vp.size = Vector2i(2048, 1024)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var amb := Environment.new()
	amb.background_mode = Environment.BG_COLOR
	amb.background_color = Color(0, 0, 0, 0)
	amb.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	amb.ambient_light_color = Color.WHITE
	amb.ambient_light_energy = 0.62
	var we := WorldEnvironment.new()
	we.environment = amb
	vp.add_child(we)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-50, 30, 0)
	sol.light_energy = 0.35
	vp.add_child(sol)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 18.0
	cam.position = Vector3(18.0, 9.0, 40)
	cam.far = 100
	vp.add_child(cam)
	for i in 4:
		var mi := MeshInstance3D.new()
		mi.mesh = modelos[i]
		mi.position = Vector3(4.5 + i * 9.0, 0, 0)
		vp.add_child(mi)
	add_child(vp)
	for k in 3:
		await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.fix_alpha_edges()
	img.generate_mipmaps()
	mat_longe.set_shader_parameter("retratos", ImageTexture.create_from_image(img))
	vp.queue_free()


func _pode(x: float, z: float, folga: float) -> bool:
	for b in bocas:
		var r := Vector2(x - b.x, z - b.y).rotated(-b.z)
		if r.x > -9.0 and r.x < 10.0 and absf(r.y) < 4.6:
			return false
	return terreno.altura(x, z) > Terreno.NIVEL_AGUA + folga and Vector2(x, z).length() > 11.0


func na_clareira(x: float, z: float) -> bool:
	for c in clareiras:
		if Vector2(x - c.x, z - c.y).length_squared() < c.z * c.z:
			return true
	return false


func _plantar(r: RandomNumberGenerator) -> void:
	var dens := FastNoiseLite.new()
	dens.seed = r.randi()
	dens.frequency = 0.014
	var passo := 5.2
	var lim := Terreno.MEIO - 8.0
	var por_chunk := {}
	var z := -lim
	while z < lim:
		var x := -lim
		while x < lim:
			var px := x + r.randf_range(0.0, passo * 0.9)
			var pz := z + r.randf_range(0.0, passo * 0.9)
			var sorte := r.randf()
			var esc := r.randf_range(0.72, 1.22)
			var giro := r.randf() * TAU
			var qual := r.randf()
			x += passo
			var clareira := smoothstep(11.0, 30.0, Vector2(px, pz).length())
			if sorte > (0.55 + dens.get_noise_2d(px, pz) * 0.8) * clareira or not _pode(px, pz, 0.7):
				continue
			if terreno.normal(px, pz).y < 0.8:
				continue
			var h := terreno.altura(px, pz)
			# folhosas perto da agua, coniferas morro acima
			var p_folhosa := clampf(0.62 - h * 0.07 + dens.get_noise_2d(px + 500, pz) * 0.7, 0.06, 0.9)
			var va := (2 if qual < p_folhosa * 0.5 else 3) if qual < p_folhosa else (0 if r.randf() < 0.6 else 1)
			var id := arv_pos.size()
			arv_pos.append(Vector3(px, h, pz))
			arv_esc.append(esc)
			arv_giro.append(giro)
			arv_var.append(va)
			arv_vida.append(5)
			if na_clareira(px, pz):
				continue
			var c := Vector2i(int((px + Terreno.MEIO) / C), int((pz + Terreno.MEIO) / C))
			if not por_chunk.has(c):
				por_chunk[c] = [[], [], [], []]
			por_chunk[c][va].append(id)
		z += passo
	var quadro := QuadMesh.new()
	quadro.size = Vector2(9, 18)
	quadro.center_offset = Vector3(0, 9, 0)
	quadro.material = mat_longe
	var tronco := CylinderShape3D.new()
	tronco.radius = 0.3
	tronco.height = 6.0
	for c in por_chunk:
		_chunk(c, por_chunk[c], quadro, tronco)


func _chunk(c: Vector2i, grupos: Array, quadro: Mesh, tronco: Shape3D) -> void:
	var centro := Vector3((c.x + 0.5) * C - Terreno.MEIO, 0, (c.y + 0.5) * C - Terreno.MEIO)
	centro.y = terreno.altura(centro.x, centro.z)
	# mesma caixa nos dois niveis: a troca perto/longe acontece na mesma distancia
	var caixa := AABB(Vector3(-C * 0.5 - 4, -16, -C * 0.5 - 4), Vector3(C + 8, 52, C + 8))
	var todos: Array = grupos[0] + grupos[1] + grupos[2] + grupos[3]
	var longe := MultiMesh.new()
	longe.transform_format = MultiMesh.TRANSFORM_3D
	longe.use_colors = true
	longe.use_custom_data = true
	longe.mesh = quadro
	longe.instance_count = todos.size()
	var corpo := StaticBody3D.new()
	corpo.position = centro
	corpo.collision_layer = 1 | 2
	var donos := {}
	var k := 0
	for va in 4:
		if grupos[va].is_empty():
			continue
		var perto := MultiMesh.new()
		perto.transform_format = MultiMesh.TRANSFORM_3D
		perto.use_colors = true
		perto.mesh = modelos[va]
		perto.instance_count = grupos[va].size()
		for i in grupos[va].size():
			var id: int = grupos[va][i]
			var xf := transf(id)
			xf.origin -= centro
			var tom := cor_arvore(id)
			perto.set_instance_transform(i, xf)
			perto.set_instance_color(i, tom)
			longe.set_instance_transform(k, xf)
			longe.set_instance_color(k, tom)
			longe.set_instance_custom_data(k, Color(va, 0, 0))
			var dono := corpo.create_shape_owner(corpo)
			corpo.shape_owner_set_transform(dono, Transform3D(Basis(), xf.origin + Vector3(0, 2.8, 0)))
			corpo.shape_owner_add_shape(dono, tronco)
			donos[dono] = id
			arv_ref[id] = [perto, i, longe, k, corpo, dono]
			k += 1
		nos_perto.append(_mostrar(perto, centro, caixa, 0.0, alcance_perto, true))
	nos_longe.append(_mostrar(longe, centro, caixa, alcance_perto, alcance_longe, false))
	corpo.set_meta("donos", donos)
	add_child(corpo)


func _mostrar(mm: MultiMesh, pos: Vector3, caixa: AABB, de: float, ate: float, sombra: bool) -> MultiMeshInstance3D:
	var no := MultiMeshInstance3D.new()
	no.multimesh = mm
	no.position = pos
	no.custom_aabb = caixa
	no.visibility_range_begin = de
	no.visibility_range_end = ate
	no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if sombra else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(no)
	return no


func qualidade(perto: float, longe: float, dens: float) -> void:
	alcance_perto = perto
	alcance_longe = longe
	for n in nos_perto:
		n.visibility_range_end = perto
	for n in nos_longe:
		n.visibility_range_begin = perto
		n.visibility_range_end = longe
	if dens != densidade:
		densidade = dens
		refazer_capim()


func transf(id: int) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, arv_giro[id]).scaled(Vector3.ONE * arv_esc[id]), arv_pos[id])


func cor_arvore(id: int) -> Color:
	var a := fposmod(id * 0.6180339, 1.0)
	return Color(lerpf(0.86, 1.1, a), lerpf(0.88, 1.05, fposmod(a * 7.0, 1.0)), lerpf(0.8, 1.0, fposmod(a * 3.0, 1.0)), 1.0)


# ---------- pedras, arbustos e coisas soltas ----------

static func malhas_glb(nome: String) -> Array[Mesh]:
	var cena: Node = load("res://assets/models/%s.glb" % nome).instantiate()
	var saida: Array[Mesh] = []
	for n in cena.find_children("*", "MeshInstance3D", true, false):
		saida.append(n.mesh)
	cena.free()
	return saida


func _pedras(r: RandomNumberGenerator) -> void:
	var tipos := malhas_glb("rock_moss_set_01")
	var pequenas := tipos.size()
	tipos.append_array(malhas_glb("boulder_01"))
	var formas := []
	for m in tipos:
		formas.append(m.create_convex_shape(true, true))
	for id in 330:
		var x := r.randf_range(-225, 225)
		var z := r.randf_range(-225, 225)
		var grande := id % 7 == 0
		var q := pequenas if grande else r.randi() % pequenas
		var esc := r.randf_range(1.5, 3.2) if grande else r.randf_range(0.35, 1.15)
		var giro := r.randf() * TAU
		if not _pode(x, z, -1.2) or quebradas.has(id) or na_clareira(x, z):
			continue
		var corpo := StaticBody3D.new()
		corpo.collision_layer = 1 | 2
		corpo.set_meta("pedra", id)
		corpo.position = Vector3(x, terreno.altura(x, z) + (-0.22 if grande else 0.12) * esc, z)
		corpo.basis = Basis(Quaternion(Vector3.UP, terreno.normal(x, z))) * Basis(Vector3.UP, giro)
		var mi := MeshInstance3D.new()
		mi.mesh = tipos[q]
		mi.scale = Vector3.ONE * esc
		mi.visibility_range_end = 170.0 if grande else 75.0
		var cs := CollisionShape3D.new()
		var forma: ConvexPolygonShape3D = formas[q].duplicate()
		var pts := forma.points
		for i in pts.size():
			pts[i] *= esc
		forma.points = pts
		cs.shape = forma
		corpo.add_child(mi)
		corpo.add_child(cs)
		add_child(corpo)
		pedras[id] = {no = corpo, vida = 9 if grande else 4, rende = 12 if grande else 4}


func _arbustos(r: RandomNumberGenerator) -> void:
	var por := {}
	for i in 1500:
		var x := r.randf_range(-230, 230)
		var z := r.randf_range(-230, 230)
		var xf := Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(0.6, 1.5)), Vector3.ZERO)
		if not _pode(x, z, 0.35) or na_clareira(x, z):
			continue
		var c := Vector2i(int((x + Terreno.MEIO) / 64), int((z + Terreno.MEIO) / 64))
		xf.origin = Vector3(x, terreno.altura(x, z), z)
		if not por.has(c):
			por[c] = []
		por[c].append(xf)
	for c in por:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = malha_arbusto
		mm.instance_count = por[c].size()
		for i in por[c].size():
			mm.set_instance_transform(i, por[c][i])
		var no := MultiMeshInstance3D.new()
		no.multimesh = mm
		no.visibility_range_end = 135.0
		no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(no)


func _soltos(r: RandomNumberGenerator) -> void:
	var pedra := malhas_glb("rock_moss_set_01")[2]
	var m := Malha.new()
	m.tubo([Vector3(-0.45, 0.03, 0), Vector3(-0.1, 0.05, 0.05), Vector3(0.45, 0.03, -0.03)], [0.022, 0.028, 0.012], 5, 1.0, 1.0, true)
	m.tubo([Vector3(0.0, 0.05, 0.03), Vector3(0.2, 0.05, 0.2)], [0.014, 0.006], 4, 1.0, 1.0)
	var graveto := m.pronta(Plantas.casca("casca_folhosa"))
	for id in 700:
		var perto := id < 60
		var raio := 45.0 if perto else 215.0
		var x := r.randf_range(-raio, raio)
		var z := r.randf_range(-raio, raio)
		var giro := r.randf() * TAU
		if pegos.has(id) or terreno.altura(x, z) < Terreno.NIVEL_AGUA + 0.1 or na_clareira(x, z):
			continue
		var eh_pedra := id % 3 == 0
		var mi := MeshInstance3D.new()
		mi.mesh = pedra if eh_pedra else graveto
		mi.position = Vector3(x, terreno.altura(x, z), z)
		mi.basis = Basis(Quaternion(Vector3.UP, terreno.normal(x, z))) * Basis(Vector3.UP, giro)
		if eh_pedra:
			mi.basis = mi.basis.scaled(Vector3.ONE * 0.13)
		mi.visibility_range_end = 26.0
		add_child(mi)
		soltos[id] = {no = mi, tipo = "pedra" if eh_pedra else "madeira"}
	# plantas silvestres: de onde vem as sementes
	var especies := Itens.CULTURAS.keys()
	for i in 170:
		var id := 700 + i
		var raio := 50.0 if i < 20 else 200.0
		var x := r.randf_range(-raio, raio)
		var z := r.randf_range(-raio, raio)
		var giro := r.randf() * TAU
		if pegos.has(id) or not _pode(x, z, 0.4) or terreno.mascara(x, z).b > 0.4 or na_clareira(x, z):
			continue
		var no := Roca.pe(especies[i % 5], true)
		no.position = Vector3(x, terreno.altura(x, z), z)
		no.rotation.y = giro
		no.scale = Vector3.ONE * 0.75
		no.visibility_range_end = 55.0
		add_child(no)
		soltos[id] = {no = no, tipo = "muda:" + especies[i % 5]}


func solto_perto(p: Vector3, raio: float) -> int:
	var melhor := -1
	for id in soltos:
		var d: float = soltos[id].no.position.distance_to(p)
		if d < raio:
			raio = d
			melhor = id
	return melhor


func pegar(id: int) -> String:
	var s: Dictionary = soltos[id]
	s.no.queue_free()
	soltos.erase(id)
	pegos[id] = true
	return s.tipo


func arvore_do_choque(choque: Dictionary) -> int:
	var c: Object = choque.collider
	if c == null or not c.has_meta("donos"):
		return -1
	return c.get_meta("donos").get(c.shape_find_owner(choque.shape), -1)


func sumir_arvore(id: int) -> void:
	if not arv_ref.has(id):
		cortadas[id] = true
		return
	var ref: Array = arv_ref[id]
	var zero := Transform3D(Basis().scaled(Vector3.ONE * 0.0001), Vector3(0, -50, 0))
	ref[0].set_instance_transform(ref[1], zero)
	ref[2].set_instance_transform(ref[3], zero)
	ref[4].shape_owner_set_disabled(ref[5], true)
	cortadas[id] = true
	_toco(id)


func _toco(id: int) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = malhas_glb("tree_stump_01")[0]
	mi.position = arv_pos[id] + Vector3(0, 0.06, 0)
	mi.rotation.y = arv_giro[id]
	mi.scale = Vector3.ONE * arv_esc[id] * 0.62
	mi.visibility_range_end = 45.0
	add_child(mi)


# ---------- capim e samambaias em volta do jogador ----------

func acompanhar(p: Vector3) -> void:
	var c := Vector2i(floori(p.x / CEL), floori(p.z / CEL))
	if c == cel_atual:
		return
	cel_atual = c
	tarefas = tarefas.filter(func(t):
		if not WorkerThreadPool.is_task_completed(t):
			return true
		WorkerThreadPool.wait_for_task_completion(t)
		return false)
	for k in celulas.keys():
		if maxi(absi(k.x - c.x), absi(k.y - c.y)) > 2:
			for no in celulas[k]:
				no.queue_free()
			celulas.erase(k)
	for dz in range(-2, 3):
		for dx in range(-2, 3):
			var k := c + Vector2i(dx, dz)
			if not celulas.has(k):
				celulas[k] = []
				tarefas.append(WorkerThreadPool.add_task(_semear.bind(k, densidade, areas_limpas.duplicate())))


## As tarefas leem o terreno: espera todas antes de a cena ser apagada.
func _exit_tree() -> void:
	for t in tarefas:
		WorkerThreadPool.wait_for_task_completion(t)
	tarefas.clear()


## Replanta so as celulas tocadas (canteiro ou construcao nova).
func refazer_em(x: float, z: float) -> void:
	for dx in [-1.3, 1.3]:
		for dz in [-1.3, 1.3]:
			var k := Vector2i(floori((x + dx) / CEL), floori((z + dz) / CEL))
			if celulas.has(k):
				for no in celulas[k]:
					no.queue_free()
				celulas.erase(k)
	cel_atual = Vector2i(9999, 9999)


func refazer_capim() -> void:
	for k in celulas:
		for no in celulas[k]:
			no.queue_free()
	celulas.clear()
	cel_atual = Vector2i(9999, 9999)


func _semear(k: Vector2i, dens: float, limpas: Array) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash(k)
	var capim := PackedFloat32Array()
	var feto := PackedFloat32Array()
	var orig := Vector3(k.x * CEL, 0, k.y * CEL)
	limpas = limpas.filter(func(a): return a.x > orig.x - 4 and a.x < orig.x + CEL + 4 and a.y > orig.z - 4 and a.y < orig.z + CEL + 4)
	for i in int(3000 * dens):
		var x := orig.x + r.randf() * CEL
		var z := orig.z + r.randf() * CEL
		var sorte := r.randf()
		var esc := r.randf_range(0.55, 1.25)
		var giro := r.randf() * TAU
		if absf(x) > 235 or absf(z) > 235:
			continue
		var m := terreno.mascara(x, z)
		if m.g > 0.55 or m.b > 0.6:
			continue
		var limpo := false
		for a in limpas:
			if Vector2(x - a.x, z - a.y).length() < a.z:
				limpo = true
				break
		if limpo:
			continue
		var eh_feto := i % 48 == 0
		if not eh_feto and sorte > m.r * 1.25 - 0.12:
			continue
		if eh_feto and sorte > 0.75 - m.r * 0.5:
			continue
		var s := esc * (1.0 if eh_feto else lerpf(0.45, 1.05, m.r))
		var co := cos(giro) * s
		var se := sin(giro) * s
		var tom := lerpf(0.75, 1.1, fposmod(sorte * 13.0, 1.0))
		var linha := PackedFloat32Array([co, 0, se, x - orig.x, 0, s, 0, terreno.altura(x, z) - 0.03, -se, 0, co, z - orig.z,
			tom * lerpf(1.12, 0.92, m.r), tom, tom * 0.85, 1.0])
		if eh_feto:
			feto.append_array(linha)
		else:
			capim.append_array(linha)
	_plantar_celula.call_deferred(k, orig, capim, feto)


func _plantar_celula(k: Vector2i, orig: Vector3, capim: PackedFloat32Array, feto: PackedFloat32Array) -> void:
	if not celulas.has(k) or not celulas[k].is_empty():
		return
	for par in [[capim, malha_capim], [feto, malha_samambaia]]:
		if par[0].is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = par[1]
		mm.instance_count = par[0].size() / 16
		mm.buffer = par[0]
		var no := MultiMeshInstance3D.new()
		no.multimesh = mm
		no.position = orig
		no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(no)
		celulas[k].append(no)
