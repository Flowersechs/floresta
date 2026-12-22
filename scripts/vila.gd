class_name Vila
extends Node3D
## Uma vila: casas em volta de uma praca, horta, banca, poco e moradores com rotina.
## O relevo nao muda: as casas tem alicerce de pedra e o lugar e escolhido por ser plano.

const RAIO := 23.0
const NOMES := ["Vale Sereno", "Pedra Clara", "Três Pinheiros"]
const CELA := 0.5
const LADO := 100

var terreno: Terreno
var obra: Construcao
var ciclo: Ciclo
var indice := 0
var centro := Vector3.ZERO
var som: Som
var chove := false
var festa := false
var enfeite: Node3D
var casas := []            # {xf, inv, nx, porta (mundo), folha, aberta, camas: [Transform3D]}
var solidos := []          # Vector3(x, z, raio)
var lugares := {}          # nome -> [{p, rumo, pose}]
var moradores: Array[Morador] = []
var grade := AStarGrid2D.new()
var limpas: Array[Vector3] = []
var luzes := []            # [OmniLight3D, "rua" | "casa" | "fogo"]
var r := RandomNumberGenerator.new()
static var mat_vidro: StandardMaterial3D
static var mat_brasa: StandardMaterial3D
static var mat_chama: StandardMaterial3D
static var mat_fumaca: StandardMaterial3D


## Procura lugares planos e secos, longe do comeco, do lago, das cavernas e do que o jogador ja fez.
static func procurar(t: Terreno, semente: int, qtd: int, evitar: Array) -> Array:
	var rr := RandomNumberGenerator.new()
	rr.seed = semente * 77 + 3
	var notas := []
	for i in 2600:
		# meio metro exato: o numero volta igual do arquivo salvo, e a vila se monta igual
		var x := snappedf(rr.randf_range(-182, 182), 0.5)
		var z := snappedf(rr.randf_range(-182, 182), 0.5)
		if Vector2(x, z).length() < 78.0:
			continue
		var ruim := false
		for e in evitar:
			if Vector2(x - e.x, z - e.y).length() < e.z:
				ruim = true
				break
		if ruim:
			continue
		var baixo := INF
		var alto := -INF
		var incl := 0.0
		for a in 12:
			for d: float in [0.0, 6.0, 12.0, 18.0]:
				var p := Vector2(x, z) + Vector2.from_angle(a * TAU / 12) * d
				var h := t.altura(p.x, p.y)
				baixo = minf(baixo, h)
				alto = maxf(alto, h)
				incl = maxf(incl, 1.0 - t.normal(p.x, p.y).y)
		if baixo < Terreno.NIVEL_AGUA + 0.8:
			continue
		notas.append([alto - baixo + incl * 30.0, x, z])
	notas.sort_custom(func(a, b): return a[0] < b[0])
	var saida := []
	for minimo: float in [130.0, 95.0, 60.0]:
		for n in notas:
			if saida.size() >= qtd:
				return saida
			if saida.all(func(s): return Vector2(s[0] - n[1], s[1] - n[2]).length() > minimo):
				saida.append([n[1], n[2]])
	return saida


## Junta varias malhas em uma so, uma superficie por material: poucas chamadas de desenho.
static func assar(lista: Array) -> ArrayMesh:
	var por := {}
	for it in lista:
		var m: Mesh = it[0]
		for s in m.get_surface_count():
			var mat: Material = it[2].get(s, m.surface_get_material(s)) if it.size() > 2 else m.surface_get_material(s)
			if not por.has(mat):
				por[mat] = SurfaceTool.new()
				por[mat].begin(Mesh.PRIMITIVE_TRIANGLES)
			por[mat].append_from(m, s, it[1])
	var saida: ArrayMesh = null
	for mat in por:
		por[mat].set_material(mat)
		saida = por[mat].commit(saida)
	return saida


static func _xf(x: float, y: float, z: float, graus := 0.0, esc := 1.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(graus)).scaled(Vector3.ONE * esc), Vector3(x, y, z))


func montar(t: Terreno, o: Construcao, c: Ciclo, i: int, x: float, z: float) -> void:
	terreno = t
	obra = o
	ciclo = c
	indice = i
	centro = Vector3(x, t.altura(x, z), z)
	r.seed = int(x * 13.0) + int(z * 7.0) + i
	if mat_vidro == null:
		mat_vidro = StandardMaterial3D.new()
		mat_vidro.albedo_color = Color(0.12, 0.14, 0.15, 0.55)
		mat_vidro.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat_vidro.emission_enabled = true
		mat_vidro.emission = Color(1.0, 0.62, 0.28)
		mat_vidro.roughness = 0.2
	_casas()
	_praca()
	_horta()
	_oficio()
	_chao()
	_navegacao()


func _altura(p: Vector3) -> float:
	return terreno.altura(p.x, p.z)


# ---------- casas ----------

func _planta(nx: int) -> Array:
	var l := []
	var cx := (nx - 1) * 1.5
	var poe := func(t: String, x: float, y: float, z: float, g := 0.0):
		l.append([t, _xf(x - cx, y, z - 1.5, g)])
	for i in nx:
		for k in 2:
			poe.call("fundacao", i * 3, 0, k * 3)
		poe.call("porta" if i == nx - 1 else "janela", i * 3, 0, 4.5)
		poe.call("janela" if i % 2 == 0 else "parede", i * 3, 0, -1.5)
		poe.call("telhado", i * 3, 2.7, -1.5)
		poe.call("telhado", i * 3, 2.7, 4.5, 180)
	for k in 2:
		poe.call("parede" if k else "janela", -1.5, 0, k * 3, 90)
		poe.call("parede", nx * 3 - 1.5, 0, k * 3, 90)
	for lado in [-1.5, nx * 3 - 1.5]:
		poe.call("empena", lado, 2.7, 0, -90)
		poe.call("empena", lado, 2.7, 3, 90)
	return l


func _casas() -> void:
	var n := 4
	var giro := r.randf() * TAU
	var usados := []
	for i in n:
		var nx := 3 if i % 2 == 0 else 2
		var melhor := INF
		var xf := Transform3D()
		# prova posicoes no anel e fica com a mais plana que nao encosta nas outras
		for a in 14:
			for d: float in [13.0, 14.5, 16.0]:
				var ang := giro + (i + a / 14.0 - 0.5) * TAU / (n + 0.9)
				var p := centro + Vector3(cos(ang), 0, sin(ang)) * d
				if usados.any(func(u): return u.distance_to(p) < 11.0):
					continue
				var b := Basis(Vector3.UP, atan2(centro.x - p.x, centro.z - p.z))
				var alto := -INF
				var baixo := INF
				for qx: float in [-1.0, 0.0, 1.0]:
					for qz: float in [-1.0, 0.0, 1.0]:
						var h := _altura(p + b * Vector3(qx * nx * 1.5, 0, qz * 3.0))
						alto = maxf(alto, h)
						baixo = minf(baixo, h)
				var frente := _altura(p + b * Vector3((nx - 1) * 1.5, 0, 4.0))
				var nota := (alto - baixo) + maxf(0.0, alto - frente) * 1.5 + (6.0 if alto - baixo > 1.5 else 0.0)
				if nota < melhor:
					melhor = nota
					xf = Transform3D(b, Vector3(p.x, alto + 0.16, p.z))
		if melhor == INF:
			continue
		usados.append(Vector3(xf.origin.x, centro.y, xf.origin.z))
		_casa(xf, nx, i)


func _casa(xf: Transform3D, nx: int, i: int) -> void:
	var lista := []
	var corpo := StaticBody3D.new()
	corpo.transform = xf
	var vidros := []
	var px := (nx - 1) * 1.5   # x da porta
	for p in _planta(nx):
		lista.append([obra.malhas[p[0]], p[1]])
		for c in Construcao._caixas(p[0]):
			obra._colisao(corpo, c[0], p[1] * c[1])
		if p[0] == "janela":
			vidros.append(p[1])
	# chamine de pedra por fora da parede, com a lareira por dentro
	var ch := Malha.new()
	var lx := -nx * 1.5 - 0.42
	ch.caixa(Vector3(0.75, 3.4, 1.3), Transform3D(Basis(), Vector3(lx, 0.5, 1.5)), 0.6)
	ch.caixa(Vector3(0.6, 4.0, 0.75), Transform3D(Basis(), Vector3(lx, 3.7, 1.5)), 0.6)
	ch.caixa(Vector3(0.72, 0.16, 0.87), Transform3D(Basis(), Vector3(lx, 5.72, 1.5)), 0.6)
	# lareira: base, laterais e coifa em volta de uma boca com brasa
	var dx := -nx * 1.5 + 0.36
	ch.caixa(Vector3(0.6, 0.16, 1.4), Transform3D(Basis(), Vector3(dx, 0.08, 1.5)), 0.6)
	for lado: float in [-0.52, 0.52]:
		ch.caixa(Vector3(0.46, 0.85, 0.3), Transform3D(Basis(), Vector3(dx - 0.05, 0.55, 1.5 + lado)), 0.6)
	ch.caixa(Vector3(0.5, 0.26, 1.42), Transform3D(Basis(), Vector3(dx - 0.03, 1.08, 1.5)), 0.6)
	ch.caixa(Vector3(0.38, 2.6, 0.9), Transform3D(Basis(), Vector3(dx - 0.09, 2.45, 1.5)), 0.6)
	var br := Malha.new()
	for k in 4:
		br.tubo([Vector3(dx - 0.05 + 0.04 * k, 0.21 + 0.05 * (k % 2), 1.28), Vector3(dx - 0.1 + 0.05 * k, 0.23, 1.72)], [0.05, 0.045], 7, 1.0, 0.8, true)
	lista.append([br.pronta(brasa()), Transform3D()])
	obra._colisao(corpo, Vector3(0.6, 2.0, 1.45), Transform3D(Basis(), Vector3(dx, 1.0, 1.5)))
	# degraus na porta, conforme a altura do alicerce
	var chao_fora := _altura(xf * Vector3(px, 0, 3.9))
	var sobe := xf.origin.y - chao_fora
	var degraus := 1
	while degraus < 9 and _altura(xf * Vector3(px, 0, 3.2 + degraus * 0.34)) < xf.origin.y - degraus * 0.24 - 0.08:
		degraus += 1
	for k in degraus:
		var y := -0.5 - k * 0.24 - 0.12
		ch.caixa(Vector3(1.5, 1.0, 0.36), Transform3D(Basis(), Vector3(px, y, 3.2 + k * 0.34)), 0.7)
	obra._colisao(corpo, Vector3(1.4, 2.9, 1.3), Transform3D(Basis(), Vector3(lx, 0.7, 1.5)))
	# rampa invisivel sobre os degraus: ninguem tropeca
	var comp := degraus * 0.34 + 0.25
	var ang := atan2(degraus * 0.24, comp)
	obra._colisao(corpo, Vector3(1.5, 0.2, Vector2(comp, degraus * 0.24).length() + 0.9), Transform3D(Basis(Vector3.RIGHT, ang), Vector3(px, -degraus * 0.12 - 0.1, 3.03 + comp * 0.5) + Vector3(0, -sin(ang), cos(ang)) * 0.4))
	lista.append([ch.pronta(obra.malhas.fornalha.surface_get_material(0)), Transform3D()])
	# mobilia
	var camas := []
	for k in (2 if nx == 3 else 1):
		var cx := _xf(-nx * 1.5 + 0.95 + k * 1.5, 0, -1.7)
		lista.append([obra.malhas.cama, cx])
		camas.append(xf * cx)
		for c in Construcao._caixas("cama"):
			obra._colisao(corpo, c[0], cx * c[1])
	obra._colisao(corpo, Vector3(1.45, 0.76, 0.7), Transform3D(Basis(), Vector3(px - 0.2, 0.38, -2.2)))
	obra._colisao(corpo, Vector3(0.75, 1.3 + sobe, 0.75), Transform3D(Basis(), Vector3(px - 1.37, 0.45 - sobe * 0.5, 3.68)))
	lista.append([Floresta.malhas_glb("WoodenTable_01")[0], _xf(px - 0.2, 0, -2.2, 0, 1.0).scaled_local(Vector3(0.8, 1.35, 1.1))])
	lista.append([Floresta.malhas_glb("Shelf_01")[0], _xf(nx * 1.5 - 0.2, 0, -0.3, -90)])
	lista.append([Floresta.malhas_glb("jug_01")[0], _xf(px - 0.5, 0.745, -2.2, 40)])
	lista.append([Floresta.malhas_glb("brass_pot_01")[0], _xf(px + 0.1, 0.745, -2.25, 10)])
	for k in 3:
		lista.append([Floresta.malhas_glb(["jug_01", "wicker_basket_01", "brass_pot_01"][(i + k) % 3])[0], _xf(nx * 1.5 - 0.33, [0.42, 0.85, 1.28][k], -0.3 + 0.12 * k, 70 * k, 0.8)])
	for m in Floresta.malhas_glb("wooden_stool_01"):
		lista.append([m, _xf(px - 0.1, 0, -1.5, 20)])
	var tem_barril := i % 2 == 0
	if tem_barril:
		for m in Floresta.malhas_glb("wine_barrel_01"):
			lista.append([m, _xf(px - 1.35, -sobe + 0.05, 3.75, 40 * i)])
		solidos.append(_raio(xf * Vector3(px - 1.35, 0, 3.75), 0.55))
	else:
		for m in Floresta.malhas_glb("wooden_crate_01"):
			lista.append([m, _xf(px - 1.4, -sobe + 0.05, 3.6, 12)])
			lista.append([m, _xf(px - 1.35, -sobe + 0.38, 3.6, 35, 0.8)])
		solidos.append(_raio(xf * Vector3(px - 1.4, 0, 3.6), 0.6))
	var v := Malha.new()
	for w: Transform3D in vidros:
		for lado: float in [1.0, -1.0]:
			var pts := []
			for q: Vector2 in [Vector2(-0.52, 0.98), Vector2(0.52, 0.98), Vector2(0.52, 1.87), Vector2(-0.52, 1.87)]:
				pts.append(w * Vector3(q.x, q.y, 0.01 * lado))
			v.quad(pts, w.basis.z * lado, [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])
	var mi := MeshInstance3D.new()
	mi.mesh = assar(lista)
	mi.visibility_range_end = 210.0
	corpo.add_child(mi)
	var mv := MeshInstance3D.new()
	mv.mesh = v.pronta(mat_vidro)
	mv.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mv.visibility_range_end = 160.0
	corpo.add_child(mv)
	# porta que abre sozinha para os moradores e com E para o jogador
	var folha := StaticBody3D.new()
	folha.position = Vector3(px - 0.47, 0, 3.0)
	var fm := MeshInstance3D.new()
	fm.mesh = obra.malha_folha_porta
	fm.visibility_range_end = 120.0
	folha.add_child(fm)
	obra._colisao(folha, Vector3(0.94, 2.04, 0.08), Transform3D(Basis(), Vector3(0.47, 1.04, 0)))
	corpo.add_child(folha)
	var dentro := OmniLight3D.new()
	dentro.light_color = Color(1.0, 0.66, 0.36)
	dentro.omni_range = 8.0
	dentro.position = Vector3(-nx * 1.5 + 1.3, 1.1, 1.5)
	corpo.add_child(dentro)
	_luz(dentro, "casa", 26.0)
	corpo.add_child(_fumaca(Vector3(lx, 5.85, 1.5)))
	add_child(corpo)
	var casa := {xf = xf, inv = xf.affine_inverse(), nx = nx, px = px, porta = xf * Vector3(px, 0, 3.0), folha = folha, aberta = false, fecha = 0.0, camas = camas, degrau = 3.0 + comp, sobe = sobe}
	folha.set_meta("porta_vila", [self, casas.size()])
	casas.append(casa)
	for q: float in [-1.0, 1.0]:
		limpas.append(_raio(xf * Vector3(q * (nx * 1.5 - 1.5), 0, 0), 3.6))
	limpas.append(_raio(xf * Vector3(px, 0, 4.0), 1.6))


func _luz(l: OmniLight3D, tipo: String, some: float) -> void:
	l.distance_fade_enabled = true
	l.distance_fade_begin = some
	l.distance_fade_length = some * 0.25
	luzes.append([l, tipo])


func _fogo(no: Node3D, onde := Vector3.ZERO, tam := 1.0) -> void:
	obra._fogo(no, onde, tam)
	_luz(no.get_node("Luz"), "fogo", 55.0)
	no.get_child(1).visibility_range_end = 90.0


func _raio(p: Vector3, raio: float) -> Vector3:
	return Vector3(p.x, p.z, raio)


func _fumaca(p: Vector3) -> CPUParticles3D:
	var f := CPUParticles3D.new()
	f.position = p
	f.amount = 22
	f.lifetime = 9.0
	f.preprocess = 9.0
	f.direction = Vector3(0.25, 1, 0.1)
	f.spread = 6.0
	f.gravity = Vector3(0.06, 0.02, 0.02)
	f.initial_velocity_min = 1.1
	f.initial_velocity_max = 1.6
	var c := Curve.new()
	c.max_value = 6.0
	c.add_point(Vector2(0, 0.6))
	c.add_point(Vector2(1, 5.0))
	f.scale_amount_curve = c
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.12, 1.0])
	g.colors = PackedColorArray([Color(0.75, 0.76, 0.78, 0.0), Color(0.75, 0.76, 0.78, 0.3), Color(0.8, 0.82, 0.85, 0.0)])
	f.color_ramp = g
	var q := QuadMesh.new()
	q.size = Vector2(0.75, 0.75)
	if mat_fumaca != null:
		q.material = mat_fumaca
		f.mesh = q
		f.visibility_range_end = 260.0
		return f
	var m := StandardMaterial3D.new()
	mat_fumaca = m
	m.billboard_keep_scale = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	var gr := Gradient.new()
	gr.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	gt.gradient = gr
	m.albedo_texture = gt
	q.material = m
	f.mesh = q
	f.visibility_range_end = 260.0
	return f


# ---------- praca, horta e oficio ----------

func _lugar(nome: String, p: Vector3, rumo: float, pose: String) -> void:
	if not lugares.has(nome):
		lugares[nome] = []
	lugares[nome].append({p = Vector3(p.x, _altura(p), p.z), rumo = rumo, pose = pose})


static func rumo_de(d: Vector3) -> float:
	return atan2(-d.x, -d.z)


func _por(lista: Array, malhas: Array, p: Vector3, graus := 0.0, esc := 1.0, dy := 0.0) -> void:
	p.y = _altura(p) + dy
	for m in malhas:
		lista.append([m, _xf(p.x, p.y, p.z, graus, esc)])


func _praca() -> void:
	var l := []
	# fogueira com troncos para sentar
	var fogo := Node3D.new()
	fogo.position = centro + Vector3(0, 0.1, 0)
	add_child(fogo)
	_fogo(fogo)
	_por(l, [obra.malhas.fogueira], centro, 0, 1.15, 0.05)
	solidos.append(_raio(centro, 1.1))
	var tora: Material = obra.malhas.cerca.surface_get_material(0)
	var tm := Malha.new()
	tm.tubo([Vector3(-0.95, 0.2, 0), Vector3(0.95, 0.2, 0)], [0.23, 0.21], 10, 1.0, 0.8, true)
	var tronco := tm.pronta(tora)
	for i in 4:
		var a := i * TAU / 4 + 0.4
		var d := Vector3(cos(a), 0, sin(a))
		var p := centro + d * 2.4
		_por(l, [tronco], p, rad_to_deg(PI * 0.5 - a), 1.0)
		solidos.append(_raio(p, 0.55))
		_caixote(p, Vector3(1.9, 0.44, 0.44), PI * 0.5 - a)
		for lado: float in [-0.45, 0.45]:
			_lugar("fogo", p + d.cross(Vector3.UP) * lado - d * 0.05, rumo_de(-d), "sentar")
			lugares.fogo.back().p.y = _altura(p)   # quem senta segue a altura do tronco
	# poco
	var a0 := r.randf() * TAU
	var pp := _vago(a0, 6.0, 9.0, 1.7)
	var pm := Malha.new()
	for k in 10:
		var a := k * TAU / 10
		for y in 2:
			pm.caixa(Vector3(0.5, 0.42, 0.26), Transform3D(Basis(Vector3.UP, -a + PI * 0.5 + y * 0.05), Vector3(cos(a + y * 0.3), 0.12 + y * 0.42, sin(a + y * 0.3)) * Vector3(0.75, 1, 0.75)), 0.9)
	var mm := Malha.new()
	for lado: float in [-0.95, 0.95]:
		mm.tubo([Vector3(lado, -0.2, 0), Vector3(lado, 2.1, 0)], [0.07, 0.06], 7, 1, 0.8, true)
	mm.tubo([Vector3(-1.05, 1.75, 0), Vector3(1.05, 1.75, 0)], [0.06, 0.06], 7, 1, 0.8, true)
	mm.tubo([Vector3(0, 1.72, 0), Vector3(0, 1.12, 0)], [0.012, 0.012], 5, 1, 0.8)
	var tp := Malha.new()
	for lado: float in [-1.0, 1.0]:
		tp.caixa(Vector3(2.5, 0.1, 1.0), Transform3D(Basis(Vector3.RIGHT, lado * 0.62), Vector3(0, 2.3, lado * 0.38)), 0.6)
	var agua := Malha.new()
	agua.caixa(Vector3(1.0, 0.02, 1.0), Transform3D(Basis(), Vector3(0, 0.45, 0)), 1.0)
	var ma := StandardMaterial3D.new()
	ma.albedo_color = Color(0.02, 0.03, 0.035)
	ma.roughness = 0.1
	var graus := rad_to_deg(atan2(centro.x - pp.x, centro.z - pp.z))
	_por(l, [tp.pronta(obra.malhas.telhado.surface_get_material(0)), mm.pronta(tora), pm.pronta(obra.malhas.fornalha.surface_get_material(0)), agua.pronta(ma)], pp, graus)
	_por(l, Floresta.malhas_glb("wooden_bucket_01"), pp, graus, 1.0, 0.84)
	_cilindro(pp, 1.0, 1.0)
	solidos.append(_raio(pp, 1.35))
	_lugar("poco", pp + (centro - pp).normalized() * 1.75, rumo_de(pp - centro), "parado")
	# postes com lampiao
	var lamp := poste(tora)
	for i in 3:
		var p := _vago(a0 + 1.0 + i * TAU / 3, 8.0, 10.5, 0.6)
		var g := rad_to_deg(atan2(centro.x - p.x, centro.z - p.z)) - 90.0
		_por(l, [lamp], p, g)
		var ll := luz_poste()
		ll.position = Vector3(p.x, _altura(p), p.z)
		ll.rotation.y = deg_to_rad(g)
		add_child(ll)
		_luz(ll.get_child(0), "rua", 50.0)
		_cilindro(p, 0.09, 2.3)
		solidos.append(_raio(p, 0.35))
	_malhar(l)


static func poste(tora: Material) -> ArrayMesh:
	var m := Malha.new()
	m.tubo([Vector3(0, -0.4, 0), Vector3(0, 2.35, 0)], [0.07, 0.055], 7, 1, 0.8, true)
	m.tubo([Vector3(-0.05, 2.2, 0), Vector3(0.5, 2.25, 0)], [0.04, 0.035], 6, 1, 0.8, true)
	var l := [[m.pronta(tora), Transform3D()]]
	for q in Floresta.malhas_glb("wooden_lantern_01"):
		var vidro := {}
		for i in q.get_surface_count():
			var ms := q.surface_get_material(i)
			if i == 1 or ms is BaseMaterial3D and ms.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				vidro[i] = chama()
		l.append([q, Transform3D(Basis(), Vector3(0.42, 1.86, 0)), vidro])
	return assar(l)


## Chama e luz de um poste: acende sozinha ao anoitecer (material e grupo seguem a hora).
static func luz_poste() -> Node3D:
	var no := Node3D.new()
	var luz := OmniLight3D.new()
	luz.light_color = Color(1.0, 0.68, 0.36)
	luz.omni_range = 8.5
	luz.position = Vector3(0.42, 1.98, 0)
	luz.add_to_group("lampiao")
	no.add_child(luz)
	return no


static func brasa() -> StandardMaterial3D:
	if mat_brasa == null:
		mat_brasa = StandardMaterial3D.new()
		mat_brasa.albedo_color = Color(0.16, 0.08, 0.05)
		mat_brasa.emission_enabled = true
		mat_brasa.emission = Color(1.0, 0.28, 0.06)
		mat_brasa.emission_energy_multiplier = 1.4
	return mat_brasa


static func chama() -> StandardMaterial3D:
	if mat_chama == null:
		mat_chama = StandardMaterial3D.new()
		mat_chama.albedo_color = Color(1.0, 0.8, 0.5, 0.9)
		mat_chama.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat_chama.emission_enabled = true
		mat_chama.emission = Color(1.0, 0.62, 0.28)
	return mat_chama


## Ponto no anel que nao encosta em casa nem em outra coisa da vila.
func _vago(ang: float, de: float, ate: float, raio: float) -> Vector3:
	for i in 80:
		var a := ang + (i / 80.0) * TAU * (1 if i % 2 else -1)
		var p := centro + Vector3(cos(a), 0, sin(a)) * r.randf_range(de, ate)
		if _cabe(p, raio):
			p.y = _altura(p)
			return p
	return centro + Vector3(cos(ang), 0, sin(ang)) * ate


func _cabe(p: Vector3, raio: float) -> bool:
	for s in solidos:
		if Vector2(s.x - p.x, s.y - p.z).length() < s.z + raio + 0.5:
			return false
	for c in casas:
		var q: Vector3 = c.inv * p
		if absf(q.x) < c.nx * 1.5 + raio + 1.1 and absf(q.z) < 3.0 + raio + 0.6:
			return false
		if absf(q.x - c.px) < raio + 0.8 and q.z > 0.0 and q.z < c.degrau + 1.0 + raio:
			return false
	return true


func _cilindro(p: Vector3, raio: float, alto: float) -> void:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var f := CylinderShape3D.new()
	f.radius = raio
	f.height = alto
	cs.shape = f
	b.add_child(cs)
	b.position = Vector3(p.x, _altura(p) + alto * 0.5, p.z)
	add_child(b)


func _caixote(p: Vector3, tam: Vector3, giro: float) -> void:
	var b := StaticBody3D.new()
	b.transform = Transform3D(Basis(Vector3.UP, giro), Vector3(p.x, _altura(p) + tam.y * 0.5, p.z))
	obra._colisao(b, tam, Transform3D())
	add_child(b)


func _malhar(l: Array, some := 130.0) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = assar(l)
	mi.visibility_range_end = some + 40.0
	add_child(mi)


func _horta() -> void:
	var l := []
	var p0 := _vago(r.randf() * TAU, 9.5, 19.0, 3.4)
	var g := atan2(centro.x - p0.x, centro.z - p0.z)
	var b := Basis(Vector3.UP, g)
	var terra := StandardMaterial3D.new()
	terra.albedo_texture = load("res://assets/tex/terra_arada.jpg")
	terra.albedo_color = Color(0.5, 0.44, 0.4)
	var m := Malha.new()
	var culturas := Itens.CULTURAS.keys()
	for f in 4:
		var z := -1.8 + f * 1.2
		for k in 6:   # leira que acompanha o relevo
			var a := p0 + b * Vector3(-2.4 + k * 0.8, 0, z)
			var e := p0 + b * Vector3(-1.6 + k * 0.8, 0, z)
			a.y = _altura(a) - 0.13
			e.y = _altura(e) - 0.13
			m.tubo([a, e], [0.3, 0.3], 8, 1.0, 0.8, true)
		for k in 6:
			var q := p0 + b * Vector3(-2.0 + k * 0.8, 0, z)
			q.y = _altura(q) + 0.13
			var no := Roca.pe(culturas[(f + indice) % 5], (k + f) % 3 != 0)
			no.position = q
			no.rotation.y = r.randf() * TAU
			no.scale = Vector3.ONE * 0.62
			no.visibility_range_end = 60.0
			add_child(no)
		_lugar("horta", p0 + b * Vector3(-1.4 + f * 0.9, 0, z + 0.62), g + PI, "lavrar")
	l.append([m.pronta(terra), Transform3D()])
	for lado in 4:
		var c := b * Basis(Vector3.UP, lado * PI * 0.5)
		for k: float in [-1.45, 1.45]:
			if lado == 0 and k > 0:
				continue   # entrada, virada para a praca
			var q := p0 + c * Vector3(k, 0, 2.95)
			l.append([obra.malhas.cerca, Transform3D(c, Vector3(q.x, _altura(q), q.z))])
			_caixote(q, Vector3(3.1, 1.2, 0.16), c.get_euler().y)
			for s: float in [-1.0, 0.0, 1.0]:
				solidos.append(_raio(q + c.x * s, 0.35))
	limpas.append(_raio(p0, 3.7))
	_malhar(l)


func _oficio() -> void:
	var l := []
	var tora: Material = obra.malhas.cerca.surface_get_material(0)
	# banca de trocas: balcao, toldo de palha, caixotes e cestos
	var p := _vago(r.randf() * TAU, 6.5, 11.0, 2.2)
	var g := atan2(centro.x - p.x, centro.z - p.z)
	var b := Basis(Vector3.UP, g)
	var y := _altura(p)
	var ver := func(malhas: Array, x: float, dy: float, z: float, gr := 0.0, esc := Vector3.ONE):
		for m in malhas:
			l.append([m, Transform3D(b * Basis(Vector3.UP, deg_to_rad(gr)).scaled(esc), Vector3(p.x, y, p.z) + b * Vector3(x, dy, z))])
	for x: float in [-0.75, 0.75]:
		ver.call(Floresta.malhas_glb("WoodenTable_01"), x, -0.04, 0.35, 0, Vector3(0.82, 1.55, 1.1))
	var m := Malha.new()
	for x: float in [-1.55, 1.55]:
		m.tubo([Vector3(x, -0.5, 0.85), Vector3(x, 2.15, 0.85)], [0.06, 0.055], 7, 1, 0.8, true)
		m.tubo([Vector3(x, -0.5, -0.95), Vector3(x, 2.65, -0.95)], [0.06, 0.055], 7, 1, 0.8, true)
	m.tubo([Vector3(-1.75, 2.15, 0.85), Vector3(1.75, 2.15, 0.85)], [0.05, 0.05], 6, 1, 0.8, true)
	m.tubo([Vector3(-1.75, 2.65, -0.95), Vector3(1.75, 2.65, -0.95)], [0.05, 0.05], 6, 1, 0.8, true)
	var t := Malha.new()
	t.caixa(Vector3(3.8, 0.14, 2.6), Transform3D(Basis(Vector3.RIGHT, 0.27), Vector3(0, 2.52, -0.05)), 0.6)
	ver.call([m.pronta(tora), t.pronta(obra.malhas.telhado.surface_get_material(0))], 0, 0, 0)
	var tampo := 0.815
	ver.call(Floresta.malhas_glb("wicker_basket_01"), -1.1, tampo, 0.35, 10, Vector3.ONE * 1.2)
	ver.call(Floresta.malhas_glb("wicker_basket_01"), 0.35, tampo, 0.3, 80, Vector3.ONE * 1.2)
	ver.call(Floresta.malhas_glb("jug_01"), 1.15, tampo, 0.35, 30)
	ver.call(Floresta.malhas_glb("brass_pot_01"), 0.85, tampo, 0.2, 0)
	for k in 5:
		ver.call(Floresta.malhas_glb("yellow_onion"), -1.2 + (k % 3) * 0.09, tampo + 0.05 + (k / 3) * 0.05, 0.3 + (k % 2) * 0.09, k * 50)
		ver.call(Floresta.malhas_glb("sweet_potato"), 0.27 + (k % 3) * 0.08, tampo + 0.05 + (k / 3) * 0.04, 0.27 + (k % 2) * 0.09, k * 70, Vector3.ONE * 0.8)
	ver.call(Floresta.malhas_glb("wooden_crate_01"), -1.1, 0, -0.75, 8)
	ver.call(Floresta.malhas_glb("wine_barrel_01"), 1.15, 0, -0.7, 8)
	var cb := StaticBody3D.new()
	cb.transform = Transform3D(b, Vector3(p.x, y, p.z))
	obra._colisao(cb, Vector3(3.0, 1.0, 0.7), Transform3D(Basis(), Vector3(0, 0.45, 0.35)))
	add_child(cb)
	for x: float in [-1.2, -0.4, 0.4, 1.2]:
		solidos.append(_raio(p + b * Vector3(x, 0, 0.35), 0.45))
	for x: float in [-1.2, 1.2]:
		solidos.append(_raio(p + b * Vector3(x, 0, -0.75), 0.45))
	limpas.append(_raio(p, 2.3))
	_lugar("banca", p + b * Vector3(0, 0, -0.45), g + PI, "parado")
	# lenha: cepo, machado e pilha de toras
	var q := _vago(r.randf() * TAU, 8.0, 17.0, 1.9)
	_por(l, Floresta.malhas_glb("tree_stump_01"), q, 0, 0.75, 0.05)
	var tm := Malha.new()
	for linha in 3:
		for k in 5 - linha:
			var x := (k - (4 - linha) * 0.5) * 0.27
			tm.tubo([Vector3(x, 0.12 + linha * 0.23, -0.55), Vector3(x, 0.12 + linha * 0.23, 0.55)], [0.13, 0.13], 8, 1, 0.8, true)
	_por(l, [tm.pronta(tora)], q + Vector3(1.5, 0, 0.3), 20)
	solidos.append(_raio(q, 0.55))
	solidos.append(_raio(q + Vector3(1.5, 0, 0.3), 0.85))
	_cilindro(q, 0.35, 0.8)
	_cilindro(q + Vector3(1.5, 0, 0.3), 0.6, 1.2)
	limpas.append(_raio(q, 2.0))
	_lugar("lenha", q + Vector3(-0.95, 0, 0), rumo_de(Vector3.RIGHT), "rachar")
	if indice == 1:   # vila do ferreiro: fornalha ao ar livre
		var f := _vago(r.randf() * TAU, 7.0, 15.0, 1.6)
		var gf := atan2(centro.x - f.x, centro.z - f.z)
		_por(l, [obra.malhas.fornalha], f, rad_to_deg(gf), 1.0, 0.05)
		var no := Node3D.new()
		no.position = Vector3(f.x, _altura(f) + 0.05, f.z)
		no.rotation.y = gf
		add_child(no)
		_fogo(no, Vector3(0, 0.3, 0.12), 0.7)
		_cilindro(f, 0.7, 2.0)
		solidos.append(_raio(f, 1.0))
		limpas.append(_raio(f, 1.8))
		_lugar("forja", f + Basis(Vector3.UP, gf) * Vector3(0, 0, 1.25), rumo_de(f - centro), "aticar")
	_malhar(l)


# ---------- chao batido e caminhos ----------

## Uma malha fina sobre o terreno, com a borda desmanchando na folhagem.
func _chao() -> void:
	limpas.append(_raio(centro, 5.6))
	var trilhas := []
	for c in casas:
		trilhas.append([Vector2(c.porta.x, c.porta.z), 0.9])
	for n in ["poco", "banca", "horta", "lenha", "forja"]:
		if lugares.has(n):
			trilhas.append([Vector2(lugares[n][0].p.x, lugares[n][0].p.z), 0.75])
	var o := Vector2(centro.x, centro.z)
	for t in trilhas:
		for k in 5:
			var q: Vector2 = o.lerp(t[0], 0.3 + k * 0.16)
			limpas.append(Vector3(q.x, q.y, 1.1))
	var ruido := FastNoiseLite.new()
	ruido.frequency = 0.25
	var m := Malha.new()
	var passo := 0.5
	var n := int(RAIO * 2 / passo) + 1
	var peso := func(p: Vector2) -> float:
		var d := (p - o).length() - 5.6
		for t in trilhas:
			d = minf(d, Geometry2D.get_closest_point_to_segment(p, o, t[0]).distance_to(p) - t[1])
		return 1.0 - smoothstep(-0.5, 0.7, d + ruido.get_noise_2d(p.x, p.y) * 0.8)
	var ids := {}
	for j in n:
		for i in n:
			var p := o + Vector2(i, j) * passo - Vector2.ONE * RAIO
			var w: float = peso.call(p)
			if w > 0.0:
				# nas celas da borda o vizinho com peso zero tambem precisa existir
				for v: Vector2i in [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i, j + 1), Vector2i(i + 1, j + 1), Vector2i(i - 1, j), Vector2i(i, j - 1), Vector2i(i - 1, j - 1)]:
					if not ids.has(v):
						var q := o + Vector2(v) * passo - Vector2.ONE * RAIO
						ids[v] = m.ponto(Vector3(q.x, terreno.altura(q.x, q.y) + 0.03, q.y), terreno.normal(q.x, q.y), q * 0.32, Color(1, 1, 1, peso.call(q)))
	for v: Vector2i in ids:
		var a := v + Vector2i(1, 0)
		var b := v + Vector2i(0, 1)
		var c := v + Vector2i(1, 1)
		if ids.has(a) and ids.has(b) and ids.has(c):
			m.tri(ids[v], ids[a], ids[b])
			m.tri(ids[a], ids[c], ids[b])
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/trilha.gdshader")
	mat.set_shader_parameter("terra", load("res://assets/tex/chao_lama.jpg"))
	mat.set_shader_parameter("foto_neve", load("res://assets/tex/neve.jpg"))
	mat.set_shader_parameter("ruido", Terreno.textura_ruido(0.02))
	var mi := MeshInstance3D.new()
	mi.mesh = m.pronta(mat)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 120.0
	add_child(mi)


# ---------- por onde os moradores andam ----------

func _cela(p: Vector3) -> Vector2i:
	return Vector2i(roundi((p.x - centro.x) / CELA) + LADO / 2, roundi((p.z - centro.z) / CELA) + LADO / 2)


func _ponto(c: Vector2i) -> Vector3:
	return Vector3((c.x - LADO / 2) * CELA + centro.x, 0, (c.y - LADO / 2) * CELA + centro.z)


func _navegacao() -> void:
	grade.region = Rect2i(0, 0, LADO, LADO)
	grade.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grade.update()
	for j in LADO:
		for i in LADO:
			var p := _ponto(Vector2i(i, j))
			if _fechado(p):
				grade.set_point_solid(Vector2i(i, j))


func _fechado(p: Vector3) -> bool:
	if terreno.altura(p.x, p.z) < Terreno.NIVEL_AGUA + 0.1:
		return true
	for s in solidos:
		if Vector2(s.x - p.x, s.y - p.z).length() < s.z:
			return true
	for c in casas:
		var q: Vector3 = c.inv * p
		var hx: float = c.nx * 1.5
		if absf(q.x - c.px) < 0.4 and q.z > 1.5 and q.z < c.degrau + 0.8:
			continue   # vao da porta e degraus
		if q.x > -hx - 1.1 and q.x < hx + 0.45 and absf(q.z) < 3.45:
			# por dentro so o corredor entre a porta e as camas
			if not (absf(q.x) < hx - 0.45 and q.z > -0.45 and q.z < 2.55) or (q.x < 0.95 - hx and absf(q.z - 1.5) < 0.95):
				return true
		elif absf(q.x - c.px) < 1.2 and q.z > 0.0 and q.z < c.degrau:
			return true   # so sobe pela frente dos degraus
	return false


func caminho(de: Vector3, ate: Vector3) -> PackedVector3Array:
	var a := _solto(_cela(de))
	var b := _solto(_cela(ate))
	var saida := PackedVector3Array()
	for c in grade.get_id_path(a, b):
		saida.append(_ponto(c))
	return saida


func _solto(c: Vector2i) -> Vector2i:
	c = c.clampi(0, LADO - 1)
	for raio in 9:
		var melhor := Vector2i(-1, -1)
		var d := INF
		for y in range(-raio, raio + 1):
			for x in range(-raio, raio + 1):
				var q := c + Vector2i(x, y)
				if maxi(absi(x), absi(y)) == raio and grade.region.has_point(q) and not grade.is_point_solid(q) and Vector2(x, y).length() < d:
					d = Vector2(x, y).length()
					melhor = q
		if melhor.x >= 0:
			return melhor
	return c


## Altura do piso para quem anda: dentro da casa, nos degraus ou no terreno.
func piso(p: Vector3) -> float:
	var t := terreno.altura(p.x, p.z)
	for c in casas:
		var q: Vector3 = c.inv * p
		if absf(q.x) < c.nx * 1.5 + 0.1 and absf(q.z) < 3.1:
			return c.xf.origin.y
		if absf(q.x - c.px) < 0.8 and q.z > 0.0 and q.z < c.degrau:
			return lerpf(c.xf.origin.y, t, clampf((q.z - 3.1) / (c.degrau - 3.1), 0.0, 1.0))
	return t


func porta(i: int, abrir := true, segundos := 1.6) -> void:
	var c: Dictionary = casas[i]
	c.fecha = segundos
	if c.aberta == abrir:
		return
	c.aberta = abrir
	if som:
		som.tocar_em("porta_abre" if abrir else "porta_fecha", c.porta, -7.0, 1.0, 30.0)
	create_tween().tween_property(c.folha, "rotation:y", deg_to_rad(105) if abrir else 0.0, 0.45).set_trans(Tween.TRANS_SINE)


## Escolhe uma vaga livre do lugar; cheio ou inexistente vira passeio pela praca.
func reservar(nome: String, m: Morador) -> Dictionary:
	for v in lugares.get(nome, []):
		if v.get("dono") == null:
			v.dono = m
			return {nome = nome, p = v.p, rumo = v.rumo, pose = v.pose, vaga = v}
	for k in 40:
		var a := r.randf() * TAU
		var p := centro + Vector3(cos(a), 0, sin(a)) * r.randf_range(4.2, 13.0)
		if not grade.is_point_solid(_cela(p)) and moradores.all(func(o): return o == m or not o.alvo.has("p") or o.alvo.p.distance_to(p) > 1.4):
			return {nome = "passeio", p = _ponto(_cela(p)), rumo = r.randf() * TAU, pose = "parado"}
	return {nome = "passeio", p = _ponto(_solto(_cela(centro + Vector3(4.5, 0, 0)))), rumo = 0.0, pose = "parado"}


func soltar(m: Morador) -> void:
	if m.alvo.has("vaga"):
		m.alvo.vaga.dono = null


func povoar(jogador: Node3D) -> void:
	for id in Gente.FICHAS:
		if Gente.FICHAS[id].vila != indice:
			continue
		var m := Morador.new()
		m.montar(id)
		m.vila = self
		m.jogador = jogador
		# uma casa para cada; se faltou casa, divide a que tem duas camas
		var k := moradores.size()
		m.casa = k % casas.size()
		m.cama = (k / casas.size()) % casas[m.casa].camas.size()
		moradores.append(m)
		add_child(m)
	viver(0.0, true)


func abrir_perto(p: Vector3) -> void:
	for i in casas.size():
		if casas[i].porta.distance_to(p) < 1.5:
			porta(i)


## Festa: varais de lanternas em volta da fogueira, mesa posta e uma roda de lugares.
func enfeitar(liga: bool) -> void:
	if enfeite:
		enfeite.visible = liga
		return
	if not liga:
		return
	enfeite = Node3D.new()
	add_child(enfeite)
	var tora: Material = obra.malhas.cerca.surface_get_material(0)
	var pau := Malha.new()
	pau.tubo([Vector3(0, -0.4, 0), Vector3(0, 3.0, 0)], [0.06, 0.05], 7, 1.0, 0.8, true)
	var fio := Malha.new()
	var papel := StandardMaterial3D.new()
	papel.albedo_color = Color(1.0, 0.72, 0.36)
	papel.emission_enabled = true
	papel.emission = Color(1.0, 0.52, 0.18)
	papel.emission_energy_multiplier = 1.5
	var bola := SphereMesh.new()
	bola.radius = 0.11
	bola.height = 0.26
	bola.radial_segments = 10
	bola.rings = 6
	bola.material = papel
	var topos := []
	var paus := []
	for i in 7:
		var p := _vago(i * TAU / 7.0 + 0.2, 6.2, 8.0, 0.3)
		p.y = _altura(p)
		paus.append([pau.pronta(tora) if i == 0 else paus[0][0], Transform3D(Basis(), p)])
		topos.append(p + Vector3(0, 2.95, 0))
	var bolas := []
	for i in 7:
		var a: Vector3 = topos[i]
		var b: Vector3 = topos[(i + 1) % 7]
		var pts := []
		for k in 11:
			var f := k / 10.0
			pts.append(a.lerp(b, f) - Vector3(0, sin(PI * f) * 0.55, 0))
			if k % 2 == 1:
				bolas.append(Transform3D(Basis(), pts[k] - Vector3(0, 0.14, 0)))
		var grossos := []
		grossos.resize(11)
		grossos.fill(0.008)
		fio.tubo(pts, grossos, 4, 1.0, 0.3)
	for q in paus:
		var mi := MeshInstance3D.new()
		mi.mesh = q[0]
		mi.transform = q[1]
		enfeite.add_child(mi)
	var mf := MeshInstance3D.new()
	mf.mesh = fio.pronta(tora)
	enfeite.add_child(mf)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = bola
	mm.instance_count = bolas.size()
	for i in bolas.size():
		mm.set_instance_transform(i, bolas[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	enfeite.add_child(mmi)
	for i in 2:
		var luz := OmniLight3D.new()
		luz.light_color = Color(1.0, 0.66, 0.34)
		luz.light_energy = 1.7
		luz.omni_range = 11.0
		luz.position = topos[i * 3].lerp(topos[i * 3 + 1], 0.5)
		enfeite.add_child(luz)
	# roda em volta do fogo, por fora dos troncos
	lugares.festa = []
	for i in 24:
		var a := i * TAU / 24.0 + 0.1
		var p := centro + Vector3(cos(a), 0, sin(a)) * (3.9 if i % 2 == 0 else 4.7)
		if not grade.is_point_solid(_cela(p)) and lugares.festa.all(func(o): return o.p.distance_to(p) > 1.25):
			_lugar("festa", p, rumo_de(centro - p), "parado")


## Chamado a cada passo de fisica. `pular`: o relogio saltou, todos ja aparecem no lugar certo.
func viver(dt: float, pular := false) -> void:
	for m in moradores:
		var d := m.global_position.distance_to(m.jogador.position)
		if pular:
			m._chave = ""
			m._pensa = -1.0
		m.viver(dt, ciclo.hora, d > 100.0 or pular)
		if d < 95.0:
			m.posar(dt)


func _process(dt: float) -> void:
	var h := ciclo.hora
	var aceso := smoothstep(17.3, 18.4, h) * (1.0 - smoothstep(21.4, 22.2, h)) + smoothstep(5.6, 6.2, h) * (1.0 - smoothstep(7.0, 7.8, h))
	var rua := maxf(smoothstep(17.6, 18.6, h), 1.0 - smoothstep(5.6, 6.6, h))
	if indice == 0:
		mat_vidro.emission_energy_multiplier = aceso * 1.6
		chama().emission_energy_multiplier = rua * 3.0
		var claro := lerpf(0.16, 1.0, smoothstep(5.4, 7.5, h) * (1.0 - smoothstep(17.8, 19.4, h)))
		mat_fumaca.albedo_color = Color(claro, claro, claro)
		for l: OmniLight3D in get_tree().get_nodes_in_group("lampiao"):
			l.light_energy = rua * 2.6
			l.visible = rua > 0.02
	var tt := Time.get_ticks_msec() * 0.001
	for l in luzes:
		if l[1] == "rua":
			continue
		var e: float = {casa = aceso * 1.6 + 0.45 + sin(tt * 9.0) * 0.05}.get(l[1], 2.1 + sin(tt * 11.0) * 0.18 + sin(tt * 23.7) * 0.15)
		l[0].light_energy = e
		l[0].visible = e > 0.02
	for i in casas.size():
		var c: Dictionary = casas[i]
		if c.aberta:
			c.fecha -= dt
			if c.fecha < 0.0:
				porta(i, false)
