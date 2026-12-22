class_name Pesca
extends Node3D
## Lancar, esperar a boia afundar, clicar e segurar o botao para manter o peixe na faixa.

signal fisgou(especie: String, cm: int)
signal aviso(texto: String)

var terreno: Terreno
var ciclo: Ciclo
var som: Som
var fase := ""           # "", espera, beliscou, briga
var ponta: Node3D        # ponta da vara
var reforcada := false
var chove := false
var especie := ""
var cm := 0
var zona := 0.3
var peixe := 0.5
var progresso := 0.4
var _vel := 0.0
var _alvo := 0.5
var _t := 0.0
var _boia := Node3D.new()
var _linha := MeshInstance3D.new()
var _cardume := []
var trofeu: MeshInstance3D
static var malha_peixe := {}


func _ready() -> void:
	for p in [[Color(0.75, 0.1, 0.06), 0.03], [Color(0.9, 0.9, 0.86), -0.005]]:
		var mi := MeshInstance3D.new()
		var e := SphereMesh.new()
		e.radius = 0.045
		e.height = 0.08
		var m := StandardMaterial3D.new()
		m.albedo_color = p[0]
		e.material = m
		mi.mesh = e
		mi.position.y = p[1]
		_boia.add_child(mi)
	add_child(_boia)
	var c := CylinderMesh.new()
	c.top_radius = 0.004
	c.bottom_radius = 0.004
	c.height = 1.0
	c.radial_segments = 4
	c.rings = 0
	var ml := StandardMaterial3D.new()
	ml.albedo_color = Color(0.85, 0.85, 0.8)
	ml.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	c.material = ml
	_linha.mesh = c
	_linha.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_linha)
	_mostrar(false)
	var r := RandomNumberGenerator.new()
	r.seed = 4
	for i in 14:
		var mi := MeshInstance3D.new()
		mi.mesh = modelo(Itens.PEIXES.keys()[i % 4])
		mi.scale = Vector3.ONE * r.randf_range(0.3, 0.6)
		mi.visibility_range_end = 35.0
		add_child(mi)
		_cardume.append([mi, Vector2(Terreno.LAGO.x + r.randf_range(-24, 24), Terreno.LAGO.y + r.randf_range(-24, 24)), r.randf_range(2.0, 6.0), r.randf_range(0.15, 0.4), r.randf() * TAU])


func _mostrar(v: bool) -> void:
	_boia.visible = v
	_linha.visible = v


func recolher() -> void:
	fase = ""
	_mostrar(false)


func eh_agua(p: Vector3) -> bool:
	return Vector2(p.x, p.z).distance_to(Terreno.LAGO) < 92.0 and terreno.altura(p.x, p.z) < Terreno.NIVEL_AGUA - 0.35


func eh_agua_rasa(p: Vector3) -> bool:
	return Vector2(p.x, p.z).distance_to(Terreno.LAGO) < 92.0 and terreno.altura(p.x, p.z) < Terreno.NIVEL_AGUA


## Clique com a vara na mao. `de`/`dir` = camera.
func clicar(de: Vector3, dir: Vector3) -> void:
	match fase:
		"":
			var h := Vector2(dir.x, dir.z).normalized()
			var dist := 13.0
			if dir.y < -0.05:
				dist = clampf((Terreno.NIVEL_AGUA - de.y) / dir.y * Vector2(dir.x, dir.z).length(), 2.0, 14.0)
			var p := Vector3(de.x + h.x * dist, Terreno.NIVEL_AGUA, de.z + h.y * dist)
			if not eh_agua(p):
				aviso.emit("Mire na água, um pouco longe da margem")
				return
			_boia.position = p
			_mostrar(true)
			som.tocar("splash", -14)
			_esperar()
		"espera":
			recolher()
		"beliscou":
			fase = "briga"
			zona = 0.3
			peixe = 0.5
			_vel = 0.0
			_t = 0.0
			progresso = 0.4
			som.tocar("splash", -8)


func _esperar() -> void:
	fase = "espera"
	_t = randf_range(3.0, 9.0) * (0.6 if chove else 1.0)   # na chuva os peixes beliscam mais
	_sortear()


func _sortear() -> void:
	var soma := 0
	var lista := []
	for e in Itens.PEIXES:
		var p: Dictionary = Itens.PEIXES[e]
		if Itens.na_hora(ciclo.hora, p.horas) and ciclo.estacao() in p.epoca:
			soma += p.peso
			lista.append([e, soma])
	var n := randi() % soma
	for l in lista:
		if n < l[1]:
			especie = l[0]
			break
	var faixa: Array = Itens.PEIXES[especie].cm
	cm = roundi(lerpf(faixa[0], faixa[1], pow(randf(), 1.7)))


func tamanho_zona() -> float:
	return 0.34 if reforcada else 0.27


func avancar(dt: float, segurando: bool, jogador: Vector3) -> void:
	var agora := Time.get_ticks_msec() * 0.001
	for c in _cardume:
		var a: float = c[4] + agora * c[3]
		var p := Vector2(c[1].x + cos(a) * c[2], c[1].y + sin(a) * c[2] * 0.7)
		c[0].position = Vector3(p.x, maxf(Terreno.NIVEL_AGUA - 0.7, terreno.altura(p.x, p.y) + 0.25), p.y)
		c[0].rotation = Vector3(0, -a + PI + sin(agora * 7.0 + a) * 0.12, 0)
	if fase == "":
		return
	if jogador.distance_to(_boia.position) > 20.0:
		aviso.emit("A linha arrebentou")
		recolher()
		return
	var fundo := sin(agora * 2.2) * 0.012
	_t -= dt
	match fase:
		"espera":
			if _t < 0.0:
				fase = "beliscou"
				_t = 1.3
				som.tocar("splash", -4)
		"beliscou":
			fundo = -0.09 + sin(agora * 30.0) * 0.02
			if _t < 0.0:
				aviso.emit("O peixe escapou")
				_esperar()
		"briga":
			fundo = -0.06 + sin(agora * 18.0) * 0.03
			_brigar(dt, segurando)
	_boia.position.y = Terreno.NIVEL_AGUA + fundo
	if _linha.visible and ponta:
		var a := ponta.global_position
		var b := _boia.global_position
		var d := b - a
		var y := d.normalized()
		var x := y.cross(Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.UP).normalized()
		_linha.global_transform = Transform3D(Basis(x, d, x.cross(y)), (a + b) * 0.5)


func _brigar(dt: float, segurando: bool) -> void:
	var forca: float = Itens.PEIXES[especie].forca
	var tam := tamanho_zona()
	_vel += (2.3 if segurando else -1.9) * dt
	_vel *= 1.0 - 1.2 * dt
	zona += _vel * dt
	if zona < 0.0 or zona > 1.0 - tam:
		zona = clampf(zona, 0.0, 1.0 - tam)
		_vel *= -0.2
	if _t < 0.0:
		_t = randf_range(0.5, 1.6) / (0.6 + forca)
		_alvo = clampf(lerpf(peixe, randf_range(0.12, 0.95), 0.45 + forca * 0.55), 0.12, 0.95)
	peixe = move_toward(peixe, _alvo, dt * (0.18 + forca * 0.45))
	var dentro := peixe >= zona and peixe <= zona + tam
	progresso += dt * ((0.26 if reforcada else 0.19) if dentro else -0.16)
	if progresso >= 1.0:
		var e := especie
		var c := cm
		recolher()
		som.tocar("splash", -2)
		fisgou.emit(e, c)
	elif progresso <= 0.0:
		aviso.emit("O peixe escapou")
		recolher()


## Corpo com perfil de peixe, cauda e nadadeiras; dorso escuro e barriga clara. 1 m de comprimento.
static func modelo(e: String) -> ArrayMesh:
	if malha_peixe.has(e):
		return malha_peixe[e]
	var cor: Color = Itens.PEIXES[e].cor
	var gordo := 1.25 if e == "carpa" else (0.9 if e == "bagre" else 1.0)
	var m := Malha.new()
	var r := RandomNumberGenerator.new()
	r.seed = hash(e)
	var perfil := [0.012, 0.055, 0.088, 0.11, 0.12, 0.118, 0.105, 0.085, 0.06, 0.038, 0.026]
	for i in 11:
		var x := 0.42 - i * 0.076
		for l in 15:
			var a := TAU * l / 14.0
			var n := Vector3(0, sin(a), cos(a) * 0.62)
			var t := smoothstep(-0.7, 0.75, sin(a))
			var c := Color(0.8, 0.78, 0.7).lerp(cor, t).lerp(cor * 0.4, smoothstep(0.6, 1.0, sin(a)))
			if e in ["truta", "salmao"] and t > 0.35 and r.randf() < 0.3:
				c = c * 0.45
			if e == "perca" and i % 2 == 0 and t > 0.3:
				c = c * 0.5
			m.ponto(Vector3(x, n.y * perfil[i] * gordo, n.z * perfil[i] * gordo), n.normalized(), Vector2.ZERO, c)
	for i in 10:
		for l in 14:
			var a := i * 15 + l
			m.tri(a, a + 1, a + 15)
			m.tri(a + 1, a + 16, a + 15)
	var nad := cor * 0.65
	for f in [[Vector3(-0.33, 0.02, 0), Vector3(-0.52, 0.15, 0), Vector3(-0.46, 0, 0)], [Vector3(-0.33, -0.02, 0), Vector3(-0.52, -0.14, 0), Vector3(-0.46, 0, 0)],
		[Vector3(0.12, 0.1, 0), Vector3(-0.02, 0.21, 0), Vector3(-0.14, 0.09, 0)], [Vector3(-0.1, -0.08, 0), Vector3(-0.2, -0.16, 0), Vector3(-0.22, -0.05, 0)],
		[Vector3(0.2, -0.04, 0.06), Vector3(0.06, -0.13, 0.13), Vector3(0.1, -0.05, 0.07)], [Vector3(0.2, -0.04, -0.06), Vector3(0.06, -0.13, -0.13), Vector3(0.1, -0.05, -0.07)]]:
		for s in [1.0, -1.0]:
			m.tri(m.ponto(f[0], Vector3(0, 0, s), Vector2.ZERO, nad), m.ponto(f[1], Vector3(0, 0, s), Vector2.ZERO, nad), m.ponto(f[2], Vector3(0, 0, s), Vector2.ZERO, nad))
	for s in [-1.0, 1.0]:
		m.caixa(Vector3(0.018, 0.02, 0.008), Transform3D(Basis(), Vector3(0.345, 0.028, s * 0.046 * gordo)), 1.0, Color(0.03, 0.03, 0.03))
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.35
	malha_peixe[e] = m.pronta(mat)
	return malha_peixe[e]
