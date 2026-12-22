class_name Construcao
extends Node3D
## Pecas de cabana: encaixam umas nas outras (G desliga o encaixe) e custam material.

const M := 3.0        # modulo
const ALT := 2.7      # pe-direito
const SUBIDA := 2.1   # quanto o telhado sobe em um modulo
const D_TORA := 0.27

const PECAS := {
	fundacao = {nome = "Fundação", madeira = 3, pedra = 3, cat = "base"},
	parede = {nome = "Parede", madeira = 4, pedra = 0, cat = "parede"},
	porta = {nome = "Porta", madeira = 4, pedra = 0, cat = "parede"},
	janela = {nome = "Janela", madeira = 4, pedra = 0, cat = "parede"},
	empena = {nome = "Empena", madeira = 3, pedra = 0, cat = "parede"},
	telhado = {nome = "Telhado", madeira = 4, pedra = 0, cat = "telhado"},
	piso = {nome = "Piso", madeira = 3, pedra = 0, cat = "piso"},
	cerca = {nome = "Cerca", madeira = 2, pedra = 0, cat = "cerca"},
	fogueira = {nome = "Fogueira", madeira = 2, pedra = 4, cat = ""},
	fornalha = {nome = "Fornalha", madeira = 0, pedra = 12, cat = ""},
	cama = {nome = "Cama", madeira = 5, pedra = 0, cat = ""},
	mesa = {nome = "Mesa", madeira = 4, pedra = 0, cat = "", libera = 6},
	banco = {nome = "Banco", madeira = 3, pedra = 0, cat = "", libera = 14},
	lampiao = {nome = "Lampião", madeira = 3, pedra = 1, cat = "", libera = 24},
	barril = {nome = "Barril", madeira = 5, pedra = 0, cat = "", libera = 36},
}
const ORDEM := ["fundacao", "parede", "porta", "janela", "empena", "telhado", "piso", "cerca", "fogueira", "fornalha", "cama", "mesa", "banco", "lampiao", "barril"]

var terreno: Terreno
var floresta: Floresta
var vilas := []        # [x, z] de cada vila: la dentro nao se constroi
var malhas := {}
var som: Som
var malha_folha_porta: ArrayMesh
var pecas: Array[StaticBody3D] = []
var fantasma := MeshInstance3D.new()
var mat_ok := StandardMaterial3D.new()
var mat_nao := StandardMaterial3D.new()
var tipo := ""
var giro := 0.0
var encaixar := true
var pode := false
var encaixado := false


func _ready() -> void:
	for p in [[mat_ok, Color(0.55, 0.9, 0.6, 0.45)], [mat_nao, Color(0.95, 0.35, 0.25, 0.45)]]:
		p[0].albedo_color = p[1]
		p[0].transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		p[0].shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fantasma.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fantasma.visible = false
	add_child(fantasma)
	_modelar()


# ---------- modelos ----------

func _modelar() -> void:
	var tora := Plantas.casca("casca_pinho")
	tora.albedo_color = Color(0.82, 0.78, 0.74)
	var tabua := Plantas.casca("tabuas")
	tabua.albedo_color = Color(1.0, 0.84, 0.68)
	var barro := StandardMaterial3D.new()
	barro.albedo_color = Color(0.36, 0.31, 0.25)
	barro.roughness = 1.0
	var palha := Plantas.casca("palha")
	var pedra := StandardMaterial3D.new()
	pedra.albedo_texture = load("res://assets/tex/rocha.jpg")
	pedra.albedo_color = Color(0.8, 0.8, 0.8)

	var a := Malha.new()
	a.caixa(Vector3(M, 1.7, M), Transform3D(Basis(), Vector3(0, -0.98, 0)), 0.45)
	var b := Malha.new()
	b.caixa(Vector3(M + 0.06, 0.13, M + 0.06), Transform3D(Basis(), Vector3(0, -0.065, 0)), 0.5)
	malhas.fundacao = b.pronta(tabua, a.pronta(pedra))

	malhas.parede = _vedacao([[M, ALT, 0, ALT / 2]]).pronta(barro, _toras(func(_y): return [[-1.5, 1.5]]).pronta(tora))
	var m := _toras(func(y): return [[-1.5, -0.5], [0.5, 1.5]] if y < 2.1 else [[-1.5, 1.5]])
	malhas.porta = _moldura(-0.5, 0.5, 0.0, 2.1).pronta(tabua, _vedacao([[1.0, ALT, -1.0, ALT / 2], [1.0, ALT, 1.0, ALT / 2], [1.0, 0.6, 0, 2.4]]).pronta(barro, m.pronta(tora)))
	m = _toras(func(y): return [[-1.5, -0.55], [0.55, 1.5]] if y > 0.95 and y < 1.9 else [[-1.5, 1.5]])
	var mol := _moldura(-0.55, 0.55, 0.95, 1.9)
	mol.caixa(Vector3(1.1, 0.04, 0.04), Transform3D(Basis(), Vector3(0, 1.42, 0)), 1.0)
	mol.caixa(Vector3(0.04, 0.95, 0.04), Transform3D(Basis(), Vector3(0, 1.42, 0)), 1.0)
	malhas.janela = mol.pronta(tabua, _vedacao([[0.95, ALT, -1.025, ALT / 2], [0.95, ALT, 1.025, ALT / 2], [1.1, 0.95, 0, 0.475], [1.1, 0.8, 0, 2.3]]).pronta(barro, m.pronta(tora)))

	m = Malha.new()
	var y := D_TORA * 0.5
	while y < SUBIDA + 0.05:
		var x := -1.5 + y / SUBIDA * M - 0.34
		m.tubo([Vector3(x, y, 0), Vector3(1.5, y, 0)], [D_TORA * 0.52, D_TORA * 0.52], 8, 1.0, 0.8, true)
		y += D_TORA
	malhas.empena = m.pronta(tora)

	# telhado: beiral na origem, sobe em direcao a +z
	var dir := Vector3(0, SUBIDA, M).normalized()
	var comp := Vector2(M, SUBIDA).length()
	var base := Basis(Vector3.RIGHT, dir.cross(Vector3.RIGHT).normalized(), dir)
	var th := Malha.new()
	th.caixa(Vector3(M + 0.04, 0.2, comp + 0.78), Transform3D(base, dir * (comp * 0.5 - 0.18) + base.y * 0.24), 0.6)
	m = Malha.new()
	for x in [-1.2, 0.0, 1.2]:
		m.tubo([Vector3(x, 0, 0) - dir * 0.45 + base.y * 0.07, Vector3(x, 0, 0) + dir * comp + base.y * 0.07], [0.07, 0.07], 6, 1.0, 0.8, true)
	m.tubo([Vector3(-1.52, 0.13, 0), Vector3(1.52, 0.13, 0)], [0.15, 0.15], 8, 1.0, 0.8, true)   # frechal: fecha a fresta do beiral
	malhas.telhado = m.pronta(tora, th.pronta(palha))

	m = Malha.new()
	for x in [-1.0, 0.0, 1.0]:
		m.tubo([Vector3(x, -0.18, -1.5), Vector3(x, -0.18, 1.5)], [0.08, 0.08], 6, 1.0, 0.8, true)
	b = Malha.new()
	b.caixa(Vector3(M, 0.1, M), Transform3D(Basis(), Vector3(0, -0.05, 0)), 0.5)
	malhas.piso = b.pronta(tabua, m.pronta(tora))

	m = Malha.new()
	for x in [-1.45, 1.45]:
		m.tubo([Vector3(x, -0.7, 0), Vector3(x, 1.15, 0)], [0.08, 0.075], 7, 1.0, 0.8, true)
	for h in [0.4, 0.85]:
		m.tubo([Vector3(-1.6, h, 0.07), Vector3(1.6, h + 0.04, 0.07)], [0.05, 0.045], 6, 1.0, 0.8, true)
	malhas.cerca = m.pronta(tora)

	malhas.fogueira = Floresta.malhas_glb("stone_fire_pit")[0]

	m = Malha.new()
	m.caixa(Vector3(1.3, 0.35, 1.1), Transform3D(Basis(), Vector3(0, 0.1, 0)), 0.7)
	for x in [-0.48, 0.48]:
		m.caixa(Vector3(0.32, 0.6, 1.0), Transform3D(Basis(), Vector3(x, 0.55, 0)), 0.7)
	m.caixa(Vector3(0.66, 0.6, 0.25), Transform3D(Basis(), Vector3(0, 0.55, -0.37)), 0.7)
	m.caixa(Vector3(1.24, 0.25, 1.0), Transform3D(Basis(), Vector3(0, 0.95, 0)), 0.7)
	m.caixa(Vector3(0.62, 1.3, 0.55), Transform3D(Basis(), Vector3(0, 1.65, -0.18)), 0.7)
	malhas.fornalha = m.pronta(pedra)

	m = Malha.new()
	for x in [-0.5, 0.5]:
		m.tubo([Vector3(x, 0.28, -1.05), Vector3(x, 0.28, 1.05)], [0.07, 0.07], 7, 1.0, 0.8, true)
		for z in [-0.95, 0.95]:
			m.tubo([Vector3(x, 0, z), Vector3(x, 0.75 if z < 0 else 0.45, z)], [0.06, 0.06], 7, 1.0, 0.8, true)
	m.tubo([Vector3(-0.5, 0.65, -0.95), Vector3(0.5, 0.65, -0.95)], [0.05, 0.05], 6, 1.0, 0.8, true)
	var colchao := Malha.new()
	colchao.caixa(Vector3(0.94, 0.16, 1.9), Transform3D(Basis(), Vector3(0, 0.38, 0)), 0.9)
	var pano := Malha.new()
	pano.caixa(Vector3(1.02, 0.1, 1.25), Transform3D(Basis(), Vector3(0, 0.43, 0.32)), 1.0)
	pano.caixa(Vector3(0.6, 0.12, 0.32), Transform3D(Basis(), Vector3(0, 0.5, -0.72)), 1.0)
	var la := StandardMaterial3D.new()
	la.albedo_color = Color(0.36, 0.2, 0.15)
	la.roughness = 1.0
	malhas.cama = pano.pronta(la, colchao.pronta(palha, m.pronta(tora)))

	# moveis que os moradores ensinam a fazer
	malhas.mesa = Vila.assar(Floresta.malhas_glb("WoodenTable_01").map(func(q): return [q, Transform3D(Basis.from_scale(Vector3(0.85, 1.4, 1.15)), Vector3.ZERO)]))
	malhas.banco = Vila.assar(Floresta.malhas_glb("painted_wooden_bench").map(func(q): return [q, Transform3D()]))
	malhas.barril = Vila.assar(Floresta.malhas_glb("wine_barrel_01").map(func(q): return [q, Transform3D()]))
	malhas.lampiao = Vila.poste(tora)

	m = Malha.new()
	m.caixa(Vector3(0.94, 2.04, 0.06), Transform3D(Basis(), Vector3(0.47, 1.04, 0)), 0.7)
	for h in [0.4, 1.65]:
		m.caixa(Vector3(0.86, 0.12, 0.1), Transform3D(Basis(), Vector3(0.47, h, 0)), 0.7, Color(0.75, 0.7, 0.65))
	malha_folha_porta = m.pronta(tabua)


## Barro entre as toras: fecha as frestas, como em cabanas de verdade. [largura, altura, x, y]
func _vedacao(cs: Array) -> Malha:
	var m := Malha.new()
	for c in cs:
		m.caixa(Vector3(c[0], c[1], 0.13), Transform3D(Basis(), Vector3(c[2], c[3], 0)), 0.6)
	return m


func _toras(vaos: Callable) -> Malha:
	var m := Malha.new()
	for k in 10:
		var y := D_TORA * (k + 0.5)
		for t in vaos.call(y):
			var a: float = t[0] - (0.2 if t[0] < -1.4 else 0.0)
			var b: float = t[1] + (0.2 if t[1] > 1.4 else 0.0)
			var r := D_TORA * (0.53 + 0.02 * sin(k * 5.3))
			m.tubo([Vector3(a, y, 0), Vector3(b, y, 0)], [r, r], 8, 1.0, 0.8, true)
	return m


func _moldura(x0: float, x1: float, y0: float, y1: float) -> Malha:
	var m := Malha.new()
	var h := y1 - y0
	for x in [x0, x1]:
		m.caixa(Vector3(0.09, h + 0.09, 0.34), Transform3D(Basis(), Vector3(x, y0 + h * 0.5, 0)), 0.8)
	m.caixa(Vector3(x1 - x0, 0.09, 0.34), Transform3D(Basis(), Vector3(0, y1, 0)), 0.8)
	if y0 > 0.1:
		m.caixa(Vector3(x1 - x0 + 0.1, 0.07, 0.4), Transform3D(Basis(), Vector3(0, y0, 0)), 0.8)
	return m


## Caixas de colisao: [tamanho, transformacao]
static func _caixas(t: String) -> Array:
	var c := func(tx: float, ty: float, tz: float, x: float, y: float, z: float) -> Array:
		return [Vector3(tx, ty, tz), Transform3D(Basis(), Vector3(x, y, z))]
	match t:
		"fundacao": return [c.call(M, 1.83, M, 0, -0.915, 0)]
		"parede": return [c.call(M, ALT, 0.27, 0, ALT / 2, 0)]
		"porta": return [c.call(1, ALT, 0.27, -1, ALT / 2, 0), c.call(1, ALT, 0.27, 1, ALT / 2, 0), c.call(1, 0.6, 0.27, 0, 2.4, 0)]
		"janela": return [c.call(0.95, ALT, 0.27, -1.025, ALT / 2, 0), c.call(0.95, ALT, 0.27, 1.025, ALT / 2, 0),
			c.call(1.1, 0.95, 0.27, 0, 0.475, 0), c.call(1.1, 0.8, 0.27, 0, 2.3, 0)]
		"empena": return [c.call(1.5, SUBIDA, 0.27, 0.75, SUBIDA / 2, 0), c.call(1.0, SUBIDA * 0.4, 0.27, -0.5, SUBIDA * 0.2, 0)]
		"telhado":
			var dir := Vector3(0, SUBIDA, M).normalized()
			var comp := Vector2(M, SUBIDA).length()
			var b := Basis(Vector3.RIGHT, dir.cross(Vector3.RIGHT).normalized(), dir)
			return [[Vector3(M, 0.28, comp), Transform3D(b, dir * comp * 0.5 + b.y * 0.18)]]
		"piso": return [c.call(M, 0.2, M, 0, -0.1, 0)]
		"cerca": return [c.call(3.1, 1.2, 0.16, 0, 0.55, 0.03)]
		"fogueira": return [c.call(1.3, 0.35, 1.3, 0, 0.1, 0)]
		"fornalha": return [c.call(1.3, 1.1, 1.1, 0, 0.5, 0), c.call(0.62, 1.3, 0.55, 0, 1.65, -0.18)]
		"mesa": return [c.call(1.5, 0.78, 0.75, 0, 0.39, 0)]
		"banco": return [c.call(1.6, 0.45, 0.5, 0, 0.22, 0)]
		"lampiao": return [c.call(0.16, 2.4, 0.16, 0, 1.2, 0)]
		"barril": return [c.call(0.7, 0.95, 0.7, 0, 0.47, 0)]
		"cama": return [c.call(1.1, 0.5, 2.1, 0, 0.25, 0)]
	return []


# ---------- encaixes ----------

static func _enc(cat: String, x: float, y: float, z: float, graus := 0.0) -> Array:
	return [cat, Transform3D(Basis(Vector3.UP, deg_to_rad(graus)), Vector3(x, y, z))]


static func encaixes(t: String) -> Array:
	match t:
		"fundacao", "piso":
			var cat: String = PECAS[t].cat
			var e := [_enc(cat, M, 0, 0), _enc(cat, -M, 0, 0), _enc(cat, 0, 0, M), _enc(cat, 0, 0, -M)]
			for g in [0.0, 180.0]:
				e.append_array([_enc("parede", 0, 0, -1.5, g), _enc("parede", 0, 0, 1.5, g), _enc("parede", -1.5, 0, 0, 90 + g), _enc("parede", 1.5, 0, 0, 90 + g)])
			return e
		"parede", "porta", "janela":
			return [_enc("parede", 0, ALT, 0), _enc("parede", 0, ALT, 0, 180), _enc("piso", 0, ALT, 1.5), _enc("piso", 0, ALT, -1.5),
				_enc("telhado", 0, ALT, 0), _enc("telhado", 0, ALT, 0, 180)]
		"telhado":
			return [_enc("telhado", M, 0, 0), _enc("telhado", -M, 0, 0), _enc("telhado", 0, SUBIDA, M)]
		"cerca":
			return [_enc("cerca", 2.9, 0, 0), _enc("cerca", -2.9, 0, 0), _enc("cerca", 1.45, 0, 1.45, 90), _enc("cerca", -1.45, 0, 1.45, 90),
				_enc("cerca", 1.45, 0, -1.45, 90), _enc("cerca", -1.45, 0, -1.45, 90)]
	return []


static func _meio(cat: String) -> Vector3:
	match cat:
		"parede": return Vector3(0, ALT / 2, 0)
		"telhado": return Vector3(0, SUBIDA / 2, M / 2)
	return Vector3.ZERO


func escolher(t: String) -> void:
	tipo = t
	fantasma.visible = t != ""
	if t != "":
		fantasma.mesh = malhas[t]


## Move o fantasma para onde o jogador mira. `olhar` = giro da camera.
func mirar(ponto: Vector3, olhar: float, tem_material: bool, corpo_jogador: Vector3) -> void:
	if tipo == "":
		return
	var cat: String = PECAS[tipo].cat
	var livre := Transform3D(Basis(Vector3.UP, olhar + giro), ponto)
	pode = true
	encaixado = false
	if encaixar and cat != "":
		var melhor := 2.4
		for p in pecas:
			if p.position.distance_squared_to(ponto) > 60.0:
				continue
			for e in encaixes(p.get_meta("tipo")):
				if e[0] != cat:
					continue
				var xf: Transform3D = p.transform * e[1]
				var dif := absf(angle_difference(xf.basis.get_euler().y, olhar + giro))
				var nota := (xf * _meio(cat)).distance_to(ponto) + dif * 0.35
				if nota < melhor and not _ocupado(cat, xf):
					melhor = nota
					livre = xf
					encaixado = true
	if not encaixado:
		if cat == "base":
			var alto := -INF
			var baixo := INF
			for q: Vector3 in [Vector3(-1.5, 0, -1.5), Vector3(1.5, 0, -1.5), Vector3(1.5, 0, 1.5), Vector3(-1.5, 0, 1.5)]:
				var w := livre * q
				var h := terreno.altura(w.x, w.z)
				alto = maxf(alto, h)
				baixo = minf(baixo, h)
			livre.origin.y = maxf(alto + 0.22, ponto.y)
			pode = alto - baixo < 1.45 and baixo > Terreno.NIVEL_AGUA - 0.6
		elif cat == "parede" or cat == "telhado" or cat == "piso":
			pode = not encaixar
		pode = pode and not _ocupado(cat, livre)
	# nao fechar o jogador dentro da peca
	var local := livre.affine_inverse() * (corpo_jogador + Vector3(0, 0.9, 0))
	for c in _caixas(tipo):
		var l: Vector3 = (c[1] as Transform3D).affine_inverse() * local
		var h: Vector3 = c[0] * 0.5
		if absf(l.x) < h.x + 0.3 and absf(l.y) < h.y + 0.85 and absf(l.z) < h.z + 0.3:
			pode = false
	for b in floresta.bocas:
		if Vector2(b.x - livre.origin.x, b.y - livre.origin.z).length() < 7.5:
			pode = false
	for v in vilas:
		if Vector2(v[0] - livre.origin.x, v[1] - livre.origin.z).length() < Vila.RAIO + 1.5:
			pode = false
	pode = pode and tem_material and absf(livre.origin.x) < 235 and absf(livre.origin.z) < 235
	fantasma.transform = livre
	fantasma.material_override = mat_ok if pode else mat_nao


func _ocupado(cat: String, xf: Transform3D) -> bool:
	var c := xf * _meio(cat)
	for p in pecas:
		if PECAS[p.get_meta("tipo")].cat == cat and (p.transform * _meio(cat)).distance_to(c) < 0.45:
			return true
	return false


func colocar() -> bool:
	if not pode or tipo == "":
		return false
	criar(tipo, fantasma.transform)
	return true


func criar(t: String, xf: Transform3D) -> StaticBody3D:
	var corpo := StaticBody3D.new()
	corpo.transform = xf
	corpo.collision_layer = 1 | 4
	corpo.set_meta("tipo", t)
	var mi := MeshInstance3D.new()
	mi.mesh = malhas[t]
	corpo.add_child(mi)
	for c in _caixas(t):
		_colisao(corpo, c[0], c[1])
	add_child(corpo)
	pecas.append(corpo)
	if t == "porta":
		var folha := StaticBody3D.new()
		folha.name = "Folha"
		folha.collision_layer = 1 | 4
		folha.position = Vector3(-0.47, 0, 0)
		folha.set_meta("dobradica", corpo)
		var fm := MeshInstance3D.new()
		fm.mesh = malha_folha_porta
		folha.add_child(fm)
		_colisao(folha, Vector3(0.94, 2.04, 0.08), Transform3D(Basis(), Vector3(0.47, 1.04, 0)))
		corpo.add_child(folha)
	elif t == "fogueira":
		_fogo(corpo)
	elif t == "fornalha":
		_fogo(corpo, Vector3(0, 0.3, 0.12), 0.7)
	elif t == "lampiao":
		corpo.add_child(Vila.luz_poste())
	if t == "fundacao" and floresta:
		floresta.areas_limpas.append(Vector3(xf.origin.x, xf.origin.z, 2.1))
		floresta.refazer_em(xf.origin.x, xf.origin.z)
	return corpo


func _colisao(corpo: Node, tam: Vector3, xf: Transform3D) -> void:
	var cs := CollisionShape3D.new()
	var f := BoxShape3D.new()
	f.size = tam
	cs.shape = f
	cs.transform = xf
	corpo.add_child(cs)


func _fogo(corpo: Node3D, onde := Vector3.ZERO, tam := 1.0) -> void:
	var luz := OmniLight3D.new()
	luz.name = "Luz"
	luz.add_to_group("fogo")
	luz.light_color = Color(1.0, 0.55, 0.22)
	luz.omni_range = 11.0
	luz.light_energy = 2.2
	luz.position = onde + Vector3(0, 0.7, 0) * tam + Vector3(0, 0, 0.6) * (1.0 if onde.z else 0.0)
	corpo.add_child(luz)
	var p := CPUParticles3D.new()
	p.amount = 26
	p.lifetime = 0.8
	p.position = onde + Vector3(0, 0.05, 0)
	p.scale = Vector3.ONE * tam
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.2
	p.direction = Vector3.UP
	p.spread = 8.0
	p.gravity = Vector3(0, 1.6, 0)
	p.initial_velocity_min = 0.4
	p.initial_velocity_max = 0.9
	var curva := Curve.new()
	curva.add_point(Vector2(0, 0.7))
	curva.add_point(Vector2(0.3, 1))
	curva.add_point(Vector2(1, 0))
	p.scale_amount_curve = curva
	var rampa := Gradient.new()
	rampa.offsets = PackedFloat32Array([0, 0.45, 1])
	rampa.colors = PackedColorArray([Color(1, 0.75, 0.3, 0.8), Color(1, 0.35, 0.08, 0.55), Color(0.3, 0.05, 0.02, 0)])
	p.color_ramp = rampa
	var q := QuadMesh.new()
	q.size = Vector2(0.34, 0.46)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.55)
	g.fill_to = Vector2(0.5, 0.05)
	var gr := Gradient.new()
	gr.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	g.gradient = gr
	mat.albedo_texture = g
	q.material = mat
	p.mesh = q
	corpo.add_child(p)


func _process(_dt: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	for p in pecas:
		if p.has_node("Luz"):
			p.get_node("Luz").light_energy = 2.1 + sin(t * 11.0) * 0.18 + sin(t * 23.7) * 0.15


func peca_de(no: Object) -> StaticBody3D:
	if no == null:
		return null
	if no.has_meta("dobradica"):
		return no.get_meta("dobradica")
	return no if no.has_meta("tipo") else null


func porta(corpo: StaticBody3D) -> void:
	var folha: Node3D = corpo.get_node("Folha")
	var aberta: bool = corpo.get_meta("aberta", false)
	corpo.set_meta("aberta", not aberta)
	if som:
		som.tocar_em("porta_fecha" if aberta else "porta_abre", corpo.global_position, -5.0)
	create_tween().tween_property(folha, "rotation:y", 0.0 if aberta else deg_to_rad(105), 0.45).set_trans(Tween.TRANS_SINE)


func demolir(corpo: StaticBody3D) -> Dictionary:
	pecas.erase(corpo)
	var p: Dictionary = PECAS[corpo.get_meta("tipo")]
	if corpo.get_meta("tipo") == "fundacao":
		floresta.areas_limpas.erase(Vector3(corpo.position.x, corpo.position.z, 2.1))
		floresta.refazer_em(corpo.position.x, corpo.position.z)
	corpo.queue_free()
	return {madeira = p.madeira, pedra = p.pedra}


func salvar() -> Array:
	return pecas.map(func(p): return [p.get_meta("tipo"), var_to_str(p.transform)])


func carregar(lista: Array) -> void:
	for p in lista:
		if PECAS.has(p[0]):
			criar(p[0], str_to_var(p[1]))
