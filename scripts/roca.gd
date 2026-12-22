class_name Roca
extends Node3D
## Canteiros de 1 m: arar, plantar, regar e colher. So cresce com terra molhada e na estacao certa.

const HORAS_MOLHADO := 26.0
var terreno: Terreno
var floresta: Floresta
var obra: Construcao
var canteiros := {}     # Vector2i -> {planta, cresc, agua, no, pe}
var tempo := 0.0        # ultima hora total calculada
var seca := Plantas.casca("terra_arada")
var molhada := Plantas.casca("terra_arada")
static var modelos := {}


func _ready() -> void:
	seca.albedo_color = Color(0.58, 0.52, 0.48)
	molhada.albedo_color = Color(0.27, 0.23, 0.21)
	molhada.roughness = 0.6


static func chave(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x), floori(p.z))


func centro(k: Vector2i) -> Vector3:
	return Vector3(k.x + 0.5, terreno.altura(k.x + 0.5, k.y + 0.5), k.y + 0.5)


## Devolve "" se deu certo, ou o motivo.
func arar(p: Vector3) -> String:
	for v in obra.vilas:
		if Vector2(v[0] - p.x, v[1] - p.z).length() < Vila.RAIO:
			return "Esta terra é da vila"
	var k := chave(p)
	if canteiros.has(k):
		return "Já está arado"
	var c := centro(k)
	var m := terreno.mascara(c.x, c.z)
	if absf(p.y - c.y) > 0.6 or m.b > 0.45 or m.g > 0.6 or terreno.normal(c.x, c.z).y < 0.93:
		return "Este chão não serve para plantar"
	for q in obra.pecas:
		if q.get_meta("tipo") == "fundacao" and Vector2(q.position.x - c.x, q.position.z - c.z).length() < 2.0:
			return "Muito perto da construção"
	_criar(k, "", 0.0, -1.0)
	return ""


func _criar(k: Vector2i, planta: String, cresc: float, agua: float) -> void:
	var no := MeshInstance3D.new()
	var m := Malha.new()
	var q := 8
	var c := centro(k)
	for j in q + 1:
		for i in q + 1:
			var x := i / float(q) - 0.5
			var z := j / float(q) - 0.5
			var borda := minf(1.0, (0.5 - maxf(absf(x), absf(z))) * 8.0)
			var y := terreno.altura(c.x + x, c.z + z) - c.y - 0.03 + borda * (0.085 + 0.045 * cos(x * TAU * 3.0))
			m.ponto(Vector3(x * 1.06, y, z * 1.06), Vector3.UP, Vector2(k.x + x, k.y + z) * 0.6)
	for j in q:
		for i in q:
			var a := j * (q + 1) + i
			m.tri(a, a + 1, a + q + 1)
			m.tri(a + 1, a + q + 2, a + q + 1)
	no.mesh = m.pronta(null, null, true)
	no.position = c
	no.visibility_range_end = 80.0
	add_child(no)
	canteiros[k] = {planta = planta, cresc = cresc, agua = agua, no = no, pe = null}
	floresta.areas_limpas.append(Vector3(c.x, c.z, 0.72))
	floresta.refazer_em(c.x, c.z)
	_vestir(k)


func plantar(k: Vector2i, cultura: String) -> void:
	canteiros[k].planta = cultura
	canteiros[k].cresc = 0.0
	_vestir(k)


func regar(k: Vector2i) -> bool:
	if not canteiros.has(k):
		return false
	canteiros[k].agua = tempo + HORAS_MOLHADO
	_vestir(k)
	return true


## Chuva: molha todos os canteiros. So redesenha os que estavam secos.
func molhar() -> void:
	for k in canteiros:
		var seco: bool = canteiros[k].agua <= tempo
		canteiros[k].agua = maxf(canteiros[k].agua, tempo + HORAS_MOLHADO)
		if seco:
			_vestir(k)


func madura(k: Vector2i) -> bool:
	return canteiros[k].planta != "" and canteiros[k].cresc >= 1.0


func colher(k: Vector2i) -> Array:
	var c: Dictionary = canteiros[k]
	var saida := [c.planta, Itens.CULTURAS[c.planta].rende, randi_range(1, 2)]
	c.planta = ""
	c.cresc = 0.0
	_vestir(k)
	return saida


func estado(k: Vector2i, estacao: int) -> String:
	var c: Dictionary = canteiros[k]
	var d: Dictionary = Itens.CULTURAS[c.planta]
	var t := "%s %d%%" % [d.nome, int(c.cresc * 100)]
	if not estacao in d.epoca:
		return t + ", espera a estação certa"
	return t + (", regada" if c.agua > tempo else ", precisa de água")


## Avanca ate `agora` (horas totais). Funciona para um quadro ou para uma noite de sono.
func passar(agora: float, estacao: int) -> void:
	for k in canteiros:
		var c: Dictionary = canteiros[k]
		var util := minf(agora, c.agua) - tempo
		var era_molhada: bool = c.agua > tempo
		if c.planta != "" and c.cresc < 1.0 and util > 0.0:
			var d: Dictionary = Itens.CULTURAS[c.planta]
			if estacao in d.epoca:
				var antes: float = c.cresc
				c.cresc = minf(1.0, c.cresc + util / (d.dias * 24.0))
				if int(antes * 25) != int(c.cresc * 25) or c.cresc >= 1.0:
					_vestir(k)
		if era_molhada and c.agua <= agora:
			c.no.material_override = seca
	tempo = agora


func _vestir(k: Vector2i) -> void:
	var c: Dictionary = canteiros[k]
	c.no.material_override = molhada if c.agua > tempo else seca
	if c.pe:
		c.pe.queue_free()
		c.pe = null
	if c.planta == "":
		return
	c.pe = pe(c.planta, c.cresc >= 1.0)
	c.pe.position = Vector3(0, 0.05, 0)
	c.pe.scale = Vector3.ONE * lerpf(0.16, 1.0, c.cresc)
	c.no.add_child(c.pe)


func salvar() -> Array:
	var l := []
	for k in canteiros:
		var c: Dictionary = canteiros[k]
		l.append([k.x, k.y, c.planta, c.cresc, c.agua])
	return l


func carregar(l: Array) -> void:
	for c in l:
		_criar(Vector2i(int(c[0]), int(c[1])), c[2], float(c[3]), float(c[4]))


# ---------- modelos das plantas ----------

static func pe(cultura: String, maduro: bool) -> Node3D:
	var chave_m := cultura + ("1" if maduro else "0")
	if not modelos.has(chave_m):
		modelos[chave_m] = _modelar(cultura, maduro)
	var no := MeshInstance3D.new()
	no.mesh = modelos[chave_m]
	no.visibility_range_end = 60.0
	if maduro and cultura in ["cebola", "batata"]:
		var fruto := Floresta.malhas_glb("yellow_onion" if cultura == "cebola" else "sweet_potato")[0]
		for i in 5:
			var f := MeshInstance3D.new()
			f.mesh = fruto
			var a := i * 2.5
			f.position = Vector3(cos(a), 0, sin(a)) * (0.12 + 0.05 * i) + Vector3(0, 0.02, 0)
			f.scale = Vector3.ONE * 1.25
			f.rotation = Vector3(0, a, 0) if cultura == "cebola" else Vector3(1.35, a, 0)
			no.add_child(f)
	return no


static func _folha(m: Malha, base: Vector3, dir: Vector3, comp: float, larg: float, arco: float, tom: float) -> void:
	var lado := dir.cross(Vector3.UP).normalized()
	var antes := []
	for i in 4:
		var f := i / 3.0
		var p := base + dir * comp * f + Vector3.DOWN * arco * comp * f * f
		var c := Color(1, 1, 1) * lerpf(0.55, 1.05, f) * tom
		c.a = f * 0.35
		var nor := (Vector3.UP + dir * 0.35).normalized()
		var a := m.ponto(p - lado * larg * 0.5, nor, Vector2(0, 1.0 - f), c)
		var b := m.ponto(p + lado * larg * 0.5, nor, Vector2(1, 1.0 - f), c)
		if i > 0:
			m.tri(antes[0], antes[1], a)
			m.tri(antes[1], b, a)
		antes = [a, b]


static func _mat(foto: String, tom: Color) -> ShaderMaterial:
	var m := Plantas.folha(foto, 0.05, 0.0, tom)
	m.set_shader_parameter("neva", 0.25)
	return m


static func _modelar(cultura: String, maduro: bool) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = hash(cultura)
	var g := Malha.new()
	match cultura:
		"trigo":
			for i in 11:
				var a := i * PI / 5.5 + 0.3
				var d := Vector3(cos(a), 0, sin(a)) * 0.5
				var o := Vector3(-d.z, 0, d.x) * r.randf_range(-0.8, 0.8)
				var b := Color(0.6, 0.6, 0.55, 0.0)
				var t := Color(1, 1, 1, 0.8)
				var q := [g.ponto(o - d, Vector3.UP, Vector2(0, 1), b), g.ponto(o + d, Vector3.UP, Vector2(1, 1), b),
					g.ponto(o + d + Vector3(0, 0.95, 0), Vector3.UP, Vector2(1, 0), t), g.ponto(o - d + Vector3(0, 0.95, 0), Vector3.UP, Vector2(0, 0), t)]
				g.tri(q[0], q[1], q[2])
				g.tri(q[0], q[2], q[3])
			return g.pronta(_mat("trigo", Color(0.82, 0.68, 0.46) if maduro else Color(0.55, 0.8, 0.4)))
		"cebola":
			for i in 5:
				var a := i * 2.5
				var o := Vector3(cos(a), 0, sin(a)) * (0.12 + 0.05 * i)
				for k in 6:
					var d := Vector3(r.randf_range(-1, 1), 3.2, r.randf_range(-1, 1)).normalized()
					var h := r.randf_range(0.28, 0.46)
					g.tubo([o, o + d * h * 0.6, o + d * h + Vector3(d.x, -0.1, d.z) * h * 0.4], [0.011, 0.009, 0.002], 5, 1, 1)
			var v := StandardMaterial3D.new()
			v.albedo_color = Color(0.36, 0.42, 0.14) if maduro else Color(0.2, 0.38, 0.13)
			v.roughness = 0.7
			return g.pronta(v)
		"couve":
			for q in [Vector3(-0.24, 0, -0.22), Vector3(0.24, 0, -0.24), Vector3(-0.22, 0, 0.25), Vector3(0.25, 0, 0.23)]:
				for k in 13:
					var a: float = k * 2.4 + q.x
					var alto := k / 12.0
					_folha(g, q, Vector3(cos(a), lerpf(0.35, 2.6, alto), sin(a)).normalized(), lerpf(0.3, 0.2, alto), lerpf(0.24, 0.17, alto), 0.35, lerpf(0.75, 1.15, alto))
			return g.pronta(_mat("folha_verde", Color(0.72, 0.95, 0.85)))
		"batata":
			for k in 34:
				var o := Vector3(r.randf_range(-0.42, 0.42), 0, r.randf_range(-0.42, 0.42))
				var a := r.randf() * TAU
				_folha(g, o, Vector3(cos(a), r.randf_range(0.8, 2.0), sin(a)).normalized(), r.randf_range(0.17, 0.26), r.randf_range(0.12, 0.17), 0.6, r.randf_range(0.7, 1.05))
			return g.pronta(_mat("folha_larga", Color(0.62, 0.85, 0.55)))
	# abobora
	for k in 26:
		var o := Vector3(r.randf_range(-0.45, 0.45), 0, r.randf_range(-0.45, 0.45))
		var a := r.randf() * TAU
		_folha(g, o, Vector3(cos(a), r.randf_range(1.0, 2.2), sin(a)).normalized(), r.randf_range(0.28, 0.42), r.randf_range(0.22, 0.32), 0.7, r.randf_range(0.7, 1.05))
	var malha := g.pronta(_mat("folha_larga", Color(0.6, 0.8, 0.5)))
	if maduro:
		var f := Malha.new()
		var cabo := Malha.new()
		for q in [[Vector3(-0.2, 0.15, 0.12), 0.2], [Vector3(0.22, 0.12, -0.18), 0.16]]:
			var ini := f.v.size()
			for j in 11:
				var v := PI * j / 10.0
				for i in 41:
					var u := TAU * i / 40.0
					var gomo := 1.0 - 0.13 * pow(absf(cos(u * 5.0)), 6.0)
					var n := Vector3(sin(v) * cos(u) * gomo, cos(v) * 0.76, sin(v) * sin(u) * gomo)
					f.ponto(q[0] + n * q[1], n.normalized(), Vector2(i / 40.0, j / 10.0), Color(0.8, 0.36, 0.07) * (0.45 + 0.55 * smoothstep(0.86, 1.0, gomo)))
			for j in 10:
				for i in 40:
					var a := ini + j * 41 + i
					f.tri(a, a + 1, a + 41)
					f.tri(a + 1, a + 42, a + 41)
			cabo.tubo([q[0] + Vector3(0, q[1] * 0.68, 0), q[0] + Vector3(0.02, q[1] * 1.1, 0.02)], [0.022, 0.014], 6, 1, 1, true)
		var laranja := StandardMaterial3D.new()
		laranja.vertex_color_use_as_albedo = true
		laranja.roughness = 0.55
		f.pronta(laranja, malha)
		cabo.pronta(Plantas.casca("casca_folhosa"), malha)
	return malha
