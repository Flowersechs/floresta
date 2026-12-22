class_name Fauna
extends Node3D
## Animais do mapa: onde vivem, o que percebem do jogador, rastros e flechas.

signal aviso(texto: String)
signal investida(direcao: Vector3)

const METAS := {cervo = 3, cerva = 7, javali = 6, coelho = 16}
const MAX_RASTROS := 2600
const TAM_RASTRO := {cervo = 0.075, cerva = 0.065, javali = 0.07, coelho = 0.13}
const TIPO_RASTRO := {cervo = 0.0, cerva = 0.0, javali = 0.33, coelho = 0.66}
const RUMOS := ["norte", "nordeste", "leste", "sudeste", "sul", "sudoeste", "oeste", "noroeste"]
const GRAV := 9.8

var terreno: Terreno
var floresta: Floresta
var obra: Construcao
var ciclo: Ciclo
var som: Som
var jogador: Node3D
var vilas := []              # [x, z] de cada vila: animais nao entram
var bichos: Array[Bicho] = []
var troncos := {}            # celula de 4 m -> ids de arvore
var rochas := {}             # mesma grade -> [id, x, z, raio] das pedras que passam do joelho
var r := RandomNumberGenerator.new()
var dia_visto := 0
var mm := MultiMesh.new()
var ras_pos := PackedVector3Array()
var ras := []                # {b: especie, rumo, hora, sangue}
var prox := 0
var voando := []             # {no, vel, dano, idade, fora}
var no_chao: Array[Node3D] = []
var malha_flecha: ArrayMesh
var _quadro := 0


func preparar(salvo: Variant) -> void:
	r.randomize()
	for id in floresta.arv_ref:
		var k := Vector2i(floori(floresta.arv_pos[id].x / 4.0), floori(floresta.arv_pos[id].z / 4.0))
		if not troncos.has(k):
			troncos[k] = PackedInt32Array()
		troncos[k].append(id)
	for id in floresta.pedras:
		var corpo: Node3D = floresta.pedras[id].no
		var mi: MeshInstance3D = corpo.get_child(0)
		var cx: AABB = corpo.transform * mi.transform * mi.mesh.get_aabb()
		if cx.end.y - terreno.altura(corpo.position.x, corpo.position.z) < 0.3:
			continue
		var c := cx.get_center()
		var raio := maxf(cx.size.x, cx.size.z) * 0.5 + 0.35
		for z in range(floori((c.z - raio) / 4.0), floori((c.z + raio) / 4.0) + 1):
			for x in range(floori((c.x - raio) / 4.0), floori((c.x + raio) / 4.0) + 1):
				if not rochas.has(Vector2i(x, z)):
					rochas[Vector2i(x, z)] = []
				rochas[Vector2i(x, z)].append([id, c.x, c.z, raio])
	_modelar_flecha()
	var quad := QuadMesh.new()
	quad.orientation = PlaneMesh.FACE_Y
	quad.size = Vector2(2, 2)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/pegada.gdshader")
	quad.material = mat
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = quad
	mm.instance_count = MAX_RASTROS
	mm.visible_instance_count = 0
	mm.custom_aabb = AABB(Vector3(-256, -40, -256), Vector3(512, 120, 512))
	var no := MultiMeshInstance3D.new()
	no.multimesh = mm
	no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(no)
	dia_visto = ciclo.dia
	if salvo is Dictionary:
		for b in salvo.lista:
			var onde := Vector3(b[1], 0, b[2])
			_nascer(b[0], _lugar(onde, 28.0, 65.0) if na_vila(onde) else onde, int(b[3]))
		dia_visto = int(salvo.dia)
	else:
		_povoar()
	for b in bichos:
		_rastro_antigo(b)


## Grupos: cervos em bandos com um macho, javalis de tres em tres, coelhos espalhados.
func _povoar() -> void:
	for g in 3:
		var c := _lugar(Vector3.ZERO, 55.0, 190.0)
		for e in ["cervo", "cerva", "cerva"] + (["cerva"] if g == 0 else []):
			_nascer(e, _lugar(c, 2.0, 9.0), g)
	for g in 2:
		var c := _lugar(Vector3.ZERO, 70.0, 190.0)
		for i in 3:
			_nascer("javali", _lugar(c, 2.0, 7.0), 10 + g)
	for i in METAS.coelho:
		_nascer("coelho", _lugar(Vector3.ZERO, 22.0, 80.0 if i < 6 else 200.0), 100 + i)


func _lugar(centro: Vector3, de: float, ate: float) -> Vector3:
	var p := centro
	for i in 60:
		var a := r.randf() * TAU
		p = centro + Vector3(cos(a), 0, sin(a)) * r.randf_range(de, ate)
		if livre(p):
			return p
	return p


func _nascer(e: String, p: Vector3, grupo: int) -> Bicho:
	var b := Bicho.new()
	b.montar(e)
	b.grupo = grupo
	b.rumo = r.randf() * TAU
	b.espera = r.randf_range(2.0, 12.0)
	p.y = terreno.altura(p.x, p.z)
	b.position = p
	b.rotation.y = b.rumo
	add_child(b)
	bichos.append(b)
	return b


## Da para um animal pisar aqui?
func livre(p: Vector3) -> bool:
	if absf(p.x) > 228 or absf(p.z) > 228 or terreno.altura(p.x, p.z) < Terreno.NIVEL_AGUA + 0.15:
		return false
	if terreno.normal(p.x, p.z).y < 0.74:
		return false
	var k := Vector2i(floori(p.x / 4.0), floori(p.z / 4.0))
	for q in rochas.get(k, []):
		if floresta.pedras.has(q[0]) and Vector2(q[1] - p.x, q[2] - p.z).length() < q[3]:
			return false
	for dz in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			for id in troncos.get(k + Vector2i(dx, dz), PackedInt32Array()):
				if not floresta.cortadas.has(id) and Vector2(floresta.arv_pos[id].x - p.x, floresta.arv_pos[id].z - p.z).length_squared() < 0.65:
					return false
	for q in obra.pecas:
		if Vector2(q.position.x - p.x, q.position.z - p.z).length_squared() < 6.0:
			return false
	for b in floresta.bocas:
		if Vector2(b.x - p.x, b.y - p.z).length_squared() < 25.0:
			return false
	return not na_vila(p)


func na_vila(p: Vector3) -> bool:
	return vilas.any(func(v): return Vector2(v[0] - p.x, v[1] - p.z).length() < Vila.RAIO + 3.0)


static func frente(rumo: float) -> Vector3:
	return Vector3(-sin(rumo), 0, -cos(rumo))


static func rumo_para(d: Vector3) -> float:
	return atan2(-d.x, -d.z)


# ---------- comportamento ----------

func _physics_process(dt: float) -> void:
	_quadro += 1
	_voar(dt)
	for i in bichos.size():
		var b := bichos[i]
		var d := b.position.distance_to(jogador.position)
		if b.morto():
			if b.queda < 1.0:
				b.posar(dt)
			continue
		# longe do jogador pensa menos vezes
		var ritmo := 1 if d < 70.0 else (3 if d < 130.0 else 10)
		if (_quadro + i) % ritmo != 0:
			continue
		_pensar(b, dt * ritmo, d)
		if d < b.info.some:
			b.posar(dt * ritmo)
	if ciclo.dia != dia_visto:
		_novo_dia()


## 0 = nao percebe; cresce com barulho e com o jogador a vista.
func percepcao(b: Bicho, d: float) -> float:
	var barulho: float = jogador.barulho()
	var p := maxf(0.0, 1.0 - d / barulho) * 1.6 if d < barulho else 0.0
	var vista: float = (48.0 if b.especie.begins_with("cerv") else 26.0) * (0.45 if jogador.agachado else 1.0) * (0.55 if ciclo.noite() else 1.0)
	if jogador.parado():
		vista *= 0.6
	var ate := (jogador.position - b.position).normalized()
	if d < vista and frente(b.rumo).dot(ate) > (0.35 if b.estado == "pastar" else -0.25):
		p += (1.0 - d / vista) * 1.1
	return p


func _pensar(b: Bicho, dt: float, d: float) -> void:
	var p := percepcao(b, d) if d < 70.0 else 0.0
	b.susto = clampf(b.susto + (p * dt if p > 0.02 else -dt * 0.12), 0.0, 1.2)
	b.espera -= dt
	if b.sangra > 0.0:
		b.sangra -= dt
		if b.sangra <= 0.0:
			morrer(b)
			return
	match b.estado:
		"pastar", "andar", "parado":
			if b.susto > 0.75:
				_assustar(b)
			elif b.susto > 0.3:
				b.estado = "alerta"
				b.espera = 4.0
			elif b.espera < 0.0:
				_escolher(b)
		"alerta":
			if b.susto > 0.75:
				_assustar(b)
			elif b.susto < 0.12 and b.espera < 0.0:
				_escolher(b)
		"fugir":
			if b.espera < 0.0:
				if d > 65.0 or p < 0.02:
					b.susto = 0.25 if b.sangra <= 0.0 else 0.6
					_escolher(b)
				else:
					b.espera = 2.0
		"ameaca":   # o javali encara antes de investir
			if b.espera < 0.0:
				b.estado = "investir"
				b.espera = 3.5
		"investir":
			if d < 1.5:
				investida.emit((jogador.position - b.position).normalized())
				_fugir(b)
			elif b.espera < 0.0:
				_fugir(b)
	var alvo_vel := 0.0
	var alvo := b.rumo
	match b.estado:
		"andar":
			alvo_vel = b.info.andar
			alvo = rumo_para(b.destino - b.position)
			if Vector2(b.destino.x - b.position.x, b.destino.z - b.position.z).length() < 1.2:
				b.espera = -1.0
		"fugir":
			alvo_vel = b.info.correr * (0.6 if b.sangra > 0.0 else 1.0)
			alvo = rumo_para(b.position - jogador.position) + sin(b.t * 0.9 + b.grupo) * 0.5
		"investir":
			alvo_vel = b.info.correr * 0.9
			alvo = rumo_para(jogador.position - b.position)
		"alerta", "ameaca":
			alvo = rumo_para(jogador.position - b.position) if b.estado == "ameaca" or b.susto > 0.5 else b.rumo
	b.vel = move_toward(b.vel, alvo_vel, dt * (9.0 if alvo_vel > b.vel else 7.0))
	_mover(b, alvo, dt)


func _escolher(b: Bicho) -> void:
	var s := r.randf()
	if s < 0.5:
		b.estado = "pastar"
		b.espera = r.randf_range(6.0, 18.0)
	elif s < 0.62:
		b.estado = "parado"
		b.espera = r.randf_range(3.0, 7.0)
	else:
		b.estado = "andar"
		b.espera = 25.0
		# anda perto do seu grupo
		var centro := Vector3.ZERO
		var n := 0
		for o in bichos:
			if o.grupo == b.grupo and not o.morto():
				centro += o.position
				n += 1
		centro /= n
		b.destino = _lugar(centro if n > 1 else b.position, 3.0, 14.0 if n > 1 else 18.0)


func _assustar(b: Bicho) -> void:
	var d := b.position.distance_to(jogador.position)
	if b.especie == "javali" and d < 11.0 and b.sangra <= 0.0:
		b.estado = "ameaca"
		b.espera = 1.3
		som.tocar("bufo", -8, 0.7)
		return
	if d < 45.0 and b.especie != "coelho":
		som.tocar("bufo", -16)
	for o in bichos:
		if o == b or (o.grupo == b.grupo and o.position.distance_to(b.position) < 30.0):
			_fugir(o)


func _fugir(b: Bicho) -> void:
	if b.morto():
		return
	b.estado = "fugir"
	b.susto = 1.0
	b.espera = r.randf_range(5.0, 8.0)


## Fuga sem sair do lugar (beira do lago, vao entre pedras): procura uma saida em volta.
func _desencurralar(b: Bicho, dt: float) -> void:
	b.conta += dt
	if b.conta < 1.0:
		return
	b.conta = 0.0
	if b.marco != Vector3.INF and b.marco.distance_to(b.position) < 1.6:
		b.trilha = saida_de(b.position)
	b.marco = b.position


## Busca em largura, em passos de 1 m, ate o ponto alcancavel mais longe do jogador.
func saida_de(p: Vector3) -> Array[Vector3]:
	var veio := {Vector2i.ZERO: Vector2i.ZERO}
	var fila: Array[Vector2i] = [Vector2i.ZERO]
	var melhor := Vector2i.ZERO
	var nota := 0.0
	var k := 0
	while k < fila.size() and k < 900:
		var c := fila[k]
		k += 1
		var q := p + Vector3(c.x, 0, c.y)
		var n := q.distance_to(p) + 0.5 * Vector2(q.x - jogador.position.x, q.z - jogador.position.z).length()
		if n > nota:
			nota = n
			melhor = c
		if maxi(absi(c.x), absi(c.y)) >= 20:
			break   # saiu do aperto
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if not veio.has(c + d) and livre(p + Vector3(c.x + d.x, 0, c.y + d.y)) and livre(p + Vector3(c.x + d.x * 0.5, 0, c.y + d.y * 0.5)):
				veio[c + d] = c
				fila.append(c + d)
	var t: Array[Vector3] = []
	while melhor != Vector2i.ZERO:
		t.push_front(p + Vector3(melhor.x, 0, melhor.y))
		melhor = veio[melhor]
	return t


func _mover(b: Bicho, alvo: float, dt: float) -> void:
	if b.estado != "fugir":
		b.marco = Vector3.INF
		b.trilha.clear()
	elif b.trilha.is_empty():
		_desencurralar(b, dt)
	else:
		# segue a trilha ponto a ponto, sem os desvios de sempre
		var falta := b.vel * dt
		while falta > 0.0 and not b.trilha.is_empty():
			var d := b.trilha[0] - b.position
			d.y = 0.0
			var passo := minf(falta, d.length())
			b.position += d.normalized() * passo
			falta -= maxf(passo, 0.001)
			if d.length() <= passo + 0.01:
				b.trilha.pop_front()
		if not b.trilha.is_empty():
			b.rumo = rotate_toward(b.rumo, rumo_para(b.trilha[mini(2, b.trilha.size() - 1)] - b.position), dt * 7.0)
		_pisar(b)
		_assentar(b)
		return
	if b.vel < 0.05 and b.estado != "ameaca":
		_assentar(b)
		return
	var olhar := 1.2 + b.vel * 0.35
	var melhor := alvo
	for desvio: float in [0.0, 0.45, -0.45, 0.95, -0.95, 1.6, -1.6, 2.4, -2.4, PI]:
		if livre(b.position + frente(alvo + desvio) * olhar) and livre(b.position + frente(alvo + desvio) * olhar * 0.5):
			melhor = alvo + desvio
			break
	b.rumo = rotate_toward(b.rumo, melhor, dt * (1.6 + b.vel * 0.55))
	var p := b.position + frente(b.rumo) * b.vel * dt
	if livre(p) or not livre(b.position):
		b.position.x = p.x
		b.position.z = p.z
		_pisar(b)
	else:
		b.vel *= 0.5
	_assentar(b)


func _assentar(b: Bicho) -> void:
	b.position.y = terreno.altura(b.position.x, b.position.z)
	var f := frente(b.rumo)
	var n := terreno.normal(b.position.x, b.position.z)
	b.rotation = Vector3(atan2(-n.dot(f), n.y) * 0.8, b.rumo, 0)


func _novo_dia() -> void:
	dia_visto = ciclo.dia
	for b in bichos.duplicate():
		if b.morto() and b.position.distance_to(jogador.position) > 40.0:
			bichos.erase(b)
			b.queue_free()
	# a populacao se recupera aos poucos, longe do jogador
	for e in METAS:
		var vivos := bichos.filter(func(b): return b.especie == e and not b.morto())
		if vivos.size() >= METAS[e]:
			continue
		var par: Bicho = vivos[r.randi() % vivos.size()] if vivos else null
		var p := _lugar(par.position, 3.0, 10.0) if par and e != "coelho" else _lugar(Vector3.ZERO, 60.0, 200.0)
		if p.distance_to(jogador.position) > 60.0:
			_rastro_antigo(_nascer(e, p, par.grupo if par and e != "coelho" else 200 + r.randi() % 1000))


# ---------- rastros ----------

func _pisar(b: Bicho) -> void:
	var passo := 0.62 if b.vel < 3.0 else 1.5
	if b.especie == "coelho":
		passo = 0.5 if b.vel < 3.0 else 1.4
	if b.ultimo_rastro.distance_to(b.position) > passo:
		_marcar(b, b.position, b.rumo, ciclo.total())


func _marcar(b: Bicho, p: Vector3, rumo: float, hora: float) -> void:
	b.ultimo_rastro = p
	b.lado_rastro = -b.lado_rastro
	var coelho := b.especie == "coelho"
	var q := p + frente(rumo + PI * 0.5) * (0.0 if coelho else 0.09 * b.lado_rastro)
	_carimbar(q, rumo, TAM_RASTRO[b.especie], TIPO_RASTRO[b.especie], {b = b.especie, rumo = rumo, hora = hora, sangue = false})
	if b.sangra > 0.0:
		_carimbar(p + Vector3(r.randf_range(-0.15, 0.15), 0, r.randf_range(-0.15, 0.15)), r.randf() * TAU, r.randf_range(0.05, 0.11), 1.0, {b = b.especie, rumo = rumo, hora = hora, sangue = true})


func _carimbar(p: Vector3, rumo: float, tam: float, tipo: float, dados: Dictionary) -> void:
	p.y = terreno.altura(p.x, p.z) + 0.018
	var n := terreno.normal(p.x, p.z)
	var bs := Basis(Quaternion(Vector3.UP, n)) * Basis(Vector3.UP, rumo)
	mm.set_instance_transform(prox, Transform3D(bs.scaled(Vector3.ONE * tam), p))
	var idade: float = ciclo.total() - dados.hora
	mm.set_instance_color(prox, Color(tipo, 0, 0, 0.9 if dados.sangue else clampf(0.85 - idade * 0.035, 0.35, 0.85)))
	if prox >= ras.size():
		ras.append(dados)
		ras_pos.append(p)
	else:
		ras[prox] = dados
		ras_pos[prox] = p
	mm.visible_instance_count = ras.size()
	prox = (prox + 1) % MAX_RASTROS


## Caminho das ultimas horas, para haver o que seguir logo de inicio.
func _rastro_antigo(b: Bicho) -> void:
	var p := b.position
	var rumo := b.rumo
	var n := 40 if b.especie != "coelho" else 22
	var pontos := []
	for i in n:
		rumo += r.randf_range(-0.22, 0.22)
		var q := p - frente(rumo) * 0.62
		if not livre(q):
			rumo += 1.1
			continue
		p = q
		pontos.append([q, rumo, ciclo.total() - 0.3 - i * 0.12])
	pontos.reverse()
	for q in pontos:
		_marcar(b, q[0], q[1], q[2])


func rastro_perto(p: Vector3, raio := 0.6) -> String:
	var melhor := -1
	for i in ras_pos.size():
		var d := ras_pos[i].distance_to(p)
		if d < raio:
			raio = d
			melhor = i
	if melhor < 0:
		return ""
	var x: Dictionary = ras[melhor]
	var idade: float = ciclo.total() - x.hora
	var quando := "de agora há pouco" if idade < 0.5 else ("de poucas horas" if idade < 6.0 else "antigo")
	var f := frente(x.rumo)
	# o sol nasce em +X (leste); norte = -Z
	var qual: String = RUMOS[posmod(roundi(atan2(f.x, -f.z) / (PI / 4.0)), 8)]
	return "%s de %s, %s, para o %s" % ["Sangue" if x.sangue else "Rastro", Bicho.ESPECIES[x.b].nome.to_lower(), quando, qual]


# ---------- flechas ----------

func _modelar_flecha() -> void:
	var haste := Malha.new()
	haste.tubo([Vector3(0, 0, 0.36), Vector3(0, 0, -0.36)], [0.0045, 0.0045], 6, 0.1, 1.0, true)
	var ponta := Malha.new()
	ponta.tubo([Vector3(0, 0, -0.35), Vector3(0, 0, -0.37), Vector3(0, 0, -0.42)], [0.005, 0.013, 0.001], 4, 1, 1)
	var pena := Malha.new()
	for i in 3:
		var a := TAU * i / 3
		var u := Vector3(cos(a), sin(a), 0)
		var n := Vector3(-sin(a), cos(a), 0)
		for s: float in [1.0, -1.0]:
			pena.quad([u * 0.004 + Vector3(0, 0, 0.23), u * 0.024 + Vector3(0, 0, 0.27), u * 0.024 + Vector3(0, 0, 0.35), u * 0.004 + Vector3(0, 0, 0.35)], n * s, [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
	var m1 := Plantas.casca("tabuas")
	var m2 := StandardMaterial3D.new()
	m2.albedo_color = Color(0.23, 0.23, 0.24)
	var m3 := StandardMaterial3D.new()
	m3.albedo_color = Color(0.72, 0.68, 0.6)
	malha_flecha = pena.pronta(m3, ponta.pronta(m2, haste.pronta(m1)))
	jogador.flecha_mao.mesh = malha_flecha


func _flecha() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = malha_flecha
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func atirar(de: Vector3, dir: Vector3, forca: float, fora: Array) -> void:
	var no := _flecha()
	add_child(no)
	no.look_at_from_position(de, de + dir, Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT)
	voando.append({no = no, vel = dir * lerpf(14.0, 44.0, forca), forca = forca, idade = 0.0, fora = fora})


func _voar(dt: float) -> void:
	for f in voando.duplicate():
		var de: Vector3 = f.no.position
		f.vel.y -= GRAV * dt
		f.idade += dt
		var ate: Vector3 = de + f.vel * dt
		var q := PhysicsRayQueryParameters3D.create(de, ate, 1, f.fora)
		var c := get_world_3d().direct_space_state.intersect_ray(q)
		var fim: Vector3 = c.position if c else ate
		var alvo := _acerto(de, fim)
		if alvo:
			voando.erase(f)
			_ferir(alvo[0], alvo[1], alvo[2], f)
			continue
		if c:
			voando.erase(f)
			f.no.position = c.position - f.vel.normalized() * 0.3
			no_chao.append(f.no)
			som.tocar("fincar", -12)
			for b in bichos:
				if b.position.distance_to(c.position) < 9.0 and not b.morto():
					_assustar(b)
			continue
		f.no.look_at_from_position(ate, ate + f.vel, Vector3.UP if absf(f.vel.normalized().y) < 0.98 else Vector3.RIGHT)
		if f.idade > 6.0 or ate.y < Terreno.NIVEL_AGUA:   # perdida na agua ou fora do mapa
			voando.erase(f)
			f.no.queue_free()


## Devolve [bicho, ponto, vital] para o primeiro animal no trecho.
func _acerto(a: Vector3, b: Vector3) -> Array:
	for x in bichos:
		if x.morto() or x.position.distance_to(a) > a.distance_to(b) + 2.5:
			continue
		var f := frente(x.rumo)
		var alto := Vector3(0, x.info.alto, 0)
		var pe: Vector3 = x.position + alto + f * x.info.comp[0]
		var ga: Vector3 = x.position + alto + f * x.info.comp[1]
		var par := Geometry3D.get_closest_points_between_segments(a, b, ga, pe)
		if par[0].distance_to(par[1]) < x.info.raio * 1.12:
			var t: float = ga.distance_to(par[1]) / ga.distance_to(pe)
			return [x, par[0], t > 0.52]
		var cab := x.ponta_cabeca()
		if Geometry3D.get_closest_point_to_segment(cab, a, b).distance_to(cab) < x.info.raio * 0.62:
			return [x, cab, true]
	return []


func _ferir(b: Bicho, ponto: Vector3, vital: bool, f: Dictionary) -> void:
	som.tocar("fincar", -4, 0.7)
	f.no.position = ponto - f.vel.normalized() * 0.2
	f.no.reparent(b.esq)
	b.flechas += 1
	b.vida -= (3 if vital else 1) if f.forca > 0.45 else (2 if vital else 1)
	if b.vida <= 0:
		morrer(b)
		return
	aviso.emit("%s: siga o sangue" % ("Ferida" if b.especie == "cerva" else "Ferido"))
	b.sangra = r.randf_range(14.0, 24.0)
	_assustar(b)


func morrer(b: Bicho) -> void:
	b.estado = "morto"
	b.vel = 0.0
	b.sangra = 0.0
	for o in bichos:
		if o.grupo == b.grupo and o != b and o.position.distance_to(b.position) < 30.0:
			_fugir(o)


func abatido_perto(p: Vector3) -> Bicho:
	for b in bichos:
		if b.morto() and b.position.distance_to(p) < 2.3:
			return b
	return null


func recolher(b: Bicho) -> Dictionary:
	var ganho: Dictionary = b.info.rende.duplicate()
	if b.flechas > 0:
		ganho.flecha = b.flechas
	bichos.erase(b)
	b.queue_free()
	return ganho


func flecha_perto(p: Vector3) -> Node3D:
	for n in no_chao:
		if n.position.distance_to(p) < 1.0:
			return n
	return null


func pegar_flecha(n: Node3D) -> void:
	no_chao.erase(n)
	n.queue_free()


func salvar() -> Dictionary:
	var l := []
	for b in bichos:
		if not b.morto():
			l.append([b.especie, snappedf(b.position.x, 0.1), snappedf(b.position.z, 0.1), b.grupo])
	return {lista = l, dia = dia_visto}
