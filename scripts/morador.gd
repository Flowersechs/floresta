class_name Morador
extends AnimatableBody3D
## Uma pessoa da vila: esqueleto animado por codigo, rotina do dia e caminho ate cada lugar.

const VEL := 1.2
const PASSADA := 1.36
enum { QUADRIL, COLUNA, PEITO, PESCOCO, CABECA, CLAV_E, BRACO_E, ANTE_E, MAO_E, CLAV_D, BRACO_D, ANTE_D, MAO_D, COXA_E, PERNA_E, PE_E, COXA_D, PERNA_D, PE_D }
const SENTADO := 0.44   # altura do assento

var id := ""
var ficha: Dictionary
var oficio: Dictionary
var vila: Vila
var jogador: Node3D
var casa := 0
var cama := 0
var atraso := 0.0

var esq := Skeleton3D.new()
var malha := MeshInstance3D.new()
var forma := CollisionShape3D.new()
var coberta := MeshInstance3D.new()
var ferramenta := MeshInstance3D.new()
var juntas: PackedVector3Array
var pais: PackedInt32Array
static var malhas := {}

# rotina
var alvo := {}             # {nome, p, rumo, pose, vaga}
var caminho := PackedVector3Array()
var passo := 0
var pose := "parado"
var rumo := 0.0
var vel := 0.0
var conversando := false
var preso := 0.0
var _chave := ""
var _pensa := 0.0

# pose
var t := randf() * 60.0
var fase := 0.0
var g: Array[Quaternion] = []
var pos: Array[Vector3] = []
var local: Array[Quaternion] = []
var antes: Array[Quaternion] = []
var raiz := Vector3.ZERO
var raiz_antes := Vector3.ZERO
var mistura := 1.0
var pose_vista := ""
var _bateu := false
var salto := false        # apareceu ja no lugar: sem transicao de pose
var olha := Vector2.ZERO


func montar(quem: String) -> void:
	id = quem
	name = quem
	ficha = Gente.FICHAS[quem]
	oficio = Gente.OFICIOS[ficha.oficio]
	atraso = (absi(hash(quem)) % 100) / 100.0 * 0.7
	sync_to_physics = false
	set_meta("morador", self)
	var m: ArrayMesh = load("res://assets/pessoas/%s.res" % quem)
	juntas = m.get_meta("juntas")
	pais = m.get_meta("pais")
	for i in juntas.size():
		esq.add_bone("o%d" % i)
	for i in juntas.size():
		if pais[i] >= 0:
			esq.set_bone_parent(i, pais[i])
		esq.set_bone_rest(i, Transform3D(Basis(), _osso(i)))
		g.append(Quaternion.IDENTITY)
		local.append(Quaternion.IDENTITY)
		pos.append(juntas[i])
	antes = local.duplicate()
	esq.reset_bone_poses()
	add_child(esq)
	malha.mesh = m
	_vestir(m, m.get_meta("ficha"))
	malha.skin = esq.create_skin_from_rest_transforms()
	malha.visibility_range_end = 95.0
	malha.custom_aabb = AABB(Vector3(-1.1, -0.3, -1.3), Vector3(2.2, 2.6, 2.4))
	esq.add_child(malha)
	malha.skeleton = NodePath("..")
	var cap := CapsuleShape3D.new()
	cap.radius = 0.24
	cap.height = 1.7
	forma.shape = cap
	forma.position.y = 0.87
	add_child(forma)
	ferramenta.visible = false
	ferramenta.visibility_range_end = 60.0
	esq.add_child(ferramenta)
	coberta.mesh = _malha("coberta")
	coberta.visible = false
	coberta.visibility_range_end = 40.0
	add_child(coberta)


func _osso(i: int) -> Vector3:
	return juntas[i] - (juntas[pais[i]] if pais[i] >= 0 else Vector3.ZERO)


func _vestir(m: ArrayMesh, f: Dictionary) -> void:
	var fotos := {pele = str(f.pele).get_file() + ".jpg", roupa = f.roupa + ".jpg", sapato = f.sapato + ".jpg", cabelo = f.cabelo + ".png", sobrancelha = "sobrancelha.png", chapeu = "fedora.jpg", olho = f.olho + ".jpg"}
	var tons := {pele = f.get("tom_pele"), roupa = f.tom, cabelo = f.get("tom_cabelo"), sobrancelha = f.get("tom_cabelo"), chapeu = f.get("tom_chapeu"), sapato = [0.8, 0.7, 0.6]}
	for i in m.get_surface_count():
		var n := m.surface_get_name(i)
		var s := ShaderMaterial.new()
		s.shader = load("res://shaders/gente.gdshader")
		s.set_shader_parameter("foto", load("res://assets/pessoas/" + fotos[n]))
		var c: Variant = tons.get(n)
		if c is Array:
			s.set_shader_parameter("tom", Vector3(c[0], c[1], c[2]))
		s.set_shader_parameter("satura", float(f.satura) if n == "roupa" else 1.0)
		s.set_shader_parameter("corte", 0.28 if n in ["cabelo", "sobrancelha"] else 0.0)
		s.set_shader_parameter("pele", 1.0 if n == "pele" else 0.0)
		malha.set_surface_override_material(i, s)


static func _malha(qual: String) -> Mesh:
	if malhas.has(qual):
		return malhas[qual]
	var madeira := Plantas.casca("tabuas")
	madeira.albedo_color = Color(0.9, 0.72, 0.55)
	var ferro := StandardMaterial3D.new()
	ferro.albedo_color = Color(0.2, 0.2, 0.21)
	ferro.roughness = 0.6
	var m := Malha.new()
	match qual:
		"enxada":   # cabo de baixo (0) para cima; lamina para -Z
			m.tubo([Vector3.ZERO, Vector3(0, 1.28, 0)], [0.018, 0.016], 7, 0.2, 1.0, true)
			var l := Malha.new()
			l.caixa(Vector3(0.18, 0.02, 0.2), Transform3D(Basis(Vector3.RIGHT, 0.3), Vector3(0, 1.22, -0.1)), 1.5)
			malhas[qual] = l.pronta(ferro, m.pronta(madeira))
		"machado":
			m.tubo([Vector3.ZERO, Vector3(0, 0.8, 0)], [0.019, 0.017], 7, 0.2, 1.0, true)
			var l := Malha.new()
			l.caixa(Vector3(0.035, 0.09, 0.09), Transform3D(Basis(), Vector3(0, 0.74, 0)), 1.5)
			l.caixa(Vector3(0.02, 0.13, 0.12), Transform3D(Basis(), Vector3(0, 0.74, -0.09)), 1.5)
			malhas[qual] = l.pronta(ferro, m.pronta(madeira))
		"aticador":
			m.tubo([Vector3.ZERO, Vector3(0, 0.85, 0)], [0.011, 0.008], 6, 0.2, 1.0, true)
			malhas[qual] = m.pronta(ferro)
		"coberta":  # lombada de la sobre quem dorme, pes em +Z
			for k in 8:
				var z := -0.35 + k * 0.16
				var alto: float = [0.2, 0.24, 0.23, 0.21, 0.19, 0.18, 0.21, 0.05][k]
				for a in 9:
					var an := PI * a / 8.0
					var p := Vector3(-cos(an) * 0.5, sqrt(sin(an)) * alto, z)
					m.ponto(p, Vector3(-cos(an) * 0.5, sin(an), 0.0).normalized(), Vector2(a * 0.12, z))
			for k in 7:
				for a in 8:
					var i := k * 9 + a
					m.tri(i, i + 1, i + 9)
					m.tri(i + 1, i + 10, i + 9)
			var la := StandardMaterial3D.new()
			la.albedo_color = Color(0.34, 0.24, 0.17)
			la.cull_mode = BaseMaterial3D.CULL_DISABLED
			malhas[qual] = m.pronta(la, null, true)
	return malhas[qual]


# ---------- rotina ----------

## Onde a pessoa deveria estar nesta hora.
func hora_de(h: float) -> String:
	h -= atraso
	if vila and vila.festa:
		return "festa"
	if h < 6.0 or h >= 21.2:
		return "cama"
	if h < 7.4 or (h >= 12.0 and h < 13.3) or h >= 17.6:
		return "casa" if vila and vila.chove else "fogo"
	if vila and vila.chove:
		return "casa"
	return oficio.lugares[(int(h / 1.4) + absi(hash(id))) % 4]


## Escolhe a vaga no lugar pedido; se estiver cheio, passeia.
func ir_para(nome: String, ja := false) -> void:
	vila.soltar(self)
	if nome == "cama":
		var c: Dictionary = vila.casas[casa]
		var b: Transform3D = c.camas[cama]
		alvo = {nome = nome, p = c.xf * Vector3((c.inv * b.origin).x, 0, -0.25), rumo = 0.0, pose = "deitar"}
	elif nome == "casa":
		# abrigo da chuva: dentro de casa, olhando para a porta
		var c: Dictionary = vila.casas[casa]
		var dentro := Vector3(c.px, 0, 0.7) if cama == 0 else Vector3((c.inv * c.camas[cama].origin).x, 0, -0.25)
		alvo = {nome = nome, p = c.xf * dentro, rumo = Vila.rumo_de(c.xf.basis.z), pose = "parado"}
	else:
		alvo = vila.reservar(nome, self)
	caminho = PackedVector3Array()
	passo = 0
	if ja:
		position = Vector3(alvo.p.x, vila.piso(alvo.p), alvo.p.z)
		rumo = alvo.rumo
		_chegar()
		pose_vista = ""
		salto = true
	else:
		if pose == "deitar":
			position = alvo_da_cama()
		caminho = vila.caminho(position, alvo.p)
		pose = "andar"


func alvo_da_cama() -> Vector3:
	var c: Dictionary = vila.casas[casa]
	return c.xf * Vector3((c.inv * c.camas[cama].origin).x, 0, -0.25)


func _chegar() -> void:
	vel = 0.0
	pose = alvo.pose
	if pose in ["sentar", "lavrar", "rachar", "aticar"] or alvo.nome == "banca":
		position.x = alvo.p.x
		position.z = alvo.p.z
		position.y = alvo.p.y if pose == "sentar" else vila.piso(position)
	var deitado := pose == "deitar"
	if deitado:
		var b: Transform3D = vila.casas[casa].camas[cama]
		var y := b.basis.y
		transform = Transform3D(Basis(-b.basis.x, -b.basis.z, -y), b * Vector3(0, 0.6, 0.88))
		coberta.transform = Transform3D(transform.basis.inverse() * b.basis, transform.affine_inverse() * (b * Vector3(0, 0.42, 0.02)))
	coberta.visible = deitado
	forma.disabled = deitado or pose == "sentar"


## `longe`: ninguem esta vendo, a pessoa so muda de lugar.
func viver(dt: float, hora: float, longe: bool) -> void:
	if conversando:
		if pose != "deitar" and pose != "sentar":
			_virar(rumo_ate(jogador.position), dt)
		return
	_pensa -= dt
	if _pensa < 0.0:
		_pensa = 0.5
		var c := "%s%d" % [hora_de(hora), int((hora - atraso) / 1.4)]
		if hora_de(hora) in ["cama", "fogo", "casa", "festa"]:
			c = hora_de(hora)
		if c != _chave:
			var primeira := _chave == ""
			_chave = c
			ir_para(hora_de(hora), longe or primeira)
	if pose != "andar":
		if pose != "deitar":
			_virar(alvo.rumo, dt)
		return
	if longe:
		position = alvo.p
		position.y = vila.piso(position)
		_chegar()
		return
	_andar(dt)


func _andar(dt: float) -> void:
	if passo >= caminho.size():
		_chegar()
		return
	var d := caminho[passo] - position
	d.y = 0.0
	if d.length() < 0.22:
		passo += 1
		return
	d = d.normalized()
	# espera quem esta na frente; se demorar, da um jeito de passar
	var barrado := false
	for o: Node3D in vila.moradores + [jogador]:
		if o == self or (o is Morador and (o.pose == "deitar" or o.id < id)):
			continue
		var q := o.position - position
		if absf(q.y) < 1.5:
			q.y = 0.0
			if q.length() < 0.85 and q.normalized().dot(d) > 0.45:
				barrado = true
	preso = preso + dt if barrado else maxf(0.0, preso - dt * 0.5)
	var passa := barrado and preso > 2.5
	if passa != forma.disabled:
		forma.disabled = passa
	vel = move_toward(vel, 0.0 if barrado and not passa else VEL, dt * 3.0)
	_virar(atan2(-d.x, -d.z), dt)
	position += d * vel * dt
	position.y = move_toward(position.y, vila.piso(position), dt * 1.6)
	vila.abrir_perto(position)


func rumo_ate(p: Vector3) -> float:
	return atan2(position.x - p.x, position.z - p.z)


func _virar(para: float, dt: float) -> void:
	rumo = lerp_angle(rumo, para, 1.0 - exp(-7.0 * dt))
	rotation = Vector3(0, rumo, 0)


# ---------- pose ----------

func _gira(o: int, x: float, y := 0.0, z := 0.0) -> void:
	local[o] = Quaternion.from_euler(Vector3(x, y, z))


func _fk(de: int, ate: int) -> void:
	for i in range(de, ate + 1):
		var p := pais[i]
		if p < 0:
			g[i] = local[i]
			pos[i] = juntas[i] + raiz
		else:
			g[i] = g[p] * local[i]
			pos[i] = pos[p] + g[p] * _osso(i)


## Leva a mao (E = -1, D = 1) ate um ponto no espaco do corpo, dobrando o cotovelo para `polo`.
func _mao(lado: int, onde: Vector3, polo: Vector3) -> void:
	var b := BRACO_E if lado < 0 else BRACO_D
	var a1 := _osso(b + 1).length()
	var a2 := _osso(b + 2).length()
	var o := pos[b]
	var d := onde - o
	var c := clampf(d.length(), 0.12, (a1 + a2) * 0.995)
	d = d.normalized()
	var x := (a1 * a1 - a2 * a2 + c * c) / (2.0 * c)
	var h := sqrt(maxf(0.0, a1 * a1 - x * x))
	var lat := (polo - d * polo.dot(d)).normalized()
	var cot := o + d * x + lat * h
	_apontar(b, (cot - o).normalized(), _osso(b + 1))
	_apontar(b + 1, (o + d * c - cot).normalized(), _osso(b + 2))


func _apontar(o: int, d: Vector3, osso: Vector3) -> void:
	var gp := g[pais[o]]
	var antes_d := (gp * osso).normalized()
	g[o] = Quaternion(antes_d, d) * gp
	local[o] = gp.inverse() * g[o]


## Pernas a partir do angulo da coxa e do joelho; o pe fica paralelo ao chao, menos `ponta`.
func _perna(lado: int, coxa: float, joelho: float, ponta := 0.0, abre := 0.0) -> float:
	var o := COXA_E if lado < 0 else COXA_D
	_gira(o, coxa, 0.0, (abre - 0.07) * lado)
	_gira(o + 1, -joelho)
	_gira(o + 2, -(coxa - joelho) - ponta, 0.0, -(abre - 0.07) * lado)
	_fk(o, o + 2)
	return pos[o + 2].y - juntas[o + 2].y - maxf(0.0, ponta) * 0.12


func posar(dt: float) -> void:
	t += dt
	if pose != pose_vista:
		pose_vista = pose
		antes = local.duplicate()
		raiz_antes = raiz
		mistura = 0.0
		var ff: String = {lavrar = "enxada", rachar = "machado", aticar = "aticador"}.get(pose, "")
		ferramenta.visible = ff != ""
		if ff != "":
			ferramenta.mesh = _malha(ff)
	mistura = 1.0 if salto else minf(1.0, mistura + dt / 0.55)
	salto = false
	raiz = Vector3.ZERO
	var resp := sin(t * 1.5) * 0.012
	var peso := sin(t * 0.35) * float(pose != "andar")
	for o in [CLAV_E, CLAV_D, MAO_E, MAO_D]:
		local[o] = Quaternion.IDENTITY
	match pose:
		"andar": _pose_andar(dt)
		"sentar": _pose_sentar(resp)
		"deitar": _pose_deitar(resp)
		"lavrar", "rachar": _pose_golpe(pose == "lavrar")
		"aticar": _pose_aticar(resp)
		_: _pose_parado(resp, peso)
	var k := smoothstep(0.0, 1.0, mistura)
	for i in local.size():
		if mistura < 1.0:
			local[i] = antes[i].slerp(local[i], k)
		esq.set_bone_pose_rotation(i, local[i])
	esq.set_bone_pose_position(QUADRIL, juntas[QUADRIL] + raiz_antes.lerp(raiz, k))


## A cabeca acompanha o jogador quando ele chega perto.
func _cabeca(incl := 0.0, solta := 1.0) -> void:
	var quer := Vector2(sin(t * 0.31) * 0.35 * solta, 0.0)
	if jogador and pose != "deitar":
		var q := to_local(jogador.position + Vector3(0, 1.62, 0)) - Vector3(0, pos[CABECA].y, 0)
		if q.length() < (5.0 if not conversando else 9.0) and q.z < 0.4:
			quer = Vector2(clampf(atan2(-q.x, -q.z), -1.1, 1.1), clampf(atan2(q.y, Vector2(q.x, q.z).length()), -0.5, 0.5))
	olha = olha.lerp(quer, 0.07)
	_gira(PESCOCO, olha.y * 0.35 + incl * 0.5, olha.x * 0.4)
	_gira(CABECA, olha.y * 0.6 + incl * 0.5, olha.x * 0.6)


func _pose_parado(resp: float, peso: float) -> void:
	_gira(QUADRIL, 0.0, 0.0, peso * 0.035)
	_gira(COLUNA, -0.02 + resp, 0.0, -peso * 0.045)
	_gira(PEITO, resp)
	_cabeca()
	raiz = Vector3(peso * 0.025, 0, 0)
	_fk(0, MAO_D)
	var y := minf(_perna(-1, 0.03, 0.06 + maxf(0.0, peso) * 0.12, 0.0, 0.03), _perna(1, 0.03, 0.06 + maxf(0.0, -peso) * 0.12, 0.0, 0.03))
	raiz.y -= y
	if alvo.get("nome", "") == "festa" and not conversando:
		# palmas no compasso, com um balanco do corpo
		var bate := absf(sin(t * 3.4))
		raiz.y -= 0.02 * bate
		_mao(1, Vector3(0.03 + 0.13 * bate, 1.17, -0.33), Vector3(0.7, -0.7, 0.4))
		_mao(-1, Vector3(-0.03 - 0.13 * bate, 1.15, -0.33), Vector3(-0.7, -0.7, 0.4))
	elif conversando or alvo.get("nome", "") == "banca" or alvo.get("conversa", false):
		var ge := maxf(0.0, sin(t * 1.1)) * float(conversando or fmod(t, 9.0) < 4.5)
		_mao(1, Vector3(0.24 + 0.05 * sin(t * 2.3), 0.98 + ge * (0.12 + 0.05 * sin(t * 3.1)), -0.26 - ge * 0.1), Vector3(0.7, -0.6, 0.6))
		_mao(-1, Vector3(-0.22, 0.98 + ge * 0.06 * sin(t * 2.0 + 1.0), -0.24), Vector3(-0.7, -0.6, 0.6))
	else:
		_solto(-1, 0.0)
		_solto(1, 0.0)


## Braco caido ao lado do corpo, com `b` de balanco para a frente.
func _solto(lado: int, b: float) -> void:
	var o := BRACO_E if lado < 0 else BRACO_D
	_apontar(o, Vector3(lado * 0.15, -cos(b), -sin(b)).normalized(), _osso(o + 1))
	_apontar(o + 1, Vector3(lado * 0.04, -cos(b + 0.22 + maxf(0.0, b) * 0.5), -sin(b + 0.22 + maxf(0.0, b) * 0.5)).normalized(), _osso(o + 2))


func _pose_andar(dt: float) -> void:
	fase = fposmod(fase + vel * dt / PASSADA, 1.0)
	var a := clampf(vel / VEL, 0.0, 1.0)
	var f := TAU * fase
	_gira(QUADRIL, -0.03 * a, sin(f) * -0.07 * a, cos(f * 1.0) * 0.02 * a)
	_gira(COLUNA, -0.02, sin(f) * 0.09 * a)
	_gira(PEITO, 0.0, sin(f) * 0.07 * a)
	_cabeca(0.02, 0.4)
	_fk(0, MAO_D)
	var y := INF
	for lado in [-1, 1]:
		var q := f + (PI if lado > 0 else 0.0)
		# apoio: coxa vai de frente para tras; no ar, o joelho dobra e a perna volta
		var coxa := (cos(q) * 0.4 + 0.06) * a
		var joelho := (0.08 + 0.95 * pow(maxf(0.0, sin(q - PI + 0.45)), 1.4)) * a + 0.05
		var ponta := 0.55 * maxf(0.0, sin(q - PI + 1.05)) * maxf(0.0, -cos(q)) * a - 0.18 * maxf(0.0, cos(q)) * maxf(0.0, -sin(q) + 0.4) * a
		y = minf(y, _perna(lado, coxa, joelho, ponta))
		_solto(lado, -cos(q) * 0.42 * a)
	raiz.y -= y


func _pose_sentar(resp: float) -> void:
	var alto := SENTADO + 0.09
	raiz = Vector3(0, alto - juntas[QUADRIL].y + 0.02, 0.1)
	_gira(QUADRIL, 0.1)
	_gira(COLUNA, -0.24 + resp)
	_gira(PEITO, -0.16 + resp)
	_cabeca(0.18)
	_fk(0, MAO_D)
	for lado in [-1, 1]:
		var o := COXA_E if lado < 0 else COXA_D
		# joelho a frente, pe no chao
		var hl := _osso(o + 1).length()
		var pl := _osso(o + 2).length()
		var chao := pos[o].y - juntas[PE_E].y
		var dx: float = 0.52 + 0.04 * lado * sin(hash(id))
		var c := minf(Vector2(chao, dx).length(), (hl + pl) * 0.99)
		var ang := atan2(dx, chao)
		var ac := acos(clampf((hl * hl + c * c - pl * pl) / (2.0 * hl * c), -1.0, 1.0))
		var aj := PI - acos(clampf((hl * hl + pl * pl - c * c) / (2.0 * hl * pl), -1.0, 1.0))
		_gira(o, ang + ac - 0.1, 0.0, 0.13 * lado)
		_gira(o + 1, -aj)
		_gira(o + 2, -(ang + ac - aj))
		_fk(o, o + 2)
		var mao := pos[o + 1] + Vector3(-0.05 * lado, 0.1, 0.1)
		if conversando and lado > 0:
			mao += Vector3(0.02, 0.16 + 0.07 * sin(t * 2.6), -0.02)
		_mao(lado, mao, Vector3(lado * 0.8, -0.2, 0.5))


func _pose_deitar(resp: float) -> void:
	for o in [QUADRIL, COLUNA]:
		_gira(o, resp * 0.5)
	_gira(PEITO, resp)
	_gira(PESCOCO, 0.12)
	_gira(CABECA, 0.12, 0.25)
	_fk(0, MAO_D)
	for lado in [-1, 1]:
		_gira(COXA_E if lado < 0 else COXA_D, 0.05, 0, 0.04 * lado)
		_gira(PERNA_E if lado < 0 else PERNA_D, -0.1)
		_gira(PE_E if lado < 0 else PE_D, -0.35)
		_mao(lado, Vector3(0.06 * lado, pos[PEITO].y - 0.16, -0.2), Vector3(lado, -0.2, 0.2))


## Enxada e machado: `s` vai de erguido (0) a cravado (1).
func _pose_golpe(enxada: bool) -> void:
	var c := fmod(t / (2.1 if enxada else 2.7), 1.0)
	if c > 0.76 and not _bateu and vila.som:
		vila.som.tocar_em("passo_terra" if enxada else "machado", global_position + Vector3(0, 0.5, 0), -3.0 if enxada else -8.0, 0.75 if enxada else 1.0)
	_bateu = c > 0.76
	var s := 1.0 - smoothstep(0.12, 0.5, c) if c < 0.62 else pow(smoothstep(0.62, 0.78, c), 1.6)
	var de := Vector3(0.0, 1.12, -0.24) if enxada else Vector3(0.0, 1.34, -0.3)
	var ate := Vector3(0.0, 0.88, -0.34) if enxada else Vector3(0.0, 0.84, -0.42)
	var da := Vector3(0, 0.7, -0.71) if enxada else Vector3(0, 0.75, 0.66)
	var db := Vector3(0, -0.66, -0.75) if enxada else Vector3(0, -0.45, -0.89)
	var eixo := Vector3.RIGHT
	var d := da.rotated(eixo, -da.angle_to(db) * s)
	var cabo := de.lerp(ate, s)
	var curva := lerpf(0.06, -0.42 if enxada else -0.5, s)
	_gira(QUADRIL, curva * 0.4)
	_gira(COLUNA, curva * 0.45, 0.12)
	_gira(PEITO, curva * 0.35, 0.08)
	_cabeca(-curva * 0.2 - 0.18, 0.0)
	_fk(0, MAO_D)
	var y := minf(_perna(-1, 0.28 + s * 0.12, 0.3 + s * 0.2, 0.0, 0.08), _perna(1, -0.16, 0.12 + s * 0.12, 0.0, 0.08))
	raiz.y -= y
	_fk(0, MAO_D)
	_mao(1, cabo + d * (0.5 if enxada else lerpf(0.48, 0.24, s)), Vector3(0.8, -0.5, 0.3))
	_mao(-1, cabo + d * 0.08, Vector3(-0.8, -0.5, 0.3))
	var bx := Vector3.RIGHT
	ferramenta.transform = Transform3D(Basis(bx, d, bx.cross(d)), cabo + Vector3(0, -0.02, -0.05))


func _pose_aticar(resp: float) -> void:
	_gira(QUADRIL, -0.12)
	_gira(COLUNA, -0.18 + resp)
	_gira(PEITO, -0.1)
	_cabeca(-0.12, 0.0)
	_fk(0, MAO_D)
	raiz.y -= minf(_perna(-1, 0.3, 0.3, 0.0, 0.06), _perna(1, -0.05, 0.12, 0.0, 0.06))
	_fk(0, MAO_D)
	var m := Vector3(0.16 + 0.05 * sin(t * 1.7), 0.92, -0.38 + 0.06 * sin(t * 2.3))
	_mao(1, m, Vector3(0.8, -0.4, 0.5))
	_mao(-1, pos[COXA_E] + Vector3(-0.08, 0.02, -0.12), Vector3(-1, 0.1, 0.5))
	var d := (Vector3(0.0, 0.5, -1.15) - m).normalized()
	var bx := d.cross(Vector3.FORWARD).normalized()
	ferramenta.transform = Transform3D(Basis(bx, d, bx.cross(d)), m - d * 0.1 + Vector3(0, -0.03, -0.04))
