class_name Jogador
extends CharacterBody3D

signal aviso(texto: String)
signal mudou
signal oficina(onde: String)
signal conversa(m: Morador)
signal fez(o_que: String)     # para o diario

const FERRAMENTAS := ["Machado", "Picareta", "Enxada", "Regador", "Vara", "Arco"]
const AGACHADO := 1.6

const ANDAR := 3.4
const CORRER := 6.0
const OLHO := 1.65

var terreno: Terreno
var floresta: Floresta
var obra: Construcao
var ciclo: Ciclo
var som: Som
var clima: Clima
var cam := Camera3D.new()
var mao := Node3D.new()
var modelos: Array[Node3D] = []
var ferramenta := 0
var bolsa := Itens.vazia()
var melhorias := {machado = false, picareta = false, regador = false, vara = false, arco = false, botas = false}
var recordes := {}
var amizade := {}        # morador -> pontos
var pedidos := {}        # morador -> ultimo dia em que o pedido foi entregue
var conversas := {}      # morador -> ultimo dia de conversa
var semente := "trigo"
var agua := 10
var disposto_ate := 0.0
var roca: Roca
var pesca: Pesca
var fauna: Fauna
var agachado := false
var puxada := 0.0        # 0..1, quanto o arco esta puxado
var corda: Array[MeshInstance3D] = []
var flecha_mao: MeshInstance3D
var cavernas: Array[Caverna] = []
var fundura := 0.0
var lanterna := OmniLight3D.new()
var construindo := false
var indice := 0
var sens := 0.0022
var ativo := false
var dica := ""
var _golpe := 0.0
var _bob := 0.0
var _passo := 0.0
var _espera_dica := 0.0
var _dormindo := false


func _ready() -> void:
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	add_child(cs)
	collision_layer = 8
	floor_max_angle = deg_to_rad(50)
	floor_snap_length = 0.35
	cam.position.y = OLHO
	cam.fov = 72
	cam.near = 0.05
	cam.far = 420
	add_child(cam)
	cam.cull_mask = 0xFFFFF
	cam.add_child(mao)
	_modelar_ferramentas()
	lanterna.light_color = Color(1.0, 0.84, 0.62)
	lanterna.light_energy = 5.5
	lanterna.omni_range = 24.0
	lanterna.omni_attenuation = 1.1
	lanterna.light_cull_mask = 0xFFFFF & ~8   # a camada 8 (maos) tem luz propria, mais fraca
	var perto := OmniLight3D.new()
	perto.light_color = lanterna.light_color
	perto.light_energy = 0.7
	perto.omni_range = 2.5
	perto.light_cull_mask = 8
	lanterna.add_child(perto)
	lanterna.position = Vector3(-0.35, -0.25, -0.35)
	lanterna.visible = false
	var lm := MeshInstance3D.new()
	lm.mesh = Floresta.malhas_glb("wooden_lantern_01")[0]
	lm.layers = 8
	var vidro := StandardMaterial3D.new()
	vidro.albedo_color = Color(1.0, 0.75, 0.4, 0.18)
	vidro.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	vidro.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in lm.mesh.get_surface_count():
		var ms := lm.mesh.surface_get_material(i)
		if ms is BaseMaterial3D and ms.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or i == 1:
			lm.set_surface_override_material(i, vidro)
	lm.scale = Vector3.ONE * 0.55
	lm.position = Vector3(-0.1, -0.22, -0.3)
	lm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lanterna.add_child(lm)
	cam.add_child(lanterna)
	_pose(0.0)
	usar(0)


func _peca(mesh: Mesh, giro: Vector3, esc := 1.0, pos := Vector3.ZERO) -> Node3D:
	var no := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.rotation_degrees = giro
	mi.scale = Vector3.ONE * esc
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := mesh.surface_get_material(0)
	if m is StandardMaterial3D and mesh.get_surface_count() == 1:
		m = m.duplicate()
		m.metallic = 0.0   # sem reflexos na cena, metal ficaria preto
		m.metallic_texture = null
		mi.material_override = m
	no.add_child(mi)
	mao.add_child(no)
	modelos.append(no)
	return no


func _modelar_ferramentas() -> void:
	var madeira := Plantas.casca("tabuas")
	madeira.albedo_color = Color(1.0, 0.8, 0.6)
	var ferro := StandardMaterial3D.new()
	ferro.albedo_color = Color(0.2, 0.2, 0.21)
	ferro.roughness = 0.6
	_peca(Floresta.malhas_glb("wooden_axe_02")[0], Vector3(0, 180, 0))
	_peca(Floresta.malhas_glb("picke_dirty_01")[0], Vector3(0, 90, 0), 0.75, Vector3(0, -0.05, 0))
	var cabo := Malha.new()
	cabo.tubo([Vector3(0, -0.6, 0), Vector3(0, 0.45, 0)], [0.019, 0.016], 8, 0.2, 1.0, true)
	var lam := Malha.new()
	lam.caixa(Vector3(0.17, 0.02, 0.16), Transform3D(Basis(Vector3.RIGHT, 0.35), Vector3(0, 0.42, -0.1)), 1.5)
	lam.tubo([Vector3(0, 0.36, 0), Vector3(0, 0.47, 0)], [0.026, 0.026], 8, 0.2, 1.0, true)
	_peca(lam.pronta(ferro, cabo.pronta(madeira)), Vector3.ZERO)
	_peca(Floresta.malhas_glb("watering_can_metal_01")[0], Vector3(0, 180, 0), 1.25, Vector3(0, -0.02, 0.05))
	var vara := Malha.new()
	vara.tubo([Vector3(0, -0.45, 0.1), Vector3(0, 0.1, 0), Vector3(0, 1.0, -0.25), Vector3(0, 1.7, -0.6)], [0.018, 0.014, 0.008, 0.003], 7, 0.2, 1.0, true)
	var punho := Malha.new()
	punho.tubo([Vector3(0, -0.4, 0.09), Vector3(0, -0.12, 0.04)], [0.024, 0.022], 8, 1.0, 2.0, true)
	punho.tubo([Vector3(-0.045, -0.05, 0.075), Vector3(0.045, -0.05, 0.075)], [0.035, 0.035], 10, 1.0, 2.0, true)
	var no := _peca(punho.pronta(ferro, vara.pronta(madeira)), Vector3.ZERO)
	var ponta := Marker3D.new()
	ponta.name = "Ponta"
	ponta.position = Vector3(0, 1.7, -0.6)
	no.add_child(ponta)
	_modelar_arco(madeira)


func _modelar_arco(madeira: Material) -> void:
	var m := Malha.new()
	var pts := []
	var raios := []
	for i in 17:
		var s := i / 8.0 - 1.0
		# recurvo: as pontas voltam para a frente
		pts.append(Vector3(0, s * 0.62, 0.17 * s * s - 0.09 * pow(absf(s), 6.0) - 0.04))
		raios.append(lerpf(0.017, 0.007, absf(s)))
	m.tubo(pts, raios, 8, 0.15, 1.0, true)
	var couro := StandardMaterial3D.new()
	couro.albedo_color = Color(0.26, 0.17, 0.11)
	couro.roughness = 0.8
	var g := Malha.new()
	g.tubo([Vector3(0, -0.07, -0.04), Vector3(0, 0.07, -0.04)], [0.023, 0.023], 10, 1, 1, true)
	var no := _peca(g.pronta(couro, m.pronta(madeira)), Vector3.ZERO)
	var fio := CylinderMesh.new()
	fio.top_radius = 0.0011
	fio.bottom_radius = 0.0011
	fio.height = 1.0
	fio.radial_segments = 4
	fio.rings = 1
	var claro := StandardMaterial3D.new()
	claro.albedo_color = Color(0.3, 0.27, 0.22)
	fio.material = claro
	for i in 2:
		var c := MeshInstance3D.new()
		c.mesh = fio
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		no.add_child(c)
		corda.append(c)
	flecha_mao = MeshInstance3D.new()
	flecha_mao.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	no.add_child(flecha_mao)
	_armar()


## Corda e flecha acompanham a puxada.
func _armar() -> void:
	var meio := Vector3(0, 0, 0.04 + puxada * 0.2)
	for i in 2:
		var p := Vector3(0, 0.62 if i == 0 else -0.62, 0.04)
		var d := meio - p
		corda[i].transform = Transform3D(Basis(Quaternion(Vector3.UP, d.normalized())) * Basis.from_scale(Vector3(1, d.length(), 1)), (p + meio) * 0.5)
	flecha_mao.position = meio + Vector3(0.018, 0, -0.36)
	flecha_mao.visible = bolsa.flecha > 0


## Chamado a cada passo com o botao segurado ou nao; soltar atira.
func puxar(segura: bool, dt: float) -> void:
	if segura and bolsa.flecha > 0 and _golpe <= 0.0:
		puxada = minf(1.0, puxada + dt / ((0.65 if melhorias.arco else 1.0) * (0.85 if disposto() else 1.0)))
	elif puxada > 0.0:
		if puxada > 0.3 and not segura:
			atirar()
		else:
			puxada = 0.0
	else:
		return
	cam.fov = 72.0 - 14.0 * smoothstep(0.2, 1.0, puxada)
	_pose(0.0)
	_armar()


func atirar() -> void:
	var fora := [get_rid()]
	if fundura > 0.0:
		fora.append(terreno.corpo_chao.get_rid())
	var dir := -cam.global_basis.z
	# sai da altura do olho, um dedo abaixo, para acertar onde a mira aponta
	fauna.atirar(cam.global_position + dir * 0.4 - cam.global_basis.y * 0.03, dir, puxada * (1.0 if melhorias.arco else 0.88), fora)
	bolsa.flecha -= 1
	puxada = 0.0
	_golpe = 0.45
	som.tocar("arco", -6)
	mudou.emit()


## Distancia em metros a que um animal ouve o jogador.
func barulho() -> float:
	var v := Vector2(velocity.x, velocity.z).length()
	var b := 2.5
	if v > 0.4:
		b = 6.0 if agachado else (17.0 if v < 4.6 else 36.0)
	return b * (0.6 if melhorias.botas else 1.0) * (1.0 - 0.4 * clima.chuva if clima else 1.0)   # a chuva abafa


func parado() -> bool:
	return Vector2(velocity.x, velocity.z).length() < 0.4


func levar_investida(d: Vector3) -> void:
	velocity = d * 9.0 + Vector3(0, 3.6, 0)
	disposto_ate = minf(disposto_ate, ciclo.total())
	som.tocar("baque", -4, 1.4)
	aviso.emit("O javali te derrubou!")
	var t := create_tween()
	t.tween_property(cam, "rotation:z", 0.35, 0.12)
	t.tween_property(cam, "rotation:z", 0.0, 0.7).set_ease(Tween.EASE_OUT)


func ponta_vara() -> Node3D:
	return modelos[4].get_node("Ponta")


func usar(i: int) -> void:
	ferramenta = posmod(i, FERRAMENTAS.size())
	for k in modelos.size():
		modelos[k].visible = k == ferramenta
	puxada = 0.0
	cam.fov = 72
	if ferramenta == 5:
		_armar()
	if pesca and ferramenta != 4:
		pesca.recolher()
	_pose(0.0)
	mudou.emit()


func _pose(g: float) -> void:
	# g: 0 = repouso, 1 = impacto
	match ferramenta:
		3:
			mao.position = Vector3(0.3, -0.34, -0.6).lerp(Vector3(0.12, -0.24, -0.7), g)
			mao.rotation_degrees = Vector3(0, 12, 0).lerp(Vector3(-38, 12, 8), g)
		4:
			mao.position = Vector3(0.3, -0.32, -0.55)
			mao.rotation_degrees = Vector3(-22, 6, -4)
		5:
			# em repouso o arco fica inclinado de lado; puxado, vem para a mira
			mao.position = Vector3(0.3, -0.3, -0.62).lerp(Vector3(0.075, -0.085, -0.66), smoothstep(0.0, 0.7, puxada))
			mao.rotation_degrees = Vector3(0, 8, -28).lerp(Vector3(0, 2, -32), smoothstep(0.0, 0.7, puxada))
		_:
			mao.position = Vector3(0.4, -0.38, -0.66).lerp(Vector3(0.08, -0.16, -0.78), g)
			mao.rotation_degrees = Vector3(-8, 12, -8).lerp(Vector3(-78, 28, 22), g)


func _unhandled_input(e: InputEvent) -> void:
	if not ativo:
		return
	if e is InputEventMouseMotion:
		rotation.y -= e.relative.x * sens
		cam.rotation.x = clampf(cam.rotation.x - e.relative.y * sens, -1.5, 1.5)
	elif e is InputEventMouseButton and e.pressed:
		match e.button_index:
			MOUSE_BUTTON_LEFT:
				if construindo:
					construir()
				elif ferramenta == 4:
					pesca.clicar(cam.global_position, -cam.global_basis.z)
				elif ferramenta != 5:
					golpear()
			MOUSE_BUTTON_WHEEL_UP: _trocar(-1)
			MOUSE_BUTTON_WHEEL_DOWN: _trocar(1)
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_B: modo_obra(not construindo)
			KEY_E: interagir()
			KEY_R:
				obra.giro += deg_to_rad(90.0 if obra.encaixado else 15.0)
			KEY_G:
				obra.encaixar = not obra.encaixar
				aviso.emit("Encaixe ligado" if obra.encaixar else "Encaixe desligado: posição livre")
			KEY_X: demolir()
			KEY_F: lanterna.visible = not lanterna.visible
			KEY_Q: trocar_semente()
			KEY_C: comer()
			_:
				if construindo and e.physical_keycode >= KEY_0 and e.physical_keycode <= KEY_9:
					indice = (e.physical_keycode - KEY_1 + 10) % 10
					_trocar(0)
				elif e.physical_keycode >= KEY_1 and e.physical_keycode <= KEY_6:
					usar(e.physical_keycode - KEY_1)


func modo_obra(liga: bool) -> void:
	construindo = liga
	mao.visible = not liga
	pesca.recolher()
	obra.escolher(Construcao.ORDEM[indice] if liga else "")
	mudou.emit()


func _trocar(d: int) -> void:
	if construindo:
		for i in Construcao.ORDEM.size():
			indice = posmod(indice + d, Construcao.ORDEM.size())
			if d == 0 or liberada(Construcao.ORDEM[indice]):
				break
		obra.escolher(Construcao.ORDEM[indice])
		mudou.emit()
	elif pesca.fase != "briga":
		usar(ferramenta + d)


func raio(alcance: float, mascara := 1) -> Dictionary:
	var de := cam.global_position
	var fora := [get_rid()]
	if fundura > 0.0:
		fora.append(terreno.corpo_chao.get_rid())
	var q := PhysicsRayQueryParameters3D.create(de, de - cam.global_basis.z * alcance, mascara, fora)
	return get_world_3d().direct_space_state.intersect_ray(q)


func golpear() -> void:
	if _golpe > 0.0:
		return
	_golpe = 0.55
	var t := create_tween()
	if disposto():
		_golpe = 0.4
		t.set_speed_scale(1.38)
	t.tween_method(_pose, 0.0, -0.25, 0.14)
	t.tween_method(_pose, -0.25, 1.0, 0.1).set_ease(Tween.EASE_IN)
	t.tween_callback(_impacto)
	t.tween_method(_pose, 1.0, 0.0, 0.28).set_ease(Tween.EASE_OUT)


## Soma da amizade em todas as vilas: libera moveis novos.
func afeto() -> int:
	var n := 0
	for k in amizade:
		n += int(amizade[k])
	return n


func liberada(t: String) -> bool:
	return afeto() >= Construcao.PECAS[t].get("libera", 0)


func aproximar(quem: String, pontos: int) -> void:
	var tinha := Construcao.ORDEM.filter(liberada)
	amizade[quem] = int(amizade.get(quem, 0)) + pontos
	for t in Construcao.ORDEM:
		if liberada(t) and not t in tinha:
			aviso.emit("Peça nova na construção: " + Construcao.PECAS[t].nome)
	mudou.emit()


## Primeira conversa do dia aproxima um pouco.
func cumprimentar(quem: String) -> void:
	if int(conversas.get(quem, 0)) != ciclo.dia:
		conversas[quem] = ciclo.dia
		aproximar(quem, 1)


func tirar(item: String, qtd: int) -> bool:
	if quanto(item) < qtd:
		return false
	for e in (Itens.PEIXES.keys() if item == "peixe" else [item]):
		var n := mini(qtd, bolsa[e])
		bolsa[e] -= n
		qtd -= n
	return true


func comprar(item: String, qtd := 1) -> bool:
	if not tirar("moeda", Gente.PRECO[item] * qtd):
		return false
	bolsa[item] += qtd
	som.tocar("moeda", -12)
	mudou.emit()
	return true


func vender(item: String, qtd := 1) -> bool:
	if not tirar(item, qtd):
		return false
	bolsa.moeda += Gente.venda(item) * qtd
	som.tocar("moeda", -10)
	mudou.emit()
	return true


func pedido_de(quem: String) -> Dictionary:
	return {} if int(pedidos.get(quem, 0)) == ciclo.dia else Gente.pedido(quem, ciclo.dia, ciclo.estacao())


func entregar(quem: String) -> bool:
	var p := pedido_de(quem)
	if p.is_empty() or not tirar(p.item, p.qtd):
		return false
	bolsa.moeda += p.paga
	pedidos[quem] = ciclo.dia
	som.tocar("moeda", -8)
	fez.emit("pedido")
	aviso.emit("+%d moedas" % p.paga)
	aproximar(quem, 3)
	return true


func disposto() -> bool:
	return ciclo.total() < disposto_ate


func _impacto() -> void:
	var c := raio(3.0)
	if ferramenta == 3:
		_regar(c)
		return
	if c.is_empty():
		return
	var id := floresta.arvore_do_choque(c)
	if id >= 0:
		if ferramenta != 0:
			aviso.emit("Árvore se corta com o machado (1)")
			return
		som.tocar("machado", -6)
		_lascas(c.position, c.normal, Color(0.62, 0.45, 0.28))
		if floresta.arv_vida[id] <= 0:
			return
		floresta.arv_vida[id] = maxi(0, floresta.arv_vida[id] - (3 if melhorias.machado else 1))
		if floresta.arv_vida[id] == 0:
			_derrubar(id)
	elif c.collider.has_meta("pedra") or c.collider.has_meta("minerio"):
		if ferramenta != 1:
			aviso.emit("Pedra se quebra com a picareta (2)")
			return
		som.tocar("pedra", -8)
		_lascas(c.position, c.normal, Color(0.5, 0.5, 0.47))
		_quebrar(c.collider, 2 if melhorias.picareta else 1)
	elif ferramenta == 2:
		var motivo := roca.arar(c.position) if c.collider == terreno.corpo_chao else "Só dá para arar a terra"
		if motivo == "":
			som.tocar("passo_terra", -4, 0.65)
			_lascas(c.position, c.normal, Color(0.25, 0.17, 0.1))
		else:
			aviso.emit(motivo)


func _quebrar(corpo: Object, dano: int) -> void:
	if corpo.has_meta("minerio"):
		var par: Array = corpo.get_meta("minerio")
		var v: Dictionary = par[0].veios[par[1]]
		v.vida -= dano
		if v.vida <= 0:
			ganhar(v.tipo, Caverna.TIPOS[v.tipo].rende)
			ganhar("pedra", 1)
			aviso.emit("+%d %s" % [Caverna.TIPOS[v.tipo].rende, Itens.NOMES[v.tipo].to_lower()])
			par[0].esgotar(par[1], ciclo.total() + Caverna.HORAS_VOLTA)
		return
	var pid: int = corpo.get_meta("pedra")
	if not floresta.pedras.has(pid):
		return
	var p: Dictionary = floresta.pedras[pid]
	p.vida -= dano
	if p.vida <= 0:
		ganhar("pedra", p.rende)
		p.no.queue_free()
		floresta.pedras.erase(pid)
		floresta.quebradas[pid] = true


func _regar(c: Dictionary) -> void:
	var dir := -cam.global_basis.z
	if dir.y < -0.05:
		var p := cam.global_position + dir * ((Terreno.NIVEL_AGUA - cam.global_position.y) / dir.y)
		var antes_do_chao: bool = c.is_empty() or c.position.y < Terreno.NIVEL_AGUA
		if antes_do_chao and p.distance_to(cam.global_position) < 4.5 and pesca.eh_agua_rasa(p):
			agua = 10
			som.tocar("splash", -8)
			aviso.emit("Regador cheio")
			mudou.emit()
			return
	if c.is_empty():
		return
	var k := Roca.chave(c.position)
	var alvos := [k]
	if melhorias.regador:
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				if dx or dz:
					alvos.append(k + Vector2i(dx, dz))
	var tem_canteiro := alvos.any(func(q): return roca.canteiros.has(q))
	if not tem_canteiro:
		aviso.emit("Regue um canteiro arado, ou encha o regador no lago")
	elif agua <= 0:
		aviso.emit("Regador vazio: encha no lago")
	else:
		agua -= 1
		for q in alvos:
			roca.regar(q)
		som.tocar("regar", -14)
		_lascas(c.position + Vector3(0, 0.3, 0), Vector3.UP, Color(0.6, 0.72, 0.8))
		mudou.emit()


func trocar_semente() -> void:
	var l := Itens.CULTURAS.keys()
	for i in l.size():
		semente = l[(l.find(semente) + 1) % l.size()]
		if bolsa["s_" + semente] > 0:
			break
	aviso.emit("%s (%d)" % [Itens.NOMES["s_" + semente], bolsa["s_" + semente]])
	mudou.emit()


func comer() -> void:
	for k in Itens.COMIDA:
		if bolsa[k] > 0:
			bolsa[k] -= 1
			disposto_ate = maxf(disposto_ate, ciclo.total()) + Itens.COMIDA[k]
			aviso.emit("%s: disposição por %d horas" % [Itens.NOMES[k], roundi(disposto_ate - ciclo.total())])
			mudou.emit()
			return
	aviso.emit("Nada para comer: cozinhe em uma fogueira")


## Quantidade de um item; "peixe" soma todas as especies.
func quanto(item: String) -> int:
	if item != "peixe":
		return bolsa[item]
	var n := 0
	for e in Itens.PEIXES:
		n += bolsa[e]
	return n


func pode_fazer(r: Dictionary) -> bool:
	if r.has("melhora") and melhorias[r.melhora]:
		return false
	return r.custo.keys().all(func(k): return quanto(k) >= r.custo[k])


func fazer(r: Dictionary) -> void:
	if not pode_fazer(r):
		return
	for k in r.custo:
		var falta: int = r.custo[k]
		for e in (Itens.PEIXES.keys() if k == "peixe" else [k]):
			var tira := mini(falta, bolsa[e])
			bolsa[e] -= tira
			falta -= tira
	if r.has("melhora"):
		melhorias[r.melhora] = true
		pesca.reforcada = melhorias.vara
	else:
		bolsa[r.da] += r.get("qtd", 1)
	if r.onde == "fornalha":
		som.tocar("ferro", -9)
	else:
		som.tocar("pegar", -8)
	if r.get("da", "") == "barra":
		fez.emit("barra")
	elif r.get("da", "").begins_with("ensopado"):
		fez.emit("ensopado")
	aviso.emit(r.nome)
	mudou.emit()


func pescou(especie: String, cm: int) -> void:
	bolsa[especie] += 1
	var novo: bool = cm > int(recordes.get(especie, 0))
	if novo:
		recordes[especie] = cm
	aviso.emit("%s de %d cm%s" % [Itens.NOMES[especie], cm, ", seu maior!" if novo else ""])
	var t := MeshInstance3D.new()
	t.mesh = Pesca.modelo(especie)
	t.scale = Vector3.ONE * clampf(cm / 100.0, 0.25, 0.7)
	t.position = Vector3(-0.05, -0.12, -0.85)
	t.rotation = Vector3(0.15, 0.25, 0.3)
	t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cam.add_child(t)
	var tw := t.create_tween()
	tw.tween_property(t, "rotation:y", 0.7, 2.3)
	tw.tween_callback(t.queue_free)
	mudou.emit()


func _derrubar(id: int) -> void:
	floresta.sumir_arvore(id)
	var arv := MeshInstance3D.new()
	arv.mesh = floresta.modelos[floresta.arv_var[id]]
	floresta.add_child(arv)
	var ini := floresta.transf(id)
	ini.origin.y += 0.35
	arv.transform = ini
	# cai para longe de quem corta
	var d := floresta.arv_pos[id] - global_position
	d.y = 0
	var eixo := Vector3.UP.cross(d.normalized())
	# na gravacao o tronco bate no chao em 1,1 s; aqui a queda leva 2,1 s
	get_tree().create_timer(1.0).timeout.connect(som.tocar.bind("queda", -3))
	var t := floresta.create_tween()
	t.tween_method(func(f: float): arv.transform = Transform3D(Basis(eixo, deg_to_rad(86) * f) * ini.basis, ini.origin), 0.0, 1.0, 2.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_callback(func():
		som.tocar("baque", -5)
		ganhar("madeira", roundi(8 * floresta.arv_esc[id])))
	t.tween_interval(1.6)
	t.tween_property(arv, "position:y", ini.origin.y - 2.5, 1.2)
	t.tween_callback(arv.queue_free)


func _lascas(p: Vector3, n: Vector3, cor: Color) -> void:
	var c := CPUParticles3D.new()
	c.one_shot = true
	c.explosiveness = 1.0
	c.amount = 12
	c.lifetime = 0.7
	c.direction = n
	c.spread = 45
	c.initial_velocity_min = 1.2
	c.initial_velocity_max = 3.2
	var b := BoxMesh.new()
	b.size = Vector3(0.05, 0.012, 0.03)
	var m := StandardMaterial3D.new()
	m.albedo_color = cor
	b.material = m
	c.mesh = b
	get_parent().add_child(c)
	c.global_position = p
	c.emitting = true
	c.finished.connect(c.queue_free)


func ganhar(q: String, n: int) -> void:
	bolsa[q] += n
	aviso.emit("+%d %s" % [n, Itens.NOMES[q].to_lower()])
	mudou.emit()


func tem(t: String) -> bool:
	var p: Dictionary = Construcao.PECAS[t]
	return bolsa.madeira >= p.madeira and bolsa.pedra >= p.pedra


func construir() -> void:
	var t := obra.tipo
	if obra.colocar():
		bolsa.madeira -= Construcao.PECAS[t].madeira
		bolsa.pedra -= Construcao.PECAS[t].pedra
		som.tocar("construir", -6)
		mudou.emit()
	elif not tem(t):
		aviso.emit("Falta material")
	elif obra.encaixar and Construcao.PECAS[t].cat in ["parede", "telhado", "piso"]:
		aviso.emit("Mire perto de uma peça para encaixar, ou aperte G")
	else:
		aviso.emit("Não cabe aqui")


func demolir() -> void:
	var p := obra.peca_de(raio(6.0, 4).get("collider"))
	if p:
		var v := obra.demolir(p)
		for q in v:
			bolsa[q] += v[q]
		aviso.emit("Material devolvido")
		som.tocar("construir", -8, 0.8)
		mudou.emit()


func _alvo() -> Array:
	var c := raio(3.0)
	if c and c.collider.has_meta("morador"):
		var mo: Morador = c.collider.get_meta("morador")
		return ["morador", mo, "Falar com " + mo.ficha.nome]
	if c and c.collider.has_meta("porta_vila"):
		var pv: Array = c.collider.get_meta("porta_vila")
		return ["porta_vila", pv, "Fechar" if pv[0].casas[pv[1]].aberta else "Abrir"]
	var p := obra.peca_de(c.get("collider"))
	if p:
		var t: String = p.get_meta("tipo")
		if t == "porta":
			return ["porta", p, "Fechar" if p.get_meta("aberta", false) else "Abrir"]
		if t == "cama":
			return ["cama", p, "Dormir até de manhã"]
		if t == "fogueira":
			return ["oficina", t, "Cozinhar"]
		if t == "fornalha":
			return ["oficina", t, "Forjar"]
	if c and c.collider == terreno.corpo_chao:
		var k := Roca.chave(c.position)
		if roca.canteiros.has(k):
			if roca.madura(k):
				return ["colher", k, "Colher " + Itens.NOMES[roca.canteiros[k].planta].to_lower()]
			if roca.canteiros[k].planta != "":
				return ["info", k, roca.estado(k, ciclo.estacao())]
			if bolsa["s_" + semente] > 0:
				return ["plantar", k, "Plantar %s (%d)   Q trocar" % [Itens.NOMES[semente].to_lower(), bolsa["s_" + semente]]]
			return ["info", k, "Sem essa semente   Q trocar"]
	var ab := fauna.abatido_perto(c.position if c else global_position - global_basis.z * 1.5)
	if ab:
		return ["abatido", ab, "Recolher " + ab.info.nome.to_lower()]
	var ponto: Vector3 = c.position if c else global_position - global_basis.z * 0.8
	var id := floresta.solto_perto(ponto, 0.9)
	if id >= 0:
		var ts: String = floresta.soltos[id].tipo
		return ["solto", id, "Pegar " + ({pedra = "pedra", madeira = "graveto"}.get(ts, Itens.NOMES.get(ts.trim_prefix("muda:"), "").to_lower() + " silvestre"))]
	var fl := fauna.flecha_perto(ponto)
	if fl:
		return ["flecha", fl, "Pegar flecha"]
	var ra := fauna.rastro_perto(ponto)
	if ra:
		return ["info", null, ra]
	return []


func interagir() -> void:
	var a := _alvo()
	if a.is_empty() or _dormindo:
		return
	match a[0]:
		"porta": obra.porta(a[1])
		"porta_vila": a[1][0].porta(a[1][1], not a[1][0].casas[a[1][1]].aberta, 25.0)
		"morador": conversa.emit(a[1])
		"solto":
			som.tocar("pegar", -14)
			var tipo := floresta.pegar(a[1])
			if tipo.begins_with("muda:"):
				var esp := tipo.trim_prefix("muda:")
				bolsa[esp] += 1
				ganhar("s_" + esp, 3)
			else:
				ganhar(tipo, 1)
		"oficina": oficina.emit(a[1])
		"flecha":
			fauna.pegar_flecha(a[1])
			som.tocar("pegar", -14)
			ganhar("flecha", 1)
		"abatido":
			var g := fauna.recolher(a[1])
			fez.emit("caca")
			var texto := []
			for q in g:
				bolsa[q] += g[q]
				texto.append("+%d %s" % [g[q], Itens.NOMES[q].to_lower()])
			som.tocar("pegar", -8, 0.7)
			aviso.emit("   ".join(texto))
			mudou.emit()
		"plantar":
			bolsa["s_" + semente] -= 1
			roca.plantar(a[1], semente)
			som.tocar("pegar", -14, 0.7)
			if not ciclo.estacao() in Itens.CULTURAS[semente].epoca:
				aviso.emit("%s só cresce em outra estação" % Itens.NOMES[semente])
			mudou.emit()
		"colher":
			var v := roca.colher(a[1])
			fez.emit("colheita")
			bolsa["s_" + v[0]] += v[2]
			som.tocar("pegar", -10)
			ganhar(v[0], v[1])
		"cama":
			_dormindo = true
			aviso.emit("Dormindo…")
			var ate := 7.0
			var falta := fposmod(ate - ciclo.hora, 24.0)
			var t := create_tween()
			t.tween_method(func(h: float):
				var antes := ciclo.hora
				ciclo.hora = fposmod(h, 24.0)
				if ciclo.hora < antes:
					ciclo.dia += 1
				ciclo.aplicar(), ciclo.hora, ciclo.hora + falta, 2.5)
			t.tween_callback(func(): _dormindo = false)
	_espera_dica = 0.0


func _physics_process(dt: float) -> void:
	_golpe = maxf(0.0, _golpe - dt)
	_ver_caverna()
	var dir := Vector2.ZERO
	if ativo and not _dormindo:
		dir = Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
			float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))).normalized()
	agachado = ativo and Input.is_physical_key_pressed(KEY_CTRL)
	if ferramenta == 5 and not construindo:
		puxar(ativo and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT), dt)
	var na_agua := global_position.y < Terreno.NIVEL_AGUA - 1.05
	var vel := CORRER if Input.is_physical_key_pressed(KEY_SHIFT) and not na_agua else ANDAR
	if agachado or puxada > 0.0:
		vel = AGACHADO if agachado else 2.2
	if disposto():
		vel *= 1.18
	if na_agua:
		vel = 2.0
	var alvo := (global_basis * Vector3(dir.x, 0, dir.y)) * vel
	var k := 1.0 - exp(-(10.0 if is_on_floor() else 2.5) * dt)
	velocity.x = lerpf(velocity.x, alvo.x, k)
	velocity.z = lerpf(velocity.z, alvo.z, k)
	if na_agua:
		velocity.y = lerpf(velocity.y, clampf((Terreno.NIVEL_AGUA - 1.25 - global_position.y) * 3.0, -1.0, 1.6), 0.1)
	else:
		velocity.y -= 14.0 * dt
		if ativo and is_on_floor() and Input.is_physical_key_pressed(KEY_SPACE):
			velocity.y = 4.9
	move_and_slide()
	position.x = clampf(position.x, -232, 232)
	position.z = clampf(position.z, -232, 232)
	var chao := terreno.altura(position.x, position.z)
	if fundura <= 0.0 and position.y < chao - 1.0:
		position.y = chao + 0.1
	var v := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and v > 0.5:
		_bob += v * dt * 2.1
		_passo += v * dt
		if _passo > (2.1 if v > 4.5 else 1.6):
			_passo = 0.0
			_pisar(v)
	cam.position.y = lerpf(cam.position.y, (0.95 if agachado else OLHO) + sin(_bob * 2.0) * 0.028 * minf(v / ANDAR, 1.0), 0.25)
	cam.position.x = lerpf(cam.position.x, sin(_bob) * 0.02 * minf(v / ANDAR, 1.0), 0.25)
	if construindo:
		mirar_obra()
	_espera_dica -= dt
	if _espera_dica < 0.0:
		_espera_dica = 0.15
		var a := _alvo() if not construindo else []
		dica = "" if a.is_empty() else ("" if a[0] == "info" else "E   ") + a[2]


func mirar_obra() -> void:
	var c := raio(7.0)
	var ponto: Vector3 = c.position if c else cam.global_position - cam.global_basis.z * 4.5
	obra.mirar(ponto, rotation.y, tem(obra.tipo), global_position)


func _ver_caverna() -> void:
	var f := 0.0
	for c in cavernas:
		f = maxf(f, c.fundura(global_position))
	if (f > 0.0) != (fundura > 0.0):
		if f > 0.0:
			add_collision_exception_with(terreno.corpo_chao)
			if not lanterna.visible:
				aviso.emit("F acende a lanterna")
		else:
			remove_collision_exception_with(terreno.corpo_chao)
	fundura = f
	# dentro da caverna o sol nao alcanca as maos
	var camada := 8 if f > 0.35 or lanterna.visible else 1
	if mao.get_meta("camada", 1) != camada:
		mao.set_meta("camada", camada)
		for no in mao.find_children("*", "MeshInstance3D", true, false):
			no.layers = camada


## O som do passo segue o que esta embaixo do pe.
func _pisar(v: float) -> void:
	var db := (-19.0 if v < 4.5 else -14.0) - (9.0 if agachado else 0.0)
	som.tocar(chao_do_pe(), db)


func chao_do_pe() -> String:
	if fundura > 0.0:
		return "passo_pedra"
	if position.y < Terreno.NIVEL_AGUA - 0.08:
		return "splash"
	var q := PhysicsRayQueryParameters3D.create(position + Vector3(0, 0.4, 0), position - Vector3(0, 0.5, 0), 1, [get_rid()])
	var c := get_world_3d().direct_space_state.intersect_ray(q)
	if c and c.collider != terreno.corpo_chao:
		return "passo_pedra" if c.collider.has_meta("pedra") else "passo_madeira"
	return "passo_neve" if ciclo.estacao() == 3 and ciclo.dia % Ciclo.DIAS_ESTACAO != 1 else "passo_terra"
