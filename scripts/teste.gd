extends Node
## Testes automaticos: --teste=logica (sem tela) e --teste=captura (fotos e quadros por segundo).

var main: Node
var modo := ""
var falhas := 0
static var recomecou := false


func _ready() -> void:
	if modo == "novo":
		await fis(5)
		if not recomecou:
			recomecou = true
			main.obra.criar("cerca", Transform3D())
			main.jogador.bolsa.madeira = 9
			main.salvar()
			main._jogar(true)
			return
		ok(main.obra.pecas.is_empty() and main.jogador.bolsa.madeira == 0, "novo mundo comeca vazio")
		ok(FileAccess.file_exists("user://teste_novo_anterior.json"), "o mundo antigo fica guardado")
	elif modo in ["logica", "roca", "pesca", "caverna", "custo", "fauna", "salvo", "tiros", "vila", "salvo2", "clima", "diario", "abrir"]:
		await call(modo.trim_suffix("2"))
	else:
		await captura()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(main.arq))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(main.arq.replace(".json", "_anterior.json")))
	print("FIM falhas=", falhas)
	get_tree().quit(falhas)


func ok(c: bool, nome: String) -> void:
	print("ok   " if c else "FALHA ", nome)
	if not c:
		falhas += 1


func fis(n := 1) -> void:
	for i in n:
		await get_tree().physics_frame


func olhar(de: Vector3, para: Vector3) -> void:
	var j: Jogador = main.jogador
	j.position = de
	j.velocity = Vector3.ZERO
	var d := para - (de + Vector3(0, Jogador.OLHO, 0))
	j.rotation.y = atan2(-d.x, -d.z)
	j.cam.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())


func cabana(o: Construcao, x: float, z: float) -> float:
	var y: float = 0.0
	for i in 2:
		for k in 2:
			y = maxf(y, main.terreno.altura(x + i * 3, z + k * 3) + 0.35)
	var poe := func(t: String, px: float, py: float, pz: float, g := 0.0):
		return o.criar(t, Transform3D(Basis(Vector3.UP, deg_to_rad(g)), Vector3(x + px, y + py, z + pz)))
	for i in 2:
		for k in 2:
			poe.call("fundacao", i * 3, 0, k * 3)
		poe.call("parede" if i else "porta", i * 3, 0, 4.5)
		poe.call("janela", i * 3, 0, -1.5)
		poe.call("janela" if i else "parede", -1.5, 0, i * 3, 90)
		poe.call("parede", 4.5, 0, i * 3, 90)
		poe.call("telhado", i * 3, 2.7, -1.5)
		poe.call("telhado", i * 3, 2.7, 4.5, 180)
	for lado in [-1.5, 4.5]:
		poe.call("empena", lado, 2.7, 0, -90)
		poe.call("empena", lado, 2.7, 3, 90)
	poe.call("cama", 3.4, 0, -0.2, 0)
	return y


func logica() -> void:
	var j: Jogador = main.jogador
	var f: Floresta = main.floresta
	var o: Construcao = main.obra
	print("arvores=", f.arv_pos.size(), " pedras=", f.pedras.size(), " soltos=", f.soltos.size())
	await fis(60)
	ok(j.is_on_floor() and absf(j.position.y - main.terreno.altura(j.position.x, j.position.z)) < 0.25, "jogador em pe no chao")
	# cortar
	var id := 0
	for i in f.arv_pos.size():
		if f.arv_pos[i].length() < f.arv_pos[id].length():
			id = i
	var p: Vector3 = f.arv_pos[id]
	olhar(p + Vector3(1.6, 0.2, 0), p + Vector3(0, 1.4, 0))
	await fis(3)
	var c := j.raio(3.0)
	ok(not c.is_empty() and f.arvore_do_choque(c) == id, "mira acerta a arvore certa")
	for k in 5:
		j.golpear()
		await get_tree().create_timer(0.62).timeout
	await get_tree().create_timer(2.6).timeout
	ok(f.cortadas.has(id) and j.bolsa.madeira > 3, "arvore cai e rende madeira (%d)" % j.bolsa.madeira)
	olhar(p + Vector3(1.6, 0.2, 0), p + Vector3(0, 1.4, 0))
	await fis(3)
	ok(f.arvore_do_choque(j.raio(1.7)) != id if j.raio(1.7) else true, "tronco cortado nao bloqueia")
	# pedra
	j.usar(1)
	var pid := -1
	for q in f.pedras:
		if pid < 0 and f.pedras[q].vida == 4 and f.pedras[q].no.position.y > 1.0 and main.terreno.normal(f.pedras[q].no.position.x, f.pedras[q].no.position.z).y > 0.97:
			pid = q
	var pn: Node3D = f.pedras[pid].no
	olhar(pn.position + Vector3(1.6, 0.4, 0), pn.position)
	await fis(40)
	olhar(j.position, pn.position)
	for k in 9:
		if f.pedras.has(pid):
			j.golpear()
			j.velocity = Vector3.ZERO
			await get_tree().create_timer(0.62).timeout
	ok(f.quebradas.has(pid) and j.bolsa.pedra >= 4, "pedra quebra e rende (%d)" % j.bolsa.pedra)
	var sid: int = f.soltos.keys()[0]
	olhar(f.soltos[sid].no.position + Vector3(0.9, 0.1, 0), f.soltos[sid].no.position)
	await fis(3)
	j.interagir()
	ok(f.pegos.size() == 1, "pegar item solto")
	# construir mirando, com o mesmo caminho do clique
	j.usar(0)
	j.bolsa.madeira = 60
	j.bolsa.pedra = 20
	j.position = Vector3(0, main.terreno.altura(0, 0) + 0.1, 0)
	olhar(j.position, Vector3(0, main.terreno.altura(0, -4.0), -4.0))
	j.modo_obra(true)
	await fis(4)
	j.construir()
	ok(o.pecas.size() == 1 and j.bolsa.madeira == 57, "fundacao colocada e cobrada")
	var b: Transform3D = o.pecas[0].transform
	o.escolher("parede")
	o.mirar(b * Vector3(0, 0.2, -1.5), 0.0, true, j.position)
	ok(o.encaixado and o.pode and o.fantasma.position.distance_to(b * Vector3(0, 0, -1.5)) < 0.01, "parede encaixa na borda")
	o.colocar()
	o.mirar(b * Vector3(0, 1.3, -1.5), 0.0, true, j.position)
	ok(o.fantasma.position.distance_to(b * Vector3(0, 0, -1.5)) > 0.5, "nao empilha no mesmo lugar")
	o.escolher("telhado")
	o.mirar(b * Vector3(0, 3.4, -0.5), PI, true, j.position)
	var zt := (o.fantasma.transform * Vector3(0, 0, 1) - o.fantasma.position).dot(b.basis.z)
	ok(o.encaixado and absf(zt) > 0.9, "telhado encaixa sobre a parede (sentido %.1f)" % zt)
	o.escolher("porta")
	o.mirar(b * Vector3(1.5, 1.0, 0), PI / 2, true, j.position)
	ok(o.encaixado and o.pode, "porta encaixa")
	o.colocar()
	var porta: StaticBody3D = o.pecas.back()
	o.porta(porta)
	await get_tree().create_timer(0.6).timeout
	ok(absf(porta.get_node("Folha").rotation.y) > 1.5, "porta abre")
	j.modo_obra(false)
	# atravessar a porta aberta
	var pf := porta.transform
	j.position = pf * Vector3(0, 0.05, -1.0 if (pf * Vector3(0, 0, -1)).distance_to(b.origin) < (pf * Vector3(0, 0, 1)).distance_to(b.origin) else 1.0)
	var lado := signf((pf.affine_inverse() * j.position).z)
	for k in 50:
		j.velocity = pf.basis.z * -lado * 3.0
		await fis(1)
	ok(signf((pf.affine_inverse() * j.position).z) == -lado, "jogador passa pela porta")
	var antes := o.pecas.size()
	o.demolir(porta)
	ok(o.pecas.size() == antes - 1, "demolir")
	# salvar e reler
	main.salvar()
	var s: Variant = main._ler(main.arq)
	ok(s != null and s.pecas.size() == o.pecas.size() and s.cortadas.size() == 1, "salvar e ler")
	var o2 := Construcao.new()
	o2.floresta = f
	o2.terreno = main.terreno
	main.add_child(o2)
	o2.carregar(s.pecas)
	ok(o2.pecas.size() == o.pecas.size() and o2.pecas[1].transform.is_equal_approx(o.pecas[1].transform), "construcao volta igual")
	# lago
	j.position = Vector3(Terreno.LAGO.x, 0, Terreno.LAGO.y)
	await fis(240)
	ok(absf(j.position.y + 1.65 - Terreno.NIVEL_AGUA) < 0.7, "boia no lago (olho %.2f m da agua)" % (j.position.y + 1.65 - Terreno.NIVEL_AGUA))


func dormir(horas: float) -> void:
	main.ciclo.hora += horas
	while main.ciclo.hora >= 24.0:
		main.ciclo.hora -= 24.0
		main.ciclo.dia += 1
	main.ciclo.aplicar()
	main.passar_tempo()


func chao_bom() -> Vector3:
	for i in 400:
		var p := Vector3(randf_range(-9, 9), 0, randf_range(-9, 9))
		p.y = main.terreno.altura(p.x, p.z)
		if main.roca.arar(p) == "":
			return main.roca.centro(Roca.chave(p))
	return Vector3.INF


func roca() -> void:
	var j: Jogador = main.jogador
	var ro: Roca = main.roca
	var c := chao_bom()
	ok(c != Vector3.INF, "arar perto do inicio")
	var k := Roca.chave(c)
	olhar(c + Vector3(1.3, 0.05, 0), c)
	await fis(8)
	var a := j._alvo()
	ok(a.size() == 3 and a[0] == "plantar", "dica de plantar: %s" % str(a))
	j.interagir()
	ok(ro.canteiros[k].planta == "trigo" and j.bolsa.s_trigo == 5, "plantar gasta semente")
	dormir(24)
	ok(ro.canteiros[k].cresc == 0.0, "terra seca nao cresce")
	j.usar(3)
	j.agua = 2
	j.golpear()
	await get_tree().create_timer(0.7).timeout
	ok(ro.canteiros[k].agua > ro.tempo and j.agua == 1, "regar gasta agua do regador")
	dormir(24)
	var meio: float = ro.canteiros[k].cresc
	ok(absf(meio - 0.5) < 0.02, "um dia regado = metade do trigo (%.2f)" % meio)
	dormir(48)
	ok(ro.canteiros[k].cresc < 0.56, "para quando seca (%.2f)" % ro.canteiros[k].cresc)
	ro.regar(k)
	dormir(25)
	ok(ro.madura(k), "madura")
	j.interagir()
	ok(j.bolsa.trigo == 3 and j.bolsa.s_trigo >= 6 and ro.canteiros[k].planta == "", "colher da trigo e semente")
	# estacao errada
	ro.plantar(k, "trigo")
	main.ciclo.dia = 16
	dormir(1)
	ro.regar(k)
	dormir(24)
	ok(main.ciclo.estacao() == 3 and ro.canteiros[k].cresc == 0.0, "trigo nao cresce no inverno")
	ro.plantar(k, "couve")
	ro.regar(k)
	dormir(20)
	ok(ro.canteiros[k].cresc > 0.3, "couve cresce no inverno")
	# cozinha
	j.fazer(Itens.RECEITAS[1])
	ok(j.bolsa.pao == 1 and j.bolsa.trigo == 0, "assar pao")
	j.fazer(Itens.RECEITAS[1])
	ok(j.bolsa.pao == 1, "sem trigo nao assa")
	j.comer()
	ok(j.disposto() and j.bolsa.pao == 0, "comer da disposicao")
	j.bolsa.barra = 5
	j.bolsa.madeira = 2
	var rm: Dictionary = Itens.RECEITAS.filter(func(x): return x.nome == "Machado de ferro")[0]
	j.fazer(rm)
	ok(j.melhorias.machado and j.bolsa.barra == 2 and not j.pode_fazer(rm), "forjar machado uma vez so")
	var mudas := 0
	for id in main.floresta.soltos:
		mudas += int(main.floresta.soltos[id].tipo.begins_with("muda"))
	ok(mudas > 60, "plantas silvestres no mapa (%d)" % mudas)
	main.salvar()
	var s: Variant = main._ler(main.arq)
	var r2 := Roca.new()
	r2.terreno = main.terreno
	r2.floresta = main.floresta
	r2.obra = main.obra
	main.add_child(r2)
	r2.tempo = s.tempo_roca
	r2.carregar(s.roca)
	ok(r2.canteiros[k].planta == "couve" and absf(r2.canteiros[k].cresc - ro.canteiros[k].cresc) < 0.001 and s.melhorias.machado, "canteiros voltam do arquivo")
	for e in Itens.CULTURAS:
		for m in [false, true]:
			ok(Roca.pe(e, m).mesh.get_surface_count() > 0, "modelo " + e)


func margem() -> Vector3:
	for i in 60:
		var p := Vector3(Terreno.LAGO.x - 60 + i, 0, Terreno.LAGO.y + 6)
		p.y = main.terreno.altura(p.x, p.z)
		if p.y < Terreno.NIVEL_AGUA + 0.35:
			return p
	return Vector3.ZERO


func pesca() -> void:
	var j: Jogador = main.jogador
	var p: Pesca = main.pesca
	j.set_physics_process(false)
	var m := margem()
	olhar(m, Vector3(m.x + 8, Terreno.NIVEL_AGUA, m.z))
	j.usar(4)
	await fis(2)
	p.clicar(j.cam.global_position, Vector3(-1, 0.1, 0))
	ok(p.fase == "", "nao lanca em terra")
	p.clicar(j.cam.global_position, -j.cam.global_basis.z)
	ok(p.fase == "espera", "boia na agua")
	var cont := {}
	main.pesca.fisgou.connect(func(e, _c): cont[e] = cont.get(e, 0) + 1)
	for i in 600:
		p.avancar(0.05, false, j.position)
		if p.fase == "beliscou":
			break
	ok(p.fase == "beliscou", "peixe belisca")
	p.avancar(1.4, false, j.position)
	ok(p.fase == "espera", "demorar perde o peixe, linha continua")
	# robo que persegue o peixe: precisa vencer na maioria das vezes; parado, perder
	for robo in [true, false]:
		var venceu := 0
		var tempos := []
		for n in 60:
			p.recolher()
			p.clicar(j.cam.global_position, -j.cam.global_basis.z)
			p.fase = "beliscou"
			p.clicar(Vector3.ZERO, Vector3.ZERO)
			var antes: int = cont.values().reduce(func(x, y): return x + y, 0)
			var t := 0.0
			while p.fase == "briga" and t < 90.0:
				var c := p.zona + p.tamanho_zona() * 0.5 + p._vel * 0.25
				p.avancar(1.0 / 60.0, robo and c < p.peixe, j.position)
				t += 1.0 / 60.0
			tempos.append(t)
			venceu += int(cont.values().reduce(func(x, y): return x + y, 0) > antes)
		tempos.sort()
		print("     robo=", robo, " venceu ", venceu, "/60, mediana ", snappedf(tempos[30], 0.1), " s")
		ok(venceu > 45 if robo else venceu < 15, "disputa justa")
	ok(j.recordes.size() >= 2 and j.quanto("peixe") > 45, "peixes e recordes guardados %s" % str(j.recordes))
	main.ciclo.hora = 23.0
	var so_noite := true
	for i in 200:
		p._sortear()
		so_noite = so_noite and p.especie in ["perca", "bagre"]
	ok(so_noite, "especies respeitam a hora")


func caverna() -> void:
	var j: Jogador = main.jogador
	ok(main.cavernas.size() == 3, "tres cavernas: %s" % str(main.locais.map(func(l): return Vector2i(l[0], l[1]))))
	for c: Caverna in main.cavernas:
		j.position = c.boca - c.dirs[0] * 5.0
		j.position.y = main.terreno.altura(j.position.x, j.position.z) + 0.1
		j.velocity = Vector3.ZERO
		await fis(10)
		var alvo := -3
		var preso := 0
		for passo in 2400:
			var d: Vector3 = c.ponto(float(alvo)) - j.position
			d.y = 0
			if d.length() < 0.7:
				alvo += 1
				preso = 0
				if alvo > 43:
					break
			preso += 1
			if preso > 200:
				break
			j.velocity.x = d.normalized().x * 4.0
			j.velocity.z = d.normalized().z * 4.0
			await fis(1)
		var fundo := j.position.distance_to(c.ponto(43.0))
		ok(alvo > 43 and j.fundura > 0.9, "caverna %d: anda da boca ao fundo (s=%d, %.1f m)" % [c.indice, alvo, fundo])
		ok(j.position.y > c.ponto(44.0).y - 0.8, "nao atravessa o piso")
		for passo in 2400:
			var d: Vector3 = c.ponto(float(alvo)) - j.position
			d.y = 0
			if d.length() < 0.7:
				alvo -= 1
				if alvo < -4:
					break
			j.velocity.x = d.normalized().x * 4.0
			j.velocity.z = d.normalized().z * 4.0
			await fis(1)
		ok(alvo < -4 and j.fundura == 0.0 and absf(j.position.y - main.terreno.altura(j.position.x, j.position.z)) < 0.4, "sai andando (s=%d)" % alvo)
		var cont := {}
		for n in c.veios:
			cont[c.veios[n].tipo] = cont.get(c.veios[n].tipo, 0) + 1
		ok(cont.size() == 3, "veios %s" % str(cont))
	# paredes, piso e teto fechados: nenhum raio escapa de dentro do tunel
	for c: Caverna in main.cavernas:
		var furos := []
		for s in range(10, 48, 2):
			var de: Vector3 = c.ponto(float(s)) + Vector3(0, 0.6, 0)
			for i in 200:
				var y := 1.0 - 2.0 * (i + 0.5) / 200.0
				var a := i * 2.39996
				var dir := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
				var q := PhysicsRayQueryParameters3D.create(de, de + dir * 60.0, 16)
				if j.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
					# so pode escapar passando pela boca (trecho s <= 9)
					var pela_boca := false
					for b in 10:
						var alvo_b: Vector3 = c.ponto(float(b)) + Vector3(0, 1.4, 0) - de
						if alvo_b.dot(dir) > 0.0 and (alvo_b - dir * alvo_b.dot(dir)).length() < 2.2:
							pela_boca = true
					if pela_boca:
						continue
					furos.append([s, dir.snappedf(0.1)])
		ok(furos.is_empty(), "caverna %d sem furos (%d) %s" % [c.indice, furos.size(), str(furos.slice(0, 4))])
		var cores: PackedColorArray = c.get_children().filter(func(x): return x is MeshInstance3D)[0].mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		var brancos := 0
		for k in cores:
			brancos += int(k.b > 0.5)
		ok(brancos == 0, "estalactites visiveis (vertices brancos: %d)" % brancos)
	# minerar pelo caminho do clique
	var cv: Caverna = main.cavernas[0]
	var certos := 0
	j.usar(1)
	j.set_physics_process(false)
	for n in cv.veios:
		var no: Node3D = cv.veios[n].no
		var s := lerpf(13.0, 45.0, (n + 0.35) / 18.0)
		var pe := cv.ponto(s).lerp(no.position, 0.35)
		pe.y = cv.ponto(s).y
		olhar(pe, no.position)
		for afasta in 3:
			if j.global_position.distance_to(no.position) > 2.4:
				j.position = j.position.lerp(no.position * Vector3(1, 0, 1) + Vector3(0, pe.y, 0), 0.3)
		olhar(j.position, no.position)
		j._ver_caverna()
		await fis(2)
		certos += int(j.raio(3.0).get("collider") == no)
	ok(certos >= 16, "veios alcancaveis pela mira (%d/18)" % certos)
	var v: Dictionary = cv.veios[1]
	j.usar(0)
	olhar(cv.ponto(14.5), v.no.position)
	j._quebrar(v.no, 99)
	ok(j.bolsa.ferro == 2 and not v.no.visible, "veio rende ferro e some")
	main.salvar()
	ok(main._ler(main.arq).veios[0].has("1"), "veio esgotado fica salvo")
	dormir(97)
	ok(v.no.visible, "veio volta depois de quatro dias")


## Abre uma copia de um mundo salvo por uma versao anterior (tools/dados/mundo_antigo.json).
func salvo() -> void:
	var a: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/dados/mundo_antigo%s.json" % ("2" if modo == "salvo2" else "")))
	var j: Jogador = main.jogador
	ok(main.obra.pecas.size() == a.pecas.size(), "pecas construidas (%d)" % main.obra.pecas.size())
	var certo := 0
	for i in a.pecas.size():
		certo += int(main.obra.pecas[i].position.distance_to(str_to_var(a.pecas[i][1]).origin) < 0.01)
	ok(certo == a.pecas.size(), "pecas no mesmo lugar")
	ok(main.floresta.cortadas.size() == a.cortadas.size(), "arvores cortadas (%d)" % main.floresta.cortadas.size())
	ok(j.bolsa.madeira == a.bolsa.madeira and j.bolsa.pedra == a.bolsa.pedra and j.bolsa.s_trigo == a.bolsa.s_trigo, "bolsa intacta")
	ok(j.bolsa.flecha == int(a.bolsa.get("flecha", 8)) and not j.melhorias.arco, "arco e flechas (%d)" % j.bolsa.flecha)
	ok(j.position.distance_to(str_to_var(a.jogador).origin) < 0.6, "jogador onde parou")
	ok(main.fauna.bichos.size() == 32, "animais povoam o mundo antigo (%d)" % main.fauna.bichos.size())
	var jp: Vector3 = str_to_var(a.jogador).origin
	ok(main.sitios.size() == 3 and main.sitios.all(func(v): return Vector2(v[0] - jp.x, v[1] - jp.z).length() > Vila.RAIO + 5.0 and main.obra.pecas.all(func(p): return Vector2(v[0] - p.position.x, v[1] - p.position.z).length() > Vila.RAIO + 5.0)), "vilas nascem longe do jogador e da casa dele")
	ok(j.bolsa.moeda == 0 and j.is_on_floor() or j.position.distance_to(jp) < 0.6, "jogador livre")
	main.salvar()
	var b: Dictionary = main._ler(main.arq)
	var igual := true
	for i in 3:
		var w := Vila.new()
		main.add_child(w)
		w.montar(main.terreno, main.obra, main.ciclo, i, b.vilas[i][0], b.vilas[i][1])
		for k in w.casas.size():
			igual = igual and w.casas[k].xf.is_equal_approx(main.vilas[i].casas[k].xf)
		for n in w.lugares:
			igual = igual and w.lugares[n][0].p.is_equal_approx(main.vilas[i].lugares[n][0].p)
		w.queue_free()
	ok(igual and b.vilas == main.sitios, "vilas se montam iguais ao reabrir")
	for k in ["cortadas", "quebradas", "pegos", "pecas", "cavernas"]:
		ok(str(b[k]) == str(a[k]), "salvar de novo mantem " + k)


func de_lado(b: Bicho, dist: float) -> Vector3:
	return b.position + Fauna.frente(b.rumo + PI * 0.5) * dist


## Poe um animal vivo em lugar aberto e devolve de onde atirar.
func campo(e: String, dist: float) -> Bicho:
	var fa: Fauna = main.fauna
	for i in 4000:
		var p := Vector3(randf_range(-200, 200), 0, randf_range(-200, 200))
		if not fa.livre(p):
			continue
		var b := fa._nascer(e, p, 9000 + i)
		b.estado = "parado"
		b.espera = 999.0
		var de := de_lado(b, dist)
		de.y = main.terreno.altura(de.x, de.z)
		# caminho livre em toda a largura do animal, na linha reta e no alto do arco
		var limpo := true
		for lado: float in [-0.7, -0.35, 0.0, 0.35, 0.7]:
			for sobe: float in [0.0, 0.5]:
				var fim := b.position + Vector3(0, b.info.alto * 0.9 + sobe, 0) + Fauna.frente(b.rumo) * lado
				var q := PhysicsRayQueryParameters3D.create(de + Vector3(0, 1.6 + sobe, 0) + Fauna.frente(b.rumo) * lado * 0.3, fim, 1)
				limpo = limpo and main.jogador.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
		if fa.livre(de) and absf(de.y - b.position.y) < 1.5 and limpo:
			return b
		fa.bichos.erase(b)
		b.free()
	return null


func disparar(alvo: Vector3, forca := 1.0) -> void:
	var j: Jogador = main.jogador
	var de := j.position + Vector3(0, Jogador.OLHO, 0)
	var v := lerpf(14.0, 44.0, forca * 0.88)
	var tempo := de.distance_to(alvo) / v
	olhar(j.position, alvo + Vector3(0, 0.5 * Fauna.GRAV * tempo * tempo, 0))
	j.cam.position = Vector3(0, Jogador.OLHO, 0)
	await fis(1)
	j.puxada = forca
	j.atirar()


## Muitos tiros no peito em lugares sorteados: mostra para onde foi cada um que errou.
func tiros() -> void:
	var fa: Fauna = main.fauna
	var j: Jogador = main.jogador
	j.set_physics_process(false)
	main.em_teste = false
	var certos := 0
	for n in 60:
		var e: String = ["cervo", "javali", "coelho"][n % 3]
		var dist: float = [20.0, 14.0, 10.0][n % 3]
		var b := campo(e, dist)
		j.position = de_lado(b, dist)
		j.position.y = main.terreno.altura(j.position.x, j.position.z)
		j.bolsa.flecha = 5
		var alvo := b.position + Vector3(0, b.info.alto, 0) + Fauna.frente(b.rumo) * (0.3 if n % 3 < 2 else 0.0)
		await disparar(alvo)
		var f: Dictionary = fa.voando[0]
		var perto := 99.0
		var bateu := ""
		for i in 90:
			var de: Vector3 = f.no.position if is_instance_valid(f.no) else Vector3.INF
			if not fa.voando.is_empty():
				var c := j.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(de, de + (f.vel - Vector3(0, Fauna.GRAV / 60.0, 0)) / 60.0, 1, f.fora))
				if c:
					bateu = "terreno" if c.collider == main.terreno.corpo_chao else ("arvore" if main.floresta.arvore_do_choque(c) >= 0 else ("pedra" if c.collider.has_meta("pedra") else str(c.collider)))
			fa._voar(1.0 / 60.0)
			if fa.voando.is_empty():
				break
			perto = minf(perto, Geometry3D.get_closest_point_to_segment(alvo, de, f.no.position).distance_to(alvo))
		certos += int(b.morto())
		if not b.morto():
			print("     errou ", e, " bateu em ", bateu, " estado=", b.estado, " vida=", b.vida, " sangra=", b.sangra > 0, " passou a ", snappedf(perto, 0.01), " m; parou a ", snappedf(f.no.global_position.distance_to(j.position), 0.1), " de ", dist, " m; terreno abaixo ", snappedf(f.no.global_position.y - main.terreno.altura(f.no.global_position.x, f.no.global_position.z), 0.01))
		fa.bichos.erase(b)
		b.queue_free()
	ok(certos == 60, "tiros certos %d/60" % certos)


func fauna() -> void:
	var fa: Fauna = main.fauna
	var j: Jogador = main.jogador
	j.set_physics_process(false)
	ok(fa.bichos.size() == 32, "populacao (%d)" % fa.bichos.size())
	ok(fa.bichos.all(func(b): return fa.livre(b.position)), "nascem em lugar livre")
	ok(fa.ras.size() > 700, "rastros antigos (%d)" % fa.ras.size())
	# vida solta, com o jogador longe
	j.position = Vector3(0, 90, 0)
	var antes := fa.bichos.map(func(b): return b.position)
	var ini := Time.get_ticks_usec()
	fa.set_physics_process(false)
	for i in 60 * 60:
		fa._physics_process(1.0 / 60.0)
	print("     custo medio %.2f ms por passo (tudo pensando)" % ((Time.get_ticks_usec() - ini) / 3.6e6))
	var andou := 0
	for i in antes.size():
		andou += int(fa.bichos[i].position.distance_to(antes[i]) > 2.0)
	ok(andou > 12, "passeiam sozinhos (%d de 32 em 1 min)" % andou)
	ok(fa.bichos.all(func(b): return fa.livre(b.position)), "ninguem na agua, na pedra ou em tronco")
	# conferencia independente de livre(): nenhum corpo dentro de pedra ou tronco, pela fisica
	var esfera := SphereShape3D.new()
	esfera.radius = 0.12
	var dentro := 0
	for n in 1500:
		var p := fa._lugar(Vector3.ZERO, 5.0, 220.0)
		var c := PhysicsShapeQueryParameters3D.new()
		c.shape = esfera
		c.collision_mask = 2
		c.transform.origin = Vector3(p.x, main.terreno.altura(p.x, p.z) + 0.5, p.z)
		dentro += int(not j.get_world_3d().direct_space_state.intersect_shape(c, 1).is_empty())
	ok(dentro == 0, "nenhum lugar livre fica dentro de pedra ou arvore (%d de 1500)" % dentro)
	# aproximacao: de pe correndo contra agachado, vindo por tras
	for modo_a in ["correndo", "andando", "agachado"]:
		var dists := []
		for n in 6:
			var b := campo("cerva", 40.0)
			b.estado = "pastar"
			b.espera = 999.0
			var tras := -Fauna.frente(b.rumo)
			var d := 45.0
			var v: float = {correndo = 6.0, andando = 3.4, agachado = 1.6}[modo_a]
			j.agachado = modo_a == "agachado"
			j.velocity = -tras * v
			while d > 2.0 and b.estado != "fugir":
				d -= v / 60.0
				j.position = b.position + tras * d
				fa._pensar(b, 1.0 / 60.0, d)
			dists.append(d)
			fa.bichos.erase(b)
			b.free()
		dists.sort()
		print("     ", modo_a, ": foge a ", snappedf(dists[3], 0.1), " m")
		if modo_a == "correndo":
			ok(dists[3] > 15.0, "correndo espanta de longe")
		elif modo_a == "agachado":
			ok(dists[3] < 9.0, "agachado chega perto")
	j.agachado = false
	j.velocity = Vector3.ZERO
	# tiro certeiro no peito
	for caso in [["cervo", 20.0, 0.35], ["cerva", 30.0, 0.3], ["javali", 14.0, 0.35], ["coelho", 10.0, 0.0]]:
		var b := campo(caso[0], caso[1])
		j.position = de_lado(b, caso[1])
		j.position.y = main.terreno.altura(j.position.x, j.position.z)
		var tinha: int = j.bolsa.flecha
		fa.set_physics_process(false)
		await disparar(b.position + Vector3(0, b.info.alto, 0) + Fauna.frente(b.rumo) * caso[2])
		for i in 90:
			fa._voar(1.0 / 60.0)
		ok(b.morto() and j.bolsa.flecha == tinha - 1, "%s a %d m cai com tiro no peito" % caso.slice(0, 2))
		for i in 60:
			b.posar(1.0 / 60.0)
		j.position = b.position + Fauna.frente(b.rumo + PI * 0.5) * 1.6
		olhar(j.position, b.position)
		await fis(1)
		var a := j._alvo()
		ok(a.size() == 3 and a[0] == "abatido", "dica de recolher %s" % str(a.slice(2)))
		j.interagir()
		ok(j.bolsa.flecha == tinha and j.bolsa.carne > 0, "rende carne e devolve a flecha")
	# ferido na garupa: foge sangrando e cai depois
	var f := campo("cerva", 15.0)
	j.position = de_lado(f, 15.0)
	j.position.y = main.terreno.altura(j.position.x, j.position.z)
	await disparar(f.position + Vector3(0, f.info.alto, 0) + Fauna.frente(f.rumo) * -0.42)
	for i in 40:
		fa._voar(1.0 / 60.0)
	ok(f.estado == "fugir" and f.sangra > 0.0, "ferida foge")
	var de := f.position
	var correu := 0.0
	for i in 60 * 26:
		fa._physics_process(1.0 / 60.0)
		correu = maxf(correu, f.position.distance_to(de))
	ok(f.morto() and correu > 15.0, "cai depois de se afastar %.0f m" % correu)
	ok(fa.ras.any(func(x): return x.sangue), "deixa rastro de sangue")
	# errar
	var tronco: Vector3 = main.floresta.arv_pos[300]
	j.position = tronco + Vector3(6, 0, 0)
	j.position.y = main.terreno.altura(j.position.x, j.position.z)
	var no_chao := fa.no_chao.size()
	await disparar(tronco + Vector3(0, 1.5, 0))
	for i in 120:
		fa._voar(1.0 / 60.0)
	ok(fa.no_chao.size() == no_chao + 1 and fa.voando.is_empty(), "flecha errada finca e pode ser achada")
	# javali investe
	var jv := campo("javali", 7.0)
	jv.rumo = Fauna.rumo_para(de_lado(jv, 7.0) - jv.position)
	j.position = jv.position + Fauna.frente(jv.rumo) * 6.0
	j.position.y = main.terreno.altura(j.position.x, j.position.z)
	j.velocity = Vector3.ZERO
	var levou := [false]
	fa.investida.connect(func(_d): levou[0] = true)
	var encarou := false
	for i in 60 * 9:
		fa._pensar(jv, 1.0 / 60.0, jv.position.distance_to(j.position))
		encarou = encarou or jv.estado == "ameaca"
	ok(encarou and levou[0], "javali encara, investe e derruba")
	ok(jv.estado != "investir", "depois vai embora")
	# rastro diz a direcao certa
	fa._marcar(jv, Vector3(3, 0, 3), 0.0, main.ciclo.total())
	var ra := fa.rastro_perto(Vector3(3, main.terreno.altura(3, 3), 3))
	ok(ra.contains("javali") and ra.ends_with("norte"), ra)
	# receitas
	j.bolsa.madeira = 2
	j.bolsa.pedra = 1
	j.bolsa.couro = 3
	var fl: int = j.bolsa.flecha
	for rec in Itens.RECEITAS:
		if rec.nome in ["5 flechas", "Botas macias"]:
			j.fazer(rec)
	ok(j.bolsa.flecha == fl + 5 and j.melhorias.botas and j.bolsa.couro == 0, "faz flechas e botas")
	# volta do arquivo e repovoamento
	for b in fa.bichos.filter(func(x): return x.especie == "coelho").slice(0, 6):
		fa.morrer(b)
	j.position = Vector3(0, main.terreno.altura(0, 0), 0)
	var conta := func(): return fa.bichos.filter(func(x): return x.especie == "coelho" and not x.morto()).size()
	var c0: int = conta.call()
	main.salvar()
	ok(main._ler(main.arq).fauna.lista.size() == fa.bichos.filter(func(x): return not x.morto()).size(), "animais salvos")
	for i in 3:
		main.ciclo.dia += 1
		fa._novo_dia()
	ok(conta.call() > c0 and conta.call() <= c0 + 3, "coelhos voltam aos poucos (%d para %d)" % [c0, conta.call()])


## Quanto custa cada parte da imagem, em ms por quadro, na qualidade Media e na Alta.
	# fuga em muitos lugares: ninguem fica encurralado
	var x := campo("cervo", 15.0)
	var presos := 0
	for n in 150:
		var p0 := Vector3.INF
		# so lugares com saida: ilhotas entre pedras nao contam
		while p0 == Vector3.INF or not fa.livre(p0) or fa.saida_de(p0).size() < 15:
			p0 = Vector3(randf_range(-215, 215), 0, randf_range(-215, 215))
		x.position = p0
		j.position = p0 + Fauna.frente(randf() * TAU) * 9.0
		x.trilha.clear()
		x.marco = Vector3.INF
		x.vel = 0.0
		var longe := 0.0
		for i in 60 * 5:
			fa._fugir(x)
			fa._pensar(x, 1.0 / 30.0, x.position.distance_to(j.position))
			longe = maxf(longe, x.position.distance_to(p0))
		presos += int(longe < 12.0)
	ok(presos == 0, "150 fugas sem animal encurralado (%d presos)" % presos)


func custo() -> void:
	main.tela.fechar_menu()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	main.jogador.set_physics_process(false)
	main.ciclo.hora = 10.0
	main.ciclo.aplicar()
	var f: Floresta = main.floresta
	var ligar := func(l: Array, sim: bool): for n in l: n.visible = sim
	var h := func(x: float, z: float) -> Vector3: return Vector3(x, main.terreno.altura(x, z), z)
	var praca: Vector3 = main.vilas[0].centro
	for q in [1, 2]:
		main.tela.opcoes.qualidade = q
		main._qualidade()
		for lugar in [["clareira", h.call(5, 8), Vector3(-6, 2.5, -7)], ["mata", h.call(-62, 48), h.call(-62, 48) + Vector3(-10, 1.2, 6)], ["vila", h.call(praca.x + 11, praca.z + 11), praca + Vector3(0, 1.2, 0)]]:
			olhar(lugar[1], lugar[2])
			await quadros(500)
			var tudo := await quadros(500)
			var linha := "q%d %s fps=%.0f total=%.1fms" % [q, lugar[0], 1000.0 / tudo, tudo]
			var capim := []
			for k in f.celulas:
				capim.append_array(f.celulas[k])
			for parte in [["capim", capim], ["arv_perto", f.nos_perto], ["arv_longe", f.nos_longe], ["terreno", main.terreno.blocos], ["vilas", main.vilas]]:
				ligar.call(parte[1], false)
				linha += "  %s=%.1f" % [parte[0], tudo - await quadros(400)]
				ligar.call(parte[1], true)
			main.ciclo.sol.shadow_enabled = false
			linha += "  sombra=%.1f" % (tudo - await quadros(400))
			main.ciclo.sol.shadow_enabled = true
			var msaa := get_viewport().msaa_3d
			get_viewport().msaa_3d = Viewport.MSAA_DISABLED
			linha += "  msaa=%.1f" % (tudo - await quadros(400))
			get_viewport().msaa_3d = msaa
			get_viewport().scaling_3d_scale = 0.8
			linha += "  escala80=%.1f" % (tudo - await quadros(400))
			get_viewport().scaling_3d_scale = 1.0
			# chuva forte por cima de tudo
			main.clima.set_process(false)
			main.clima.gotas.visible = true
			main.clima.respingos.visible = true
			await fis(25)
			linha += "  chuva=%.1f" % (await quadros(500) - tudo)
			main.clima.gotas.visible = false
			main.clima.respingos.visible = false
			print(linha)


func quadros(ms: int) -> float:
	for i in 3:
		await get_tree().process_frame
	var n := 0
	var ini := Time.get_ticks_usec()
	while Time.get_ticks_usec() - ini < ms * 1000:
		await get_tree().process_frame
		n += 1
	return (Time.get_ticks_usec() - ini) / 1000.0 / n


func captura() -> void:
	var j: Jogador = main.jogador
	var t: Terreno = main.terreno
	var pasta := OS.get_executable_path().get_base_dir().path_join("fotos")
	DirAccess.make_dir_recursive_absolute(pasta)
	main.tela.fechar_menu()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	j.set_physics_process(false)
	var alto: float = cabana(main.obra, -8, -9)
	main.obra.criar("fogueira", Transform3D(Basis(), Vector3(-4, t.altura(-4, 0.5) + 0.12, 0.5)))
	var ch := func(x: float, z: float) -> Vector3: return Vector3(x, t.altura(x, z), z)
	var mata: Vector3 = ch.call(-62, 48)
	var margem: Vector3 = ch.call(24, -14)
	var cenas := [
		["1_clareira", 9.0, ch.call(5, 8), Vector3(-6, 2.5, -7)],
		["2_mata", 10.5, mata, mata + Vector3(-10, 1.2, 6)],
		["3_lago", 16.8, margem, Vector3(70, -1.5, -42)],
		["4_entardecer", 17.9, ch.call(3, 5), Vector3(-6, 3, -7)],
		["5_noite", 21.5, ch.call(1, 5), Vector3(-6, 1.5, -5)],
		["6_dentro", 11.0, Vector3(-8.6, alto, -5.2), Vector3(-4.5, alto + 1.2, -10)],
		["7_galho", 13.0, ch.call(-30, 60), ch.call(-30, 60) + Vector3(6, 7, 8)],
	]
	if modo == "acabamento":
		await acabamento(pasta)
		return
	if modo == "caca":
		await caca(pasta)
		return
	if modo == "vilas":
		await vilas(pasta)
		return
	if modo == "novidades":
		await novidades(pasta)
		return
	cenas = [cenas[0], cenas[1], cenas[4]
	]
	print("carregou em ", main.ms_carga, " ms")
	print("placa: ", RenderingServer.get_video_adapter_name())
	for c in cenas:
		main.ciclo.hora = c[1]
		main.ciclo.aplicar()
		olhar(c[2], c[3])
		var ini := Time.get_ticks_msec()
		while Time.get_ticks_msec() - ini < 900:
			await get_tree().process_frame
		var n := 0
		ini = Time.get_ticks_msec()
		while Time.get_ticks_msec() - ini < 1200:
			await get_tree().process_frame
			n += 1
		print("%s fps=%.0f desenhos=%d tris=%dk" % [c[0], n / 1.2, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
		await RenderingServer.frame_post_draw
		foto(pasta, c[0])
	main.ciclo.hora = 9.5
	main.ciclo.aplicar()
	olhar(ch.call(4, 2), Vector3(8, 0.6, -4))
	j.bolsa.madeira = 24
	j.bolsa.pedra = 9
	main.obra.criar("fundacao", Transform3D(Basis(), Vector3(9, t.altura(9, -5) + 0.5, -5)))
	j.indice = 3
	j.modo_obra(true)
	await fis(2)
	main.obra.mirar(main.obra.pecas.back().position + Vector3(0, 0.8, -1.4), 0.0, true, j.position)
	for k in 30:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	foto(pasta, "8_obra")
	j.modo_obra(false)
	main.tela.abrir_menu(true, false)
	for k in 5:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	foto(pasta, "9_menu")


func quadro(pasta: String, nome: String, hora: float, dia: int, de: Vector3, para: Vector3) -> void:
	main.ciclo.hora = hora
	main.ciclo.dia = dia
	main.ciclo.fundura = main.jogador.fundura
	main.ciclo.aplicar()
	olhar(de, para)
	main.jogador._ver_caverna()
	main.ciclo.fundura = main.jogador.fundura
	main.ciclo.aplicar()
	var ini := Time.get_ticks_msec()
	while Time.get_ticks_msec() - ini < 700:
		await get_tree().process_frame
	var n := 0
	ini = Time.get_ticks_msec()
	while Time.get_ticks_msec() - ini < 800:
		await get_tree().process_frame
		n += 1
	print("%s fps=%.0f" % [nome, n / 0.8])
	await RenderingServer.frame_post_draw
	foto(pasta, nome)


func caca(pasta: String) -> void:
	var fa: Fauna = main.fauna
	var j: Jogador = main.jogador
	main.tela.opcoes.qualidade = 2
	main._qualidade()
	main.em_teste = false   # congela os animais para a foto
	for b in fa.bichos.duplicate():
		fa.bichos.erase(b)
		b.queue_free()
	var h := func(x: float, z: float) -> Vector3: return Vector3(x, main.terreno.altura(x, z), z)
	var por := func(e: String, x: float, z: float, rumo: float, estado: String, vel := 0.0, fase := 0.0) -> Bicho:
		var b := fa._nascer(e, h.call(x, z), 5000)
		b.rumo = rumo
		b.estado = estado
		b.vel = vel
		fa._assentar(b)
		for i in 60:
			b.posar(0.05)
		b.fase = fase
		b.posar(0.0)
		return b
	j.usar(5)
	por.call("cervo", 1.0, -6.0, 1.9, "alerta")
	por.call("cerva", 4.5, -7.0, 1.3, "pastar")
	por.call("cerva", -2.5, -8.5, -1.2, "pastar")
	await quadro(pasta, "a_bando", 8.5, 2, h.call(3, 3), h.call(1, -6) + Vector3(0, 1.1, 0))
	j.agachado = true
	j.puxada = 1.0
	j._pose(0.0)
	j._armar()
	j.cam.fov = 58
	await quadro(pasta, "b_mira", 17.2, 2, h.call(1.5, -0.5), h.call(1, -6) + Vector3(0, 1.0, 0))
	j.puxada = 0.0
	j.usar(5)
	por.call("javali", 14.0, 8.0, 0.4, "ameaca")
	por.call("javali", 16.0, 6.5, 1.9, "pastar")
	await quadro(pasta, "c_javali", 10.0, 2, h.call(13.0, 3.2), h.call(14.4, 7.5) + Vector3(0, 0.5, 0))
	por.call("coelho", 9.0, -3.0, 1.2, "parado")
	por.call("coelho", 9.7, -3.5, 2.4, "pastar")
	await quadro(pasta, "d_coelho", 10.0, 2, h.call(8.2, -1.6) - Vector3(0, 0.9, 0), h.call(9.2, -3.1) + Vector3(0, 0.1, 0))
	var m := por.call("cerva", -7.0, 6.0, 1.0, "parado") as Bicho
	fa.morrer(m)
	m.sangra = 0.0
	for i in 30:
		m.posar(0.05)
	var w := por.call("cerva", -4.0, 9.0, 0.0, "parado") as Bicho
	w.sangra = 5.0
	for i in 8:
		fa._marcar(w, h.call(-3.2 - i * 0.45, 7.6 - i * 0.2), 1.15, main.ciclo.total())
	fa.bichos.erase(w)
	w.queue_free()
	await quadro(pasta, "e_abatida", 11.0, 2, h.call(-3.4, 8.6), h.call(-6.0, 6.4) + Vector3(0, 0.2, 0))
	por.call("cervo", 0.0, -3.0, -1.4, "fugir", 11.0, 0.25)
	por.call("cerva", -4.0, -4.0, -1.4, "fugir", 11.0, 0.7)
	await quadro(pasta, "f_fuga", 10.0, 18, h.call(1, 5), h.call(-1, -3) + Vector3(0, 1.0, 0))


func novidades(pasta: String) -> void:
	var j: Jogador = main.jogador
	var ro: Roca = main.roca
	var c: Caverna = main.cavernas[0]
	j.usar(1)
	await quadro(pasta, "a_boca", 11.0, 1, c.boca - c.dirs[0] * 7.0 + Vector3(0, main.terreno.altura(c.boca.x - c.dirs[0].x * 7, c.boca.z - c.dirs[0].z * 7) - c.boca.y, 0), c.boca + Vector3(0, 1.5, 0))
	j.lanterna.visible = true
	await quadro(pasta, "b_salao", 11.0, 1, c.ponto(19.0), c.ponto(26.0) + Vector3(0, 1.3, 0))
	await quadro(pasta, "c_fundo", 11.0, 1, c.ponto(37.0), c.ponto(44.0) + Vector3(0, 1.0, 0))
	await quadro(pasta, "d_saida", 11.0, 1, c.ponto(9.0), c.ponto(0.0) + Vector3(0, 1.4, 0))
	j.lanterna.visible = false
	var i := 0
	for z in 4:
		for x in 5:
			var p := Vector3(3.5 + x, 0, 2.5 + z)
			p.y = main.terreno.altura(p.x, p.z)
			var m: String = ro.arar(p)
			if m != "":
				print(m)
				continue
			var k := Roca.chave(p)
			ro.plantar(k, Itens.CULTURAS.keys()[x])
			ro.canteiros[k].cresc = [1.0, 1.0, 0.55, 0.0][z]
			if z % 2 == 0:
				ro.regar(k)
			else:
				ro._vestir(k)
			i += 1
	main.obra.criar("fornalha", Transform3D(Basis(), Vector3(1.0, main.terreno.altura(1, 2) + 0.05, 2)))
	j.usar(3)
	var h := func(x: float, z: float) -> Vector3: return Vector3(x, main.terreno.altura(x, z), z)
	await quadro(pasta, "e_roca", 9.5, 2, h.call(5.5, 8.4), h.call(5.4, 3.6))
	j.usar(2)
	await quadro(pasta, "f_outono", 15.5, 13, h.call(8, 9), Vector3(-6, 3, -7))
	await quadro(pasta, "g_inverno", 10.0, 18, h.call(8, 9), Vector3(-6, 3, -7))
	var m := margem()
	j.usar(4)
	olhar(m, Vector3(m.x + 8, Terreno.NIVEL_AGUA, m.z - 2))
	await fis(2)
	main.pesca.clicar(j.cam.global_position, -j.cam.global_basis.z)
	main.pesca.fase = "beliscou"
	main.pesca.clicar(Vector3.ZERO, Vector3.ZERO)
	main.pesca.progresso = 0.95
	j.pescou("truta", 41)
	await quadro(pasta, "h_pesca", 7.5, 3, m, Vector3(m.x + 9, Terreno.NIVEL_AGUA + 0.4, m.z - 2))
	j.bolsa.ferro = 5
	j.bolsa.carvao = 4
	main._oficina("fornalha")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for q in 5:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	foto(pasta, "i_forja")


func foto(pasta: String, nome: String) -> void:
	get_viewport().get_texture().get_image().save_png(pasta.path_join(nome + ".png"))


# ---------- vilas ----------

func tecla(k: Key, liga: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = liga
	Input.parse_input_event(e)


func vila() -> void:
	var j: Jogador = main.jogador
	var f: Floresta = main.floresta
	var vs: Array[Vila] = main.vilas
	await fis(3)
	ok(vs.size() == 3, "tres vilas")
	for v in vs:
		var degrau := 0.0
		for c in v.casas:
			degrau = maxf(degrau, c.sobe)
		print("     %s em (%.0f, %.0f): %d casas, alicerce ate %.1f m, %d moradores" % [Vila.NOMES[v.indice], v.centro.x, v.centro.z, v.casas.size(), degrau, v.moradores.size()])
		ok(v.casas.size() >= 3 and degrau < 2.2 and v.moradores.size() == 4 and v.centro.y > Terreno.NIVEL_AGUA + 0.8, "casas e moradores em " + Vila.NOMES[v.indice])
		ok(v.lugares.has("horta") and v.lugares.has("banca") and v.lugares.has("lenha") and v.lugares.has("poco") and (v.indice != 1 or v.lugares.has("forja")), "praca completa")
		var presos := []
		for l in v.lugares:
			for q in v.lugares[l]:
				if v.caminho(v.centro + Vector3(0, 0, 4), q.p).is_empty():
					presos.append(l)
		for i in v.casas.size():
			for b in v.casas[i].camas:
				var ate: Vector3 = v.casas[i].xf * Vector3((v.casas[i].inv * b.origin).x, 0, -0.25)
				var cam := v.caminho(v.centro + Vector3(0, 0, 4), ate)
				if cam.is_empty() or cam[-1].distance_to(Vector3(ate.x, 0, ate.z)) > 0.8:
					presos.append("cama%d" % i)
		ok(presos.is_empty(), "da para chegar em tudo %s" % [presos])
	var dentro := 0
	for id in f.arv_ref:
		dentro += int(f.na_clareira(f.arv_pos[id].x, f.arv_pos[id].z))
	ok(dentro == 0 and f.arv_ref.size() < f.arv_pos.size(), "sem arvores nas vilas, numeros mantidos (%d de %d)" % [f.arv_ref.size(), f.arv_pos.size()])
	ok(main.fauna.bichos.all(func(b): return not main.fauna.na_vila(b.position)), "animais fora das vilas")

	# um dia inteiro, uma hora por minuto, com o jogador ao lado de cada vila
	main.set_physics_process(false)
	main.fauna.set_physics_process(false)
	var na_parede := {}
	var portas := 0
	var feito := {}
	for v in vs:
		j.position = v.centro + Vector3(0, 60, 40)   # perto o bastante para andarem de verdade
		main.ciclo.hora = 5.0
		v.viver(0.0, true)
		for passo in 19 * 60 * 15:
			main.ciclo.hora = 5.0 + passo / 900.0
			v.viver(1.0 / 15.0)
			for c in v.casas:
				portas += int(c.aberta)
				c.aberta = false
			for m in v.moradores:
				if passo % 5 == 0 and m.pose == "andar":
					if v._fechado(m.position) and v._fechado(m.position + Vector3(0.3, 0, 0)) and v._fechado(m.position - Vector3(0.3, 0, 0)) and v._fechado(m.position + Vector3(0, 0, 0.3)) and v._fechado(m.position - Vector3(0, 0, 0.3)):
						na_parede[m.id] = na_parede.get(m.id, 0) + 1
				if passo % 30 == 0:
					var k: String = m.id + " " + m.pose
					feito[k] = feito.get(k, 0) + 1
			if passo == 900 * 15 - 1 or passo == 900 * 5 or passo == 900 * 18:
				var poses := v.moradores.map(func(m): return m.pose)
				if passo == 900 * 18:
					ok(poses.all(func(p): return p == "deitar"), "23h: todos na cama %s" % [poses])
				elif passo == 900 * 5:
					ok(poses.count("deitar") == 0 and poses.count("sentar") == 0, "10h: trabalhando %s" % [poses])
				else:
					ok(poses.count("sentar") >= 3, "20h: em volta do fogo %s" % [poses])
	ok(na_parede.is_empty(), "ninguem atravessa parede %s" % [na_parede])
	ok(portas > 20, "portas se abrem para passar")
	ok(feito.keys().any(func(k): return k.ends_with("lavrar")) and feito.keys().any(func(k): return k.ends_with("rachar")) and feito.has("rosa aticar"), "enxada, machado e forja em uso")
	main.set_physics_process(true)

	main.ciclo.hora = 19.0
	await fis(40)
	var tortos := []
	for w in vs:
		j.position = w.centro + Vector3(0, 30, 0)
		await fis(90)
		for q in w.moradores:
			var alt: float = q.position.y + q.pos[Morador.CABECA].y - main.terreno.altura(q.position.x, q.position.z)
			if q.ferramenta.visible or absf(q.position.y - q.alvo.p.y) > 0.01:
				alt = 0.0
			if q.pose != "sentar" or alt < 0.85 or alt > 1.35:
				tortos.append("%s %s %.2f %s" % [q.id, q.pose, alt, q.alvo.nome])
	ok(tortos.is_empty(), "19h: todos sentados na altura certa %s" % [tortos])

	# de dia: conversa e troca
	var v: Vila = vs[0]
	main.ciclo.hora = 10.0
	await fis(4)
	var m: Morador = v.moradores[1]
	ok(m.pose != "deitar", "relogio saltou, pessoas no lugar da hora")
	var fr := Fauna.frente(m.rumo)
	var perto := m.position + fr * 1.5
	for a in 12:
		var q := m.position + fr.rotated(Vector3.UP, a * TAU / 12) * 1.5
		if not v._fechado(q):
			perto = q
			break
	olhar(Vector3(perto.x, v.piso(perto) + 0.05, perto.z), m.global_position + Vector3(0, 1.3, 0))
	await fis(3)
	var a := j._alvo()
	ok(a.size() == 3 and a[0] == "morador" and a[2] == "Falar com " + m.ficha.nome, "mira na pessoa: %s" % [a])
	j.interagir()
	await fis(2)
	ok(main.tela.conversa.visible and m.conversando and not j.ativo, "conversa abre")
	ok(int(j.amizade.get(m.id, 0)) == 1, "primeira conversa do dia aproxima")
	var p := j.pedido_de(m.id)
	j.bolsa[p.item if p.item != "peixe" else "perca"] = p.qtd
	var antes: int = j.bolsa.moeda
	ok(j.entregar(m.id) and j.bolsa.moeda == antes + p.paga and j.pedido_de(m.id).is_empty() and not j.entregar(m.id), "pedido do dia: %s por %d" % [Gente.nome_item(p.item, p.qtd), p.paga])
	j.bolsa.moeda = 3
	j.bolsa.trigo = 2
	ok(not j.comprar("barra") and j.vender("trigo", 2) and j.bolsa.moeda == 5 and not j.vender("trigo"), "comprar e vender conferem saldo")
	main._jogar(false)
	ok(not main.tela.conversa.visible and not m.conversando and j.ativo, "conversa fecha")
	j.ativo = false
	# ninguem ganha dinheiro so girando mercadoria
	var furos := []
	for r in Itens.RECEITAS:
		if r.has("da") and Gente.PRECO.has(r.da):
			var custo := 0
			for k in r.custo:
				custo += (5 if k == "peixe" else Gente.PRECO[k]) * r.custo[k]
			if Gente.venda(r.da) * r.get("qtd", 1) > custo:
				furos.append(r.nome)
	for k in Gente.PRECO:
		if Gente.venda(k) >= Gente.PRECO[k]:
			furos.append(k)
	ok(furos.is_empty(), "precos sem lucro infinito %s" % [furos])
	var impossiveis := []
	for q in Gente.FICHAS:
		for d in range(1, 41):
			var pd := Gente.pedido(q, d, ((d - 1) / 5) % 4)
			var vende: int = (3 if pd.item == "peixe" else Gente.venda(pd.item)) * pd.qtd
			if pd.paga <= vende:
				impossiveis.append(q)
	ok(impossiveis.is_empty(), "pedido sempre paga mais que a venda")
	# amizade libera moveis
	ok(not j.liberada("mesa") and not j.liberada("lampiao"), "moveis comecam fechados")
	j.aproximar("iara", 24)
	ok(j.liberada("mesa") and j.liberada("lampiao") and not j.liberada("barril"), "amizade libera moveis")
	j.indice = Construcao.ORDEM.find("lampiao")
	j.construindo = true
	j._trocar(1)
	ok(Construcao.ORDEM[j.indice] == "fundacao", "roda pula peca fechada")
	j.construindo = false
	for t in ["mesa", "banco", "lampiao", "barril"]:
		main.obra.criar(t, Transform3D(Basis(), chao_bom() + Vector3(0, 0.1, 0)))
	ok(main.obra.pecas.size() == 4 and main.obra.pecas.all(func(q): return q.get_child_count() >= 2), "moveis novos se constroem")
	# construir e arar na vila: proibido
	main.obra.escolher("fogueira")
	main.obra.mirar(v.centro + Vector3(5, 0, 5), 0.0, true, Vector3.ZERO)
	ok(not main.obra.pode and main.roca.arar(v.centro + Vector3(6, 0, 0)) != "", "terra da vila e protegida")
	main.obra.escolher("")

	# o jogador entra andando em uma casa de cada vila
	for w in vs:
		var c: Dictionary = w.casas[0]
		var ini: Vector3 = c.xf * Vector3(c.px, 0, c.degrau + 1.2)
		ini.y = main.terreno.altura(ini.x, ini.z) + 0.1
		olhar(ini, c.xf * Vector3(c.px, 1.2, 0))
		j.cam.rotation.x = 0
		w.porta(0, true, 30.0)
		await get_tree().create_timer(0.6).timeout
		j.ativo = true
		tecla(KEY_W, true)
		await fis(130)
		tecla(KEY_W, false)
		j.ativo = false
		var l: Vector3 = c.inv * j.position
		ok(l.z < 1.6 and l.z > -3.0 and absf(l.y) < 0.3, "entra na casa subindo os degraus (%.1f, %.1f, %.1f)" % [l.x - c.px, l.y, l.z])
	# salvar guarda tudo
	main.salvar()
	var s: Dictionary = main._ler(main.arq)
	ok(s.vilas.size() == 3 and int(s.amizade.iara) == 24 and int(s.pedidos[m.id]) == main.ciclo.dia and s.bolsa.has("moeda") and s.vistas.size() == main.cavernas.size(), "salva vilas, amizade e pedidos")
	main.tela.mapa.visible = true
	main.tela.hud.visible = true
	await fis(3)
	ok(main.tela.mapa.foto != null or DisplayServer.get_name() == "headless", "mapa desenha")


func vilas(pasta: String) -> void:
	var j: Jogador = main.jogador
	main.tela.fechar_menu()
	var so: Array = Array(OS.get_cmdline_user_args()).filter(func(q): return q.begins_with("--vila="))
	for v: Vila in main.vilas:
		if so and int(so[0].trim_prefix("--vila=")) != v.indice:
			continue
		var n := "v%d_" % v.indice
		var alto := func(p: Vector3, h := 0.05) -> Vector3: return Vector3(p.x, main.terreno.altura(p.x, p.z) + h, p.z)
		main.ciclo.hora = 10.2
		await fis(3)
		var lado: Vector3 = (v.casas[0].porta - v.centro).normalized()
		await quadro(pasta, n + "geral", 10.2, 1, alto.call(v.centro - lado * 20.0, 1.5), v.centro + Vector3(0, 1.2, 0))
		await quadro(pasta, n + "alto", 10.4, 1, alto.call(v.centro + lado.rotated(Vector3.UP, 0.8) * 25.0, 13.0), v.centro)
		var b: Dictionary = v.lugares.banca[0]
		var fb := Fauna.frente(b.rumo)
		await quadro(pasta, n + "banca", 10.5, 1, alto.call(b.p + fb * 3.4 + fb.cross(Vector3.UP) * 1.2), b.p + Vector3(0, 1.1, 0))
		var h: Dictionary = v.lugares.horta[1]
		await quadro(pasta, n + "horta", 10.6, 1, alto.call(h.p + (v.centro - h.p).normalized() * 5.5), h.p + Vector3(0, 0.6, 0))
		var l: Dictionary = v.lugares.lenha[0]
		await quadro(pasta, n + "lenha", 10.7, 1, alto.call(l.p + Vector3(1.0, 0, 3.0)), l.p + Vector3(0.6, 0.8, 0))
		var c: Dictionary = v.casas[0]
		await quadro(pasta, n + "dentro", 10.8, 1, c.xf * Vector3(c.px, 0.05, 2.2), c.xf * Vector3(-1.2, 0.9, -2.0))
		await quadro(pasta, n + "fogo", 18.9, 1, alto.call(v.centro + Vector3(4.6, 0, 1.5)), v.centro + Vector3(0, 0.8, 0))
		await quadro(pasta, n + "noite", 21.0, 1, alto.call(v.centro - lado * 17.0, 0.6), v.centro + Vector3(0, 1.4, 0))
		await quadro(pasta, n + "sono", 23.5, 1, c.xf * Vector3(c.px, 0.05, 1.8), c.xf * Vector3(-1.6, 0.4, -1.8))
		main.ciclo.hora = 10.2
		main.ciclo.aplicar()
		await fis(4)
		var m: Morador = v.moradores[v.indice]
		var fr := Fauna.frente(m.rumo)
		olhar(alto.call(m.position + fr * 1.7), m.position + Vector3(0, 1.4, 0))
		main._conversar(m)
		await get_tree().create_timer(1.2).timeout
		await RenderingServer.frame_post_draw
		foto(pasta, n + "conversa")
		main._jogar(false)
		j.ativo = false
		if v.indice == 0:
			main.tela.mapa.visible = true
			await get_tree().create_timer(0.4).timeout
			await RenderingServer.frame_post_draw
			foto(pasta, "mapa")
			main.tela.mapa.visible = false


## Primeiro dia com chuva a partir de `de`, na estacao pedida.
func dia_de_chuva(est: int, de := 3) -> int:
	for d in range(de, de + 200):
		if ((d - 1) / Ciclo.DIAS_ESTACAO) % 4 == est and not main.clima.do_dia(d).is_empty():
			return d
	return 0


func ir_ao_tempo(total: float) -> void:
	main.ciclo.dia = int(total / 24.0)
	main.ciclo.hora = fposmod(total, 24.0)
	main.ciclo.aplicar()
	await get_tree().process_frame
	await get_tree().process_frame


func clima() -> void:
	var c: Clima = main.clima
	var j: Jogador = main.jogador
	c.ligado = true
	ok(c.do_dia(1).is_empty() and c.do_dia(2).is_empty(), "os dois primeiros dias sao secos")
	var n := 0
	for d in range(3, 203):
		n += c.do_dia(d).size()
	ok(n > 60 and n < 140, "chove em parte dos dias (%d de 200)" % n)
	ok(c.do_dia(9) == c.do_dia(9), "a previsao e sempre a mesma")
	var dia := dia_de_chuva(0)
	var ch: Array = c.do_dia(dia)[0]
	# lavoura: a chuva rega, mesmo dormindo por cima dela
	await ir_ao_tempo(ch[0] - 3.0)
	main.roca.tempo = main.ciclo.total()
	var p := chao_bom()
	ok(main.roca.canteiros.has(Roca.chave(p)), "canteiro arado")
	var k := Roca.chave(p)
	main.roca.plantar(k, "trigo")
	await ir_ao_tempo(ch[0] - 0.1)
	ok(main.roca.canteiros[k].cresc == 0.0, "seco nao cresce")
	await ir_ao_tempo(ch[1] + 2.0)
	ok(main.roca.canteiros[k].cresc > 0.03 and main.roca.canteiros[k].agua > main.ciclo.total() + 20.0, "a chuva regou o canteiro (%.2f)" % main.roca.canteiros[k].cresc)
	# telhado segura a chuva
	await ir_ao_tempo((ch[0] + ch[1]) * 0.5)
	ok(c.chuva > 0.3 and c.nublado > 0.9 and main.ciclo.nublado > 0.9, "chove no meio da janela (%.2f)" % c.chuva)
	var y := cabana(main.obra, p.x + 9.0, p.z)
	j.position = Vector3(p.x + 10.5, y + 0.2, p.z + 1.5)
	await fis(50)
	ok(c.gotas.visible and c.abrigado(), "telhado protege da chuva")
	ok(j.chao_do_pe() == "passo_madeira", "passo na madeira")
	j.position = Vector3(p.x, main.terreno.altura(p.x, p.z) + 0.1, p.z)
	await fis(50)
	ok(not c.abrigado(), "ao ar livre molha")
	ok(j.chao_do_pe() == "passo_terra", "passo na terra")
	# moradores se abrigam e voltam ao trabalho
	if ch[0] - dia * 24.0 < 8.0:
		dia = dia_de_chuva(1)
		while c.do_dia(dia)[0][0] - dia * 24.0 < 9.0:
			dia = dia_de_chuva(1, dia + 1)
		ch = c.do_dia(dia)[0]
	await ir_ao_tempo(ch[0] - 0.7)
	await fis(40)
	var fora := 0
	for v in main.vilas:
		for m in v.moradores:
			fora += int(m.alvo.nome != "casa")
	ok(fora == 12, "antes da chuva todos na rotina")
	await ir_ao_tempo(ch[0] + 1.2)
	await fis(40)
	await ir_ao_tempo(ch[0] + 1.3)
	await fis(40)
	var dentro := 0
	for v in main.vilas:
		for m in v.moradores:
			var q: Vector3 = v.casas[m.casa].inv * m.position
			dentro += int(m.alvo.nome == "casa" and absf(q.z) < 3.0 and absf(q.x) < v.casas[m.casa].nx * 1.5)
	ok(dentro == 12, "na chuva todos em casa (%d)" % dentro)
	# inverno: neva, nao rega nem prende ninguem
	dia = dia_de_chuva(3)
	ch = c.do_dia(dia)[0]
	await ir_ao_tempo((ch[0] + ch[1]) * 0.5)
	await fis(5)
	ok(c.gotas.visible and not c.respingos.visible and not main.vilas[0].chove, "no inverno a chuva vira neve")
	ok(c.previsao(dia).begins_with("neve"), "previsao fala em neve")
	# sons
	var s: Som = main.som
	for nome in s.curtos:
		ok(s.curtos[nome].all(func(a): return a != null), "som " + nome)
	ok(s.escolher(9.0, 0.0, false, false) == "manha" and s.escolher(22.0, 0.0, true, false) == "noite" and s.escolher(15.0, 0.6, false, false) == "chuva" and s.escolher(20.0, 0.0, true, true) == "vila", "trilha segue a hora, a chuva e a festa")
	for i in 60:
		s.ambiente(0.1, false, 0.0, 0.8, false, 5.0, false)
	ok(s.voltas.chuva.playing and s.voltas.agua.playing and not s.voltas.grilos.playing, "ambiente de chuva perto do lago")
	for i in 60:
		s.ambiente(0.1, true, 0.0, 0.0, false, 200.0, false)
	ok(s.voltas.grilos.playing and not s.voltas.chuva.playing and not s.voltas.agua.playing, "ambiente de noite na mata")
	s.fogos(1.0, main.vilas[0].centro)
	ok(s.no_fogo[0].playing, "fogo chia de perto")
	Som.volume("Musica", 0.0)
	ok(AudioServer.is_bus_mute(AudioServer.get_bus_index("Musica")), "volume zero cala")
	Som.volume("Musica", 0.8)


func diario() -> void:
	var d: Diario = main.diario
	var j: Jogador = main.jogador
	var v0: Vila = main.vilas[0]
	await fis(60)
	ok(d.feitos.is_empty() and d.proximo()[0] == "arvore", "comeca pelo machado")
	var moedas: int = j.bolsa.moeda
	main.floresta.cortadas[0] = true
	d.conferir()
	ok(d.feitos.has("arvore") and j.bolsa.moeda == moedas + Diario.PREMIO and main.tela.marco.text.contains("Corte"), "objetivo da moedas e aviso")
	d.conferir()
	ok(j.bolsa.moeda == moedas + Diario.PREMIO, "premio so uma vez")
	main.obra.criar("cama", Transform3D(Basis(), Vector3(0, 5, 0)))
	j.pescou("perca", 20)
	for id in ["colheita", "caca"]:
		j.fez.emit(id)
	j.bolsa.ferro = 2
	j.bolsa.carvao = 1
	for r in Itens.RECEITAS:
		if r.get("da", "") == "barra":
			j.fazer(r)
	var p := j.pedido_de("marta")
	j.bolsa["perca" if p.item == "peixe" else p.item] += p.qtd
	ok(j.entregar("marta"), "pedido entregue")
	main.tela.mapa.vistas[0] = true
	for v in main.vilas:
		j.position = v.centro + Vector3(5, 0.5, 0)
		d.conferir()
	for i in 12:
		d.conferir()
	ok(d.visitas.size() == 3 and d.feitos.has("tres"), "tres vilas visitadas")
	ok(d.feitos.has("barra") and d.feitos.has("pedido") and d.feitos.has("cama") and d.feitos.has("peixe") and d.feitos.has("caverna"), "objetivos reconhecidos (%d)" % d.feitos.size())
	ok(d.festa_dia == 0, "ainda sem festa")
	# salva e abre igual
	main.salvar()
	var lido: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(main.arq))
	var outro := Diario.new()
	outro.main = main
	outro.carregar(lido.diario)
	ok(outro.feitos.size() == d.feitos.size() and outro.visitas == d.visitas and int(outro.contas.barra) == 1, "diario volta do arquivo")
	outro.free()
	# festa
	j.amizade.marta = 12
	j.bolsa.moeda = 200
	for i in 4:
		d.conferir()
	ok(d.feitos.size() >= Diario.META, "doze objetivos (%d)" % d.feitos.size())
	d.conferir()
	ok(d.festa_dia == main.ciclo.dia + 1 and main.clima.seco == d.festa_dia, "festa marcada para amanha, sem chuva")
	await ir_ao_tempo(d.festa_dia * 24.0 + 18.2)
	j.position = v0.centro + Vector3(8, 0.6, 0)
	await fis(60)
	ok(v0.enfeite != null and v0.enfeite.visible, "praca enfeitada")
	ok(v0.moradores.size() == 12 and main.vilas[1].moradores.is_empty(), "as tres vilas na praca")
	var roda := 0
	for m in v0.moradores:
		roda += int(m.position.distance_to(v0.centro) < 13.5 and m.pose == "parado")
	ok(roda == 12, "todos em volta do fogo (%d)" % roda)
	var naroda: int = v0.moradores.filter(func(m): return m.alvo.nome == "festa").size()
	ok(naroda >= 10, "roda com lugar para todos (%d)" % naroda)
	main._conversar(v0.moradores[11])
	ok(main.tela.conversa.visible, "da para conversar na festa")
	main._jogar(false)
	for i in 20:
		main._festejar(1.0)
	ok(d.festa_feita and main.tela.painel.visible, "carta do fim")
	main._jogar(false)
	ok(not main.tela.painel.visible and j.ativo, "o jogo continua")
	await ir_ao_tempo(d.festa_dia * 24.0 + 23.7)
	await fis(5)
	ok(main.vilas.all(func(v): return v.moradores.size() == 4) and v0.moradores[0].hora_de(23.7) == "cama", "todos voltam para casa")
	ok(main.vilas[1].moradores.all(func(m): return m.position.distance_to(main.vilas[1].centro) < Vila.RAIO), "cada um na sua vila")
	await ir_ao_tempo((d.festa_dia + 1) * 24.0 + 9.0)
	await fis(5)
	d.conferir()
	ok(not v0.enfeite.visible and d.festa_dia < main.ciclo.dia, "a festa e uma so")
	# telas
	main.tela.abrir_diario()
	ok(main.tela.painel.visible and main.tela.folha.get_child_count() > 4, "diario abre")
	main._jogar(false)
	main.pausar()
	for pg in ["opcoes", "controles", "creditos", ""]:
		main.tela._ir(pg)
		await get_tree().process_frame
		ok(main.tela.caixa.get_child_count() >= 3 and main.tela.caixa.size.y < 740.0, "pagina '%s' cabe na tela (%d)" % [pg, int(main.tela.caixa.size.y)])
	main._jogar(false)
	j.ativo = false


## Fotos do acabamento.
func acabamento(pasta: String) -> void:
	var j: Jogador = main.jogador
	var c: Clima = main.clima
	var v0: Vila = main.vilas[0]
	main._por_vitrine()
	main.tela.abrir_menu(true, false)
	await retrato(pasta, "a_menu")
	main.tela._ir("opcoes")
	await retrato(pasta, "a_opcoes")
	main.tela._ir("creditos")
	await retrato(pasta, "a_creditos")
	main._jogar(false)
	c.ligado = true
	j.ativo = false
	var d := dia_de_chuva(0)
	var ch: Array = c.do_dia(d)[0]
	var alvo := v0.centro
	olhar(v0.centro + Vector3(-6.0, 0.3, 1), alvo + Vector3(4, 1.5, 0))
	j.position.y = main.terreno.altura(j.position.x, j.position.z) + 0.1
	await ir_ao_tempo(ch[0] - 2.5)
	await fis(60)
	await retrato(pasta, "b_antes")
	await ir_ao_tempo((ch[0] + ch[1]) * 0.5)
	c.set_process(true)
	await fis(60)
	await retrato(pasta, "b_chuva_vila")
	var casa: Dictionary = v0.casas[0]
	olhar(casa.xf * Vector3(casa.px + 0.5, 0.05, 1.6), casa.xf * Vector3(casa.px, 1.5, 9))
	v0.porta(0, true, 99.0)
	await fis(60)
	await retrato(pasta, "b_de_dentro")
	olhar(Vector3(0, main.terreno.altura(0, 0) + 0.1, 0), Vector3(-10, main.terreno.altura(0, 0) + 1.5, -8))
	await fis(60)
	await retrato(pasta, "b_chuva_mata")
	olhar(Vector3(24, main.terreno.altura(24, -14) + 0.1, -14), Vector3(70, -1.5, -42))
	await fis(60)
	await retrato(pasta, "b_chuva_lago")
	d = dia_de_chuva(3)
	ch = c.do_dia(d)[0]
	await ir_ao_tempo((ch[0] + ch[1]) * 0.5)
	await fis(60)
	await retrato(pasta, "b_neve")
	main.diario.feitos = {arvore = 1, cama = 1, vila = 2, peixe = 2, pedido = 3, colheita = 4}
	j.recordes = {perca = 22, truta = 41}
	main.tela.abrir_diario()
	await retrato(pasta, "c_diario")
	main._jogar(false)
	main.tela.marcar("peixe")
	j.ativo = false
	main.diario.festa_dia = d + 2
	c.seco = d + 2
	olhar(v0.centro + Vector3(-1.0, 0.3, 6.2), v0.centro + Vector3(0, 1.2, 0))
	j.position.y = main.terreno.altura(j.position.x, j.position.z) + 0.1
	await ir_ao_tempo((d + 2) * 24.0 + 18.9)
	await fis(60)
	await retrato(pasta, "d_festa")
	j.usar(0)
	olhar(v0.centro + Vector3(-6.0, 0.3, 1), v0.centro + Vector3(0, 1.2, 0))
	j.position.y = main.terreno.altura(j.position.x, j.position.z) + 0.1
	await fis(60)
	await retrato(pasta, "d_festa2")
	main.tela.abrir_carta()
	await retrato(pasta, "d_carta")


func retrato(pasta: String, nome: String) -> void:
	var ini := Time.get_ticks_msec()
	while Time.get_ticks_msec() - ini < 700:
		main.ciclo.aplicar()
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	foto(pasta, nome)


## Abre uma copia de um mundo de verdade e confere que nada se perde ao salvar de novo.
func abrir() -> void:
	var a: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(main.arq))
	await fis(30)
	main.salvar()
	var b: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(main.arq))
	for k in ["semente", "cortadas", "quebradas", "pegos", "pecas", "cavernas", "melhorias", "recordes", "vilas", "amizade", "pedidos", "dia"]:
		if a.has(k):
			ok(JSON.stringify(a[k]) == JSON.stringify(b[k]), "%s igual" % k)
	for k in a.bolsa:
		if k != "moeda":
			ok(int(a.bolsa[k]) == int(b.bolsa[k]), "bolsa: " + k)
	ok(str_to_var(a.jogador).origin.distance_to(str_to_var(b.jogador).origin) < 0.6, "mesmo lugar")
	print("     reconhecidos ", main.diario.feitos.keys(), " moedas ", main.jogador.bolsa.moeda)
