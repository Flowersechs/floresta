extends Node3D

const ARQ_OPC := "user://opcoes.json"
const SEMENTE := 2026
# escala 3D, alcance das arvores detalhadas, alcance total, densidade do capim, alcance da sombra
const QUALIDADE := [
	{escala = 0.7, msaa = 0, perto = 30.0, longe = 190.0, capim = 0.4, sombra = 28.0},
	{escala = 1.0, msaa = 1, perto = 42.0, longe = 230.0, capim = 0.75, sombra = 42.0},
	{escala = 1.0, msaa = 1, perto = 54.0, longe = 300.0, capim = 1.0, sombra = 52.0},
]

var arq := "user://mundo.json"
var terreno := Terreno.new()
var floresta := Floresta.new()
var ciclo := Ciclo.new()
var obra := Construcao.new()
var jogador := Jogador.new()
var som := Som.new()
var roca := Roca.new()
var pesca := Pesca.new()
var fauna := Fauna.new()
var cavernas: Array[Caverna] = []
var locais := []
var vilas: Array[Vila] = []
var sitios := []       # [x, z] de cada vila
var _ano_novo := 0.0
var tela := Interface.new()
var clima := Clima.new()
var diario := Diario.new()
var vitrine := Camera3D.new()
var _vt := 0.0
var _fps_t := 0.0
var _fps_n := 0
var _folga := 0.0
var _reuniao := false     # as tres vilas estao na festa
var _na_festa := 0.0
var semente := SEMENTE
var pronto := false
var comecou := false
var _auto := 60.0
var ms_carga := 0
var em_teste := false
var falando: Morador
var _giro: Tween
var _hora_vista := -1.0


func _ready() -> void:
	var teste := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--teste="):
			teste = a.trim_prefix("--teste=")
			arq = "user://teste_%s.json" % teste
	em_teste = teste != ""
	add_child(tela)
	tela.jogador = jogador
	tela.ciclo = ciclo
	tela.obra_ref = obra
	if teste == "":
		_ler_opcoes()
	await _etapa(0.05)
	await get_tree().process_frame
	var salvo: Variant = _ler(arq)
	if salvo:
		semente = int(salvo.semente)
		for par in [["cortadas", floresta.cortadas], ["quebradas", floresta.quebradas], ["pegos", floresta.pegos]]:
			for id in salvo[par[0]]:
				par[1][int(id)] = true
	add_child(som)
	add_child(terreno)
	terreno.gerar(semente)
	ciclo.mat_agua = terreno.mat_agua
	add_child(ciclo)
	await _etapa(0.25)
	locais = salvo.cavernas if salvo and salvo.has("cavernas") else Caverna.procurar(terreno, semente, 3)
	var bocas := PackedVector4Array()
	for i in locais.size():
		var cv := Caverna.new()
		add_child(cv)
		cv.montar(terreno, locais[i], i)
		cavernas.append(cv)
		bocas.append(Vector4(cv.boca.x, cv.boca.y, cv.boca.z, cv.ang))
		floresta.bocas.append(Vector3(cv.boca.x, cv.boca.z, cv.ang))
		floresta.areas_limpas.append(Vector3(cv.boca.x, cv.boca.z, 2.6))
		floresta.areas_limpas.append(Vector3(cv.boca.x + cos(cv.ang) * 3.0, cv.boca.z + sin(cv.ang) * 3.0, 2.6))
	terreno.abrir_bocas(bocas)
	if salvo and salvo.has("vilas"):
		sitios = salvo.vilas
	else:
		sitios = Vila.procurar(terreno, semente, 3, _ocupado(salvo))
	for v in sitios:
		floresta.clareiras.append(Vector3(v[0], v[1], Vila.RAIO))
	fauna.vilas = sitios
	obra.vilas = sitios
	add_child(floresta)
	await _etapa(0.4)
	await floresta.gerar(terreno, semente)
	await _etapa(0.75)
	for id in floresta.cortadas.keys():
		floresta.sumir_arvore(id)
	obra.terreno = terreno
	obra.floresta = floresta
	add_child(obra)
	for i in sitios.size():
		var vi := Vila.new()
		add_child(vi)
		vi.montar(terreno, obra, ciclo, i, sitios[i][0], sitios[i][1])
		vilas.append(vi)
		floresta.areas_limpas.append_array(vi.limpas)
	obra.som = som
	for v in vilas:
		v.som = som
	await _etapa(0.9)
	jogador.terreno = terreno
	jogador.floresta = floresta
	jogador.obra = obra
	jogador.ciclo = ciclo
	jogador.som = som
	roca.terreno = terreno
	roca.floresta = floresta
	roca.obra = obra
	add_child(roca)
	pesca.terreno = terreno
	pesca.ciclo = ciclo
	pesca.som = som
	add_child(pesca)
	fauna.terreno = terreno
	fauna.floresta = floresta
	fauna.obra = obra
	fauna.ciclo = ciclo
	fauna.som = som
	fauna.jogador = jogador
	fauna.aviso.connect(tela.avisar)
	fauna.investida.connect(jogador.levar_investida)
	jogador.fauna = fauna
	jogador.roca = roca
	jogador.pesca = pesca
	jogador.cavernas = cavernas
	tela.pesca = pesca
	jogador.position = Vector3(0, terreno.altura(0, 0) + 0.2, 0)
	jogador.rotation.y = -2.2
	add_child(jogador)
	jogador.aviso.connect(tela.avisar)
	jogador.mudou.connect(tela.atualizar)
	jogador.oficina.connect(_oficina)
	jogador.conversa.connect(_conversar)
	tela.fechou_oficina.connect(_jogar.bind(false))
	pesca.fisgou.connect(jogador.pescou)
	pesca.aviso.connect(tela.avisar)
	pesca.ponta = jogador.ponta_vara()
	tela.jogar.connect(_jogar)
	tela.sair.connect(_sair)
	tela.ajuste.connect(_ajuste)
	if salvo:
		obra.carregar(salvo.pecas)
		for k in salvo.bolsa:
			jogador.bolsa[k] = int(salvo.bolsa[k])
		for k in salvo.get("melhorias", {}):
			jogador.melhorias[k] = bool(salvo.melhorias[k])
		jogador.recordes = salvo.get("recordes", {})
		jogador.amizade = salvo.get("amizade", {})
		jogador.pedidos = salvo.get("pedidos", {})
		jogador.conversas = salvo.get("conversas", {})
		tela.mapa.vistas = salvo.get("vistas", [])
		jogador.agua = int(salvo.get("agua", 10))
		jogador.disposto_ate = float(salvo.get("disposto_ate", 0.0))
		jogador.semente = salvo.get("semente_mao", "trigo")
		pesca.reforcada = jogador.melhorias.vara
		jogador.transform = str_to_var(salvo.jogador)
		ciclo.hora = salvo.hora
		ciclo.dia = int(salvo.dia)
		ciclo.aplicar()
		roca.tempo = float(salvo.get("tempo_roca", ciclo.total()))
		roca.carregar(salvo.get("roca", []))
		var es: Array = salvo.get("veios", [])
		for i in mini(es.size(), cavernas.size()):
			for n in es[i]:
				cavernas[i].esgotar(int(n), float(es[i][n]))
	else:
		roca.tempo = ciclo.total()
	fauna.preparar(salvo.get("fauna") if salvo else null)
	add_child(fauna)
	for v in vilas:
		v.povoar(jogador)
	tela.mapa.preparar(self)
	clima.ciclo = ciclo
	clima.som = som
	clima.jogador = jogador
	clima.semente = semente
	clima.ligado = not em_teste
	jogador.clima = clima
	tela.clima = clima
	diario.main = self
	tela.diario = diario
	var ja := 0
	if salvo:
		diario.carregar(salvo.get("diario", {}))
		if not salvo.has("diario"):
			ja = diario.reconhecer()
	clima.seco = diario.festa_dia
	clima.medir(ciclo.total())
	ciclo.nublado = clima.nublado
	ciclo.aplicar()
	add_child(clima)
	add_child(diario)
	add_child(vitrine)
	jogador.cam.make_current()
	jogador.fez.connect(diario.contar)
	diario.cumpriu.connect(func(id: String):
		som.tocar("feito", -9)
		tela.marcar(id))
	diario.convite.connect(_convite)
	tela.abriu_diario.connect(_abrir_diario)
	_qualidade()
	ms_carga = Time.get_ticks_msec()
	pronto = true
	comecou = salvo != null
	if teste != "":
		var t: Node = load("res://scripts/teste.gd").new()
		t.main = self
		t.modo = teste
		add_child(t)
	else:
		_por_vitrine()
		tela.abrir_menu(salvo != null, false)
		if ja:
			tela.avisar("Diário (J): %d objetivos já cumpridos, +%d moedas" % [ja, ja * Diario.PREMIO], 9.0)


func _etapa(f: float) -> void:
	tela.progresso(f)
	await get_tree().process_frame


## Atras do menu: o lago visto de perto da agua, em uma luz de fim de tarde.
func _por_vitrine() -> void:
	vitrine.fov = 58
	vitrine.far = 420
	vitrine.make_current()
	ciclo.mostra = 17.3
	ciclo.aplicar()
	_girar_vitrine(0.0)


func _girar_vitrine(dt: float) -> void:
	_vt += dt
	var a := 0.6 + sin(_vt * 0.02) * 0.5
	vitrine.position = Vector3(Terreno.LAGO.x + cos(a) * 24.0, Terreno.NIVEL_AGUA + 1.7, Terreno.LAGO.y + sin(a) * 24.0)
	vitrine.look_at(Vector3(Terreno.LAGO.x - cos(a) * 30.0, Terreno.NIVEL_AGUA + 5.5, Terreno.LAGO.y - sin(a) * 30.0))


func _abrir_diario() -> void:
	jogador.ativo = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	tela.abrir_diario()


func _convite() -> void:
	clima.seco = diario.festa_dia
	tela.avisar("Amanhã às 18h as três vilas fazem uma festa em Vale Sereno. Você é quem mais esperam.", 10.0)


## No dia marcado as pessoas das outras vilas vem para a praca; depois voltam para casa.
func _festejar(dt: float) -> void:
	if vilas.is_empty():
		return
	var v0: Vila = vilas[0]
	var hoje := diario.festa_dia == ciclo.dia and ciclo.hora > 6.0
	if hoje and v0.enfeite == null or v0.enfeite and v0.enfeite.visible != hoje:
		v0.enfeitar(hoje)
	var agora := diario.em_festa()
	if agora != _reuniao:
		_reuniao = agora
		v0.festa = agora
		if agora:
			for v in vilas.slice(1):
				for m in v.moradores.duplicate():
					_mudar_vila(m, v, v0)
		else:
			for m in v0.moradores.duplicate():
				var de: int = Gente.FICHAS[m.id].vila
				if de != 0:
					_mudar_vila(m, v0, vilas[de])
		for v in vilas:
			v.viver(0.0, true)
	if agora and not diario.festa_feita and jogador.ativo and jogador.position.distance_to(v0.centro) < 11.0:
		_na_festa += dt
		if _na_festa > 14.0:
			terminar()


func _mudar_vila(m: Morador, de: Vila, para: Vila) -> void:
	de.soltar(m)
	m.alvo = {}
	de.moradores.erase(m)
	de.remove_child(m)
	para.add_child(m)
	para.moradores.append(m)
	m.vila = para


## O fecho da historia. O mundo continua.
func terminar() -> void:
	diario.festa_feita = true
	jogador.bolsa.moeda += 100
	jogador.bolsa.ensopado += 3
	jogador.ativo = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	tela.abrir_carta()
	salvar()


func _oficina(onde: String) -> void:
	jogador.ativo = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	tela.abrir_oficina(onde)


## A pessoa para o que faz e olha para o jogador; a camera se volta para ela.
func _conversar(m: Morador) -> void:
	jogador.ativo = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	m.conversando = true
	jogador.mao.visible = false
	falando = m
	jogador.cumprimentar(m.id)
	var d := m.global_position + Vector3(0, 1.45 if m.pose != "sentar" and m.pose != "deitar" else 0.95, 0) - jogador.cam.global_position
	_giro = jogador.create_tween()
	var t := _giro.set_parallel().set_trans(Tween.TRANS_SINE)
	# a pessoa fica a esquerda; o painel, a direita
	t.tween_property(jogador, "rotation:y", jogador.rotation.y + angle_difference(jogador.rotation.y, atan2(-d.x, -d.z) - 0.3), 0.4)
	t.tween_property(jogador.cam, "rotation:x", atan2(d.y, Vector2(d.x, d.z).length()), 0.4)
	tela.abrir_conversa(m)


func _ocupado(salvo: Variant) -> Array:
	var l := [Vector3(Terreno.LAGO.x, Terreno.LAGO.y, Terreno.RAIO_LAGO + 22.0)]
	for b in floresta.bocas:
		l.append(Vector3(b.x, b.y, 45.0))
	if salvo:
		for p in salvo.pecas:
			var o: Vector3 = str_to_var(p[1]).origin
			l.append(Vector3(o.x, o.z, 38.0))
		for c in salvo.get("roca", []):
			l.append(Vector3(float(c[0]), float(c[1]), 38.0))
		var j: Vector3 = str_to_var(salvo.jogador).origin
		l.append(Vector3(j.x, j.z, 32.0))
	return l


func _jogar(novo: bool) -> void:
	tela.oficina.visible = false
	tela.conversa.visible = false
	tela.painel.visible = false
	if falando:
		falando.conversando = false
		_giro.kill()
		jogador.mao.visible = not jogador.construindo
		falando = null
	if novo:
		# o mundo antigo fica guardado ao lado, para o caso de arrependimento
		if FileAccess.file_exists(arq):
			DirAccess.rename_absolute(ProjectSettings.globalize_path(arq), ProjectSettings.globalize_path(arq.replace(".json", "_anterior.json")))
		get_tree().reload_current_scene()
		return
	comecou = true
	ciclo.mostra = -1.0
	ciclo.aplicar()
	jogador.cam.make_current()
	tela.fechar_menu()
	jogador.ativo = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func pausar() -> void:
	jogador.ativo = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	tela.abrir_menu(true, true)
	salvar()


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and pronto:
		if e.physical_keycode == KEY_ESCAPE:
			if jogador.construindo:
				jogador.modo_obra(false)
			elif jogador.ativo:
				pausar()
			elif tela.menu.visible and tela.pagina != "":
				tela.pagina = ""
				tela.refazer_menu()
			elif tela.oficina.visible or tela.conversa.visible or tela.painel.visible:
				_jogar(false)
			elif comecou:
				_jogar(false)
		elif e.physical_keycode == KEY_M and jogador.ativo:
			tela.mapa.visible = not tela.mapa.visible
		elif e.physical_keycode == KEY_J and jogador.ativo:
			_abrir_diario()
		elif e.physical_keycode == KEY_J and tela.painel.visible:
			_jogar(false)
		elif e.physical_keycode == KEY_F11:
			_ajuste("cheia", not tela.opcoes.cheia)


func _process(dt: float) -> void:
	if not pronto:
		return
	var no_menu := ciclo.mostra >= 0.0
	if no_menu:
		_girar_vitrine(dt)
	var onde := vitrine.position if no_menu else jogador.position
	floresta.acompanhar(onde)
	_ambiente(dt, onde, no_menu)
	ciclo.fundura = move_toward(ciclo.fundura, jogador.fundura, dt * 0.8)
	pesca.avancar(dt, jogador.ativo and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT), jogador.position)
	passar_tempo()
	fauna.set_physics_process(jogador.ativo or em_teste)   # menu aberto: os animais esperam
	if jogador.ativo:
		ciclo.avancar(dt)
		_folgar(dt)
		_auto -= dt
		if _auto < 0.0:
			_auto = 60.0
			salvar()


func _ambiente(dt: float, onde: Vector3, no_menu: bool) -> void:
	var lago := maxf(0.0, Vector2(onde.x, onde.z).distance_to(Terreno.LAGO) - Terreno.RAIO_LAGO)
	var chove := 0.0 if no_menu else clima.chuva
	som.ambiente(dt, ciclo.noite() and not no_menu, ciclo.fundura, chove, ciclo.estacao() == 3, lago, chove > 0.0 and clima.abrigado())
	som.fogos(dt, onde)
	var na_vila := vilas.any(func(v): return v.centro.distance_to(onde) < Vila.RAIO)
	som.musica(dt, 17.0 if no_menu else ciclo.hora, chove, na_vila, diario.em_festa() and na_vila)


## Resolucao automatica: baixa um degrau quando o computador nao acompanha, sobe quando sobra.
func _folgar(dt: float) -> void:
	_fps_t += dt
	_fps_n += 1
	_folga += dt
	if _fps_t < 2.5:
		return
	var fps := _fps_n / _fps_t
	_fps_t = 0.0
	_fps_n = 0
	if em_teste or not tela.opcoes.auto:
		return
	var teto: float = QUALIDADE[tela.opcoes.qualidade].escala
	var agora := get_viewport().scaling_3d_scale
	if fps < 48.0 and agora > teto * 0.8 + 0.01:
		get_viewport().scaling_3d_scale = maxf(teto * 0.8, agora - 0.07)
		_folga = 0.0
	elif fps > 58.0 and agora < teto and _folga > 25.0:
		get_viewport().scaling_3d_scale = minf(teto, agora + 0.07)
		_folga = 0.0


func _physics_process(dt: float) -> void:
	if not pronto:
		return
	# sono do jogador ou teste: o relogio saltou, as pessoas ja estao no lugar novo
	var h := ciclo.total()
	var pulou := _hora_vista >= 0.0 and absf(h - _hora_vista) > 0.05
	_hora_vista = h
	if pulou:
		clima.medir(h)   # o tempo que faz agora, nao o de antes do salto
	if jogador.ativo or em_teste or pulou:
		_festejar(dt)
	for v in vilas:
		v.chove = clima.chuva > 0.15 and ciclo.estacao() != 3
	pesca.chove = clima.chuva > 0.15
	if jogador.ativo or em_teste or falando or pulou:
		for v in vilas:
			v.viver(dt, pulou)


## Canteiros e veios seguem o relogio do jogo, inclusive quando o jogador dorme.
func passar_tempo() -> void:
	var agora := ciclo.total()
	if agora > roca.tempo:
		var est := ciclo.estacao()
		if not roca.canteiros.is_empty() and est != 3:
			for d in range(int(roca.tempo / 24.0) - 1, int(agora / 24.0) + 1):
				for c in clima.do_dia(d):
					if c[0] < agora and c[1] > roca.tempo:
						roca.passar(maxf(c[0], roca.tempo), est)
						roca.molhar()
						roca.passar(minf(c[1], agora), est)
						roca.molhar()
		roca.passar(agora, est)
	if agora - _ano_novo > 1.0:
		_ano_novo = agora
		for c in cavernas:
			c.renovar(agora)


func salvar() -> void:
	var d := {semente = semente, cortadas = floresta.cortadas.keys(), quebradas = floresta.quebradas.keys(), pegos = floresta.pegos.keys(),
		pecas = obra.salvar(), bolsa = jogador.bolsa, jogador = var_to_str(jogador.transform), hora = ciclo.hora, dia = ciclo.dia,
		cavernas = locais, veios = cavernas.map(func(c): return c.salvar()), roca = roca.salvar(), tempo_roca = roca.tempo,
		melhorias = jogador.melhorias, recordes = jogador.recordes, agua = jogador.agua, disposto_ate = jogador.disposto_ate, semente_mao = jogador.semente, fauna = fauna.salvar(),
		vilas = sitios, amizade = jogador.amizade, pedidos = jogador.pedidos, conversas = jogador.conversas, vistas = tela.mapa.vistas, diario = diario.salvar()}
	# grava ao lado e troca: uma queda no meio nao estraga o mundo salvo
	var f := FileAccess.open(arq + ".novo", FileAccess.WRITE)
	if f == null or not f.store_string(JSON.stringify(d)):
		tela.avisar("Não consegui salvar o jogo")
		return
	f.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(arq + ".novo"), ProjectSettings.globalize_path(arq))


func _ler(caminho: String) -> Variant:
	if not FileAccess.file_exists(caminho):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(caminho))


func _ler_opcoes() -> void:
	var o: Variant = _ler(ARQ_OPC)
	if o:
		for k in tela.opcoes:   # opcoes novas ficam com o valor padrao
			if o.has(k):
				tela.opcoes[k] = type_convert(o[k], typeof(tela.opcoes[k]))
	_volumes()
	_tela_cheia()


func _ajuste(nome: String, valor: Variant) -> void:
	tela.opcoes[nome] = valor
	if nome == "qualidade":
		_qualidade()
	elif nome == "auto":
		_qualidade()
	elif nome == "cheia":
		_tela_cheia()
	_volumes()
	jogador.sens = 0.0022 * tela.opcoes.sens
	var f := FileAccess.open(ARQ_OPC, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(tela.opcoes))


func _volumes() -> void:
	for n in ["musica", "efeitos", "ambiente"]:
		Som.volume(n.capitalize(), tela.opcoes[n])


func _tela_cheia() -> void:
	jogador.sens = 0.0022 * tela.opcoes.sens
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if tela.opcoes.cheia else DisplayServer.WINDOW_MODE_WINDOWED)


func _qualidade() -> void:
	var q: Dictionary = QUALIDADE[tela.opcoes.qualidade]
	get_viewport().scaling_3d_scale = q.escala
	get_viewport().msaa_3d = q.msaa
	floresta.qualidade(q.perto, q.longe, q.capim)
	ciclo.sol.directional_shadow_max_distance = q.sombra


func _notification(o: int) -> void:
	if o == NOTIFICATION_WM_CLOSE_REQUEST:
		_sair()
	elif o == NOTIFICATION_APPLICATION_FOCUS_OUT:
		AudioServer.set_bus_mute(0, true)
		if pronto and jogador.ativo:
			pausar()
	elif o == NOTIFICATION_APPLICATION_FOCUS_IN:
		AudioServer.set_bus_mute(0, false)


func _sair() -> void:
	if pronto and comecou:
		salvar()
	get_tree().quit()
