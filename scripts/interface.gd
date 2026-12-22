class_name Interface
extends CanvasLayer

signal jogar(novo: bool)
signal sair
signal ajuste(nome: String, valor: Variant)
signal fechou_oficina
signal abriu_diario

const TINTA := Color(0.96, 0.94, 0.88)
var jogador: Jogador
var ciclo: Ciclo
var hud := Control.new()
var menu := ColorRect.new()
var caixa := VBoxContainer.new()
var recursos := _rotulo(20)
var relogio := _rotulo(18)
var aviso := _rotulo(19)
var dica := _rotulo(18)
var obra := _rotulo(17)
var barra := HBoxContainer.new()
var ferramentas := HBoxContainer.new()
var bolsa := _rotulo(15)
var oficina := ColorRect.new()
var lista := VBoxContainer.new()
var onde := ""
var medidor := Control.new()
var conversa := PanelContainer.new()
var papo := VBoxContainer.new()
var mapa := Mapa.new()
var pesca: Pesca
var carregando := _rotulo(20)
var _some := 0.0
var _some_marco := 0.0
var opcoes := {sens = 1.0, qualidade = 1, cheia = true, auto = true, musica = 0.8, efeitos = 0.9, ambiente = 0.9}
var marco := _rotulo(21)
var proximo := _rotulo(15)
var painel := ColorRect.new()
var folha := VBoxContainer.new()
var sombra := TextureRect.new()
var clima: Clima
var diario: Diario
var obra_ref: Construcao
var pagina := ""
var _tem_salvo := false
var _em_jogo := false

const TINTA_PAPEL := Color("33291b")
const CONTROLES := """W A S D   andar
Shift   correr          Espaço   pular          Ctrl   agachar
Mouse   olhar          Clique   usar a ferramenta
1 a 6 ou roda   trocar de ferramenta
E   pegar, plantar, colher, conversar, abrir portas
Q   trocar de semente          C   comer
F   lanterna
B   construir   (R gira, G encaixe, X demole)
M   mapa          J   diário
F11   tela cheia          Esc   pausar

O jogo salva sozinho a cada minuto e ao sair."""
const CREDITOS := """Floresta foi feito com Godot Engine (licença MIT).

Modelos e texturas: Poly Haven (CC0)
Pessoas: MakeHuman (CC0)
Gravações do OpenGameArt.org, todas em CC0:
chuva, trovão, floresta, grilos, fogo, rio, passos,
portas, água, madeira e metal. Entre os autores:
Fantozzi, Corsica_S, qubodup e rubberduck.
Músicas: compostas e tocadas por programa, para este jogo.

Obrigado a quem dá seu trabalho ao domínio público."""


func _rotulo(tam: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", TINTA)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
	l.add_theme_constant_override("shadow_offset_y", 1)
	l.add_theme_constant_override("shadow_outline_size", 5)
	return l


func _por(no: Control, pai: Control, ancora: int, desl := Vector2.ZERO) -> void:
	pai.add_child(no)
	no.set_anchors_and_offsets_preset(ancora, Control.PRESET_MODE_MINSIZE, 22)
	no.grow_horizontal = Control.GROW_DIRECTION_BOTH if ancora in [Control.PRESET_CENTER, Control.PRESET_CENTER_BOTTOM, Control.PRESET_CENTER_TOP] else no.grow_horizontal
	no.position += desl


func _ready() -> void:
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 18)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hud)
	_por(recursos, hud, Control.PRESET_TOP_LEFT)
	_por(bolsa, hud, Control.PRESET_TOP_LEFT, Vector2(0, 34))
	_por(relogio, hud, Control.PRESET_TOP_RIGHT)
	relogio.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_por(aviso, hud, Control.PRESET_CENTER_TOP, Vector2(0, 60))
	_por(dica, hud, Control.PRESET_CENTER, Vector2(0, 70))
	_por(marco, hud, Control.PRESET_CENTER_TOP, Vector2(0, 14))
	marco.modulate.a = 0.0
	marco.add_theme_color_override("font_color", Color(1.0, 0.87, 0.55))
	_por(proximo, hud, Control.PRESET_TOP_RIGHT, Vector2(0, 58))
	proximo.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	proximo.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var mira := ColorRect.new()
	mira.color = Color(1, 1, 1, 0.8)
	mira.custom_minimum_size = Vector2(4, 4)
	_por(mira, hud, Control.PRESET_CENTER)
	mira.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var baixo := VBoxContainer.new()
	baixo.alignment = BoxContainer.ALIGNMENT_END
	_por(baixo, hud, Control.PRESET_CENTER_BOTTOM)
	baixo.grow_vertical = Control.GROW_DIRECTION_BEGIN
	obra.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	baixo.add_child(obra)
	barra.add_theme_constant_override("separation", 6)
	baixo.add_child(barra)
	ferramentas.add_theme_constant_override("separation", 6)
	ferramentas.alignment = BoxContainer.ALIGNMENT_CENTER
	baixo.add_child(ferramentas)
	for i in Jogador.FERRAMENTAS.size():
		var pf := PanelContainer.new()
		var lf := _rotulo(14)
		lf.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lf.custom_minimum_size = Vector2(92, 0)
		pf.add_child(lf)
		ferramentas.add_child(pf)
	medidor.set_anchors_preset(Control.PRESET_FULL_RECT)
	medidor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	medidor.draw.connect(_desenhar_pesca)
	hud.add_child(medidor)
	_montar_oficina()
	mapa.visible = false
	hud.add_child(mapa)
	for i in Construcao.ORDEM.size():
		var p: Dictionary = Construcao.PECAS[Construcao.ORDEM[i]]
		var pc := PanelContainer.new()
		var l := _rotulo(14)
		l.text = "%d\n%s" % [(i + 1) % 10, p.nome] if i < 10 else "roda\n" + p.nome
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.custom_minimum_size = Vector2(72, 0)
		pc.add_child(l)
		barra.add_child(pc)

	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.color = Color(0.05, 0.07, 0.05, 0.62)
	add_child(menu)
	# no menu inicial so o lado esquerdo escurece: a paisagem fica a mostra
	var gd := GradientTexture2D.new()
	var gg := Gradient.new()
	gg.colors = PackedColorArray([Color(0.03, 0.05, 0.03, 0.86), Color(0.03, 0.05, 0.03, 0.62), Color(0.03, 0.05, 0.03, 0.0)])
	gg.offsets = PackedFloat32Array([0.0, 0.3, 0.62])
	gd.gradient = gg
	sombra.texture = gd
	sombra.set_anchors_preset(Control.PRESET_FULL_RECT)
	sombra.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sombra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sombra.visible = false
	menu.add_child(sombra)
	caixa.add_theme_constant_override("separation", 10)
	caixa.custom_minimum_size.x = 340
	_por(caixa, menu, Control.PRESET_CENTER_LEFT, Vector2(60, 0))
	caixa.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(carregando)
	carregando.text = "Plantando a floresta…"
	carregando.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	carregando.grow_horizontal = Control.GROW_DIRECTION_BOTH
	menu.color.a = 1.0
	hud.visible = false


func _botao(texto: String, f: Callable) -> Button:
	var b := Button.new()
	b.text = texto
	b.custom_minimum_size.y = 46
	b.add_theme_font_size_override("font_size", 19)
	b.pressed.connect(f)
	caixa.add_child(b)
	return b


func abrir_menu(tem_salvo: bool, em_jogo: bool) -> void:
	carregando.visible = false
	_tem_salvo = tem_salvo
	_em_jogo = em_jogo
	pagina = ""
	menu.visible = true
	hud.visible = false
	refazer_menu()


func refazer_menu() -> void:
	menu.color.a = 0.62 if _em_jogo else 0.0
	sombra.visible = not _em_jogo
	for c in caixa.get_children():
		caixa.remove_child(c)
		c.queue_free()
	var t := _rotulo(64 if pagina == "" and not _em_jogo else 40)
	t.text = {opcoes = "Opções", controles = "Controles", creditos = "Créditos"}.get(pagina, "Pausado" if _em_jogo else "Floresta")
	caixa.add_child(t)
	match pagina:
		"opcoes": _pagina_opcoes()
		"controles": _texto_menu(CONTROLES, 17)
		"creditos": _texto_menu(CREDITOS, 16)
		_:
			_pagina_inicial()
			return
	_botao("Voltar", _ir.bind("")).grab_focus()


func _ir(p: String) -> void:
	pagina = p
	refazer_menu()


func _texto_menu(t: String, tam: int) -> void:
	var l := _rotulo(tam)
	l.text = t
	caixa.add_child(l)


func _pagina_inicial() -> void:
	_botao("Continuar" if _em_jogo or _tem_salvo else "Jogar", func(): jogar.emit(false)).grab_focus()
	if _tem_salvo and not _em_jogo:
		var b := _botao("Novo mundo", func(): pass)
		b.pressed.connect(func():
			if b.has_meta("certeza"):
				jogar.emit(true)
			else:
				b.set_meta("certeza", true)
				b.text = "Trocar o mundo atual? Clique de novo")
	if _em_jogo:
		_botao("Diário (J)", func():
			menu.visible = false
			abriu_diario.emit())
	_botao("Opções", _ir.bind("opcoes"))
	_botao("Controles", _ir.bind("controles"))
	_botao("Créditos", _ir.bind("creditos"))
	_botao("Salvar e sair" if _em_jogo else "Sair", func(): sair.emit())


func _pagina_opcoes() -> void:
	for n in [["musica", "Música"], ["ambiente", "Natureza e chuva"], ["efeitos", "Passos e ferramentas"]]:
		_regua(n[1], n[0], 0.0, 1.0)
	_regua("Sensibilidade do mouse", "sens", 0.3, 2.5)
	var troca := func(nome: String, valor: Variant):
		ajuste.emit(nome, valor)
		refazer_menu()
	_botao("Qualidade: " + ["Baixa", "Média", "Alta"][opcoes.qualidade], func(): troca.call("qualidade", (opcoes.qualidade + 1) % 3))
	_botao("Resolução automática: " + ("sim" if opcoes.auto else "não"), func(): troca.call("auto", not opcoes.auto)).tooltip_text = "Baixa um pouco a nitidez quando o jogo fica pesado"
	_botao("Tela cheia: " + ("sim" if opcoes.cheia else "não"), func(): troca.call("cheia", not opcoes.cheia))


func _regua(texto: String, nome: String, de: float, ate: float) -> void:
	var l := _rotulo(16)
	l.text = texto
	caixa.add_child(l)
	var s := HSlider.new()
	s.min_value = de
	s.max_value = ate
	s.step = 0.05
	s.value = opcoes[nome]
	s.custom_minimum_size.y = 20
	s.value_changed.connect(func(v): ajuste.emit(nome, v))
	caixa.add_child(s)


# ---------- diario ----------

func _limpar_painel(larg: float) -> void:
	for c in folha.get_children():
		folha.remove_child(c)
		c.queue_free()
	folha.custom_minimum_size.x = larg
	painel.visible = true
	hud.visible = false


func _escrever(pai: Control, texto: String, tam: int, cor := TINTA_PAPEL, larg := 0.0) -> Label:
	var l := Label.new()
	l.text = texto
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", cor)
	if larg > 0.0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = larg
	pai.add_child(l)
	return l


func abrir_diario() -> void:
	_limpar_painel(1000)
	var fraca := Color(TINTA_PAPEL, 0.72)
	_escrever(folha, "Diário", 34)
	var hoje := "Hoje: %s.   Amanhã: %s." % [clima.previsao(ciclo.dia), clima.previsao(ciclo.dia + 1)]
	_escrever(folha, "%s     %s" % [ciclo.texto(), hoje], 16, fraca)
	var n := diario.feitos.size()
	var frase := "%d de %d objetivos. Com %d, as vilas preparam uma festa." % [n, Diario.LISTA.size(), Diario.META]
	if diario.festa_feita:
		frase = "%d de %d objetivos. A festa já virou lembrança boa; a floresta continua sua." % [n, Diario.LISTA.size()]
	elif diario.festa_dia >= ciclo.dia:
		frase = "Festa em Vale Sereno %s, das 18h às 23h." % ("hoje" if diario.festa_dia == ciclo.dia else "amanhã")
	_escrever(folha, frase, 17)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 30)
	g.add_theme_constant_override("v_separation", 7)
	folha.add_child(g)
	for o in Diario.LISTA:
		var feito: bool = diario.feitos.has(o[0])
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", -2)
		g.add_child(v)
		_escrever(v, ("✓  " if feito else "○  ") + o[1], 17, Color("3f6b2f") if feito else TINTA_PAPEL)
		_escrever(v, "     " + o[2], 13, Color(TINTA_PAPEL, 0.45 if feito else 0.75), 485)
	var rec := []
	for e in jogador.recordes:
		rec.append("%s %d cm" % [Itens.NOMES[e].to_lower(), int(jogador.recordes[e])])
	if rec:
		_escrever(folha, "Maiores peixes: " + ", ".join(rec), 15, fraca)
	_botao_troca(folha, "Fechar (J)", true, func(): fechou_oficina.emit())


func abrir_carta() -> void:
	_limpar_painel(640)
	_escrever(folha, "Uma noite em Vale Sereno", 32)
	var c := "As três vilas em volta do mesmo fogo. Fazia anos que isso não acontecia.\n\nVocê chegou com um machado e umas sementes. No dia %d, há quem guarde lugar para você no tronco, quem separe o melhor peixe e quem pergunte por onde você andou.\n\nMarta serve mais um prato. A música recomeça." % ciclo.dia
	_escrever(folha, c, 18, TINTA_PAPEL, 640)
	var amigos := jogador.amizade.values().filter(func(v): return int(v) >= 12).size()
	_escrever(folha, "Dias na floresta: %d     Peças construídas: %d     Amizades: %d\nEspécies pescadas: %d     Objetivos: %d de %d" % [ciclo.dia, obra_ref.pecas.size(), amigos, jogador.recordes.size(), diario.feitos.size(), Diario.LISTA.size()], 16, Color(TINTA_PAPEL, 0.8))
	_escrever(folha, "Presente das vilas: 100 moedas e 3 ensopados.", 16)
	_botao_troca(folha, "Continuar vivendo aqui", true, func(): fechou_oficina.emit())


func marcar(id: String) -> void:
	for o in Diario.LISTA:
		if o[0] == id:
			marco.text = "Objetivo cumprido: %s   +%d moedas" % [o[1], Diario.PREMIO]
	_some_marco = 5.0


func progresso(f: float) -> void:
	carregando.text = "Plantando a floresta… %d%%" % int(f * 100)


func fechar_menu() -> void:
	carregando.visible = false
	menu.visible = false
	hud.visible = true
	atualizar()


func _montar_oficina() -> void:
	oficina.set_anchors_preset(Control.PRESET_FULL_RECT)
	oficina.color = Color(0.05, 0.07, 0.05, 0.55)
	oficina.visible = false
	add_child(oficina)
	lista.add_theme_constant_override("separation", 8)
	lista.custom_minimum_size.x = 560
	_por(lista, oficina, Control.PRESET_CENTER)
	lista.grow_vertical = Control.GROW_DIRECTION_BOTH
	var fundo := StyleBoxFlat.new()
	fundo.bg_color = Color(0.05, 0.07, 0.05, 0.78)
	fundo.set_content_margin_all(22)
	fundo.set_corner_radius_all(6)
	conversa.add_theme_stylebox_override("panel", fundo)
	conversa.visible = false
	conversa.custom_minimum_size.x = 500
	add_child(conversa)
	conversa.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE, 40)
	conversa.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	conversa.grow_vertical = Control.GROW_DIRECTION_BOTH
	papo.add_theme_constant_override("separation", 9)
	conversa.add_child(papo)
	painel.set_anchors_preset(Control.PRESET_FULL_RECT)
	painel.color = Color(0.05, 0.07, 0.05, 0.5)
	painel.visible = false
	add_child(painel)
	var papel := StyleBoxFlat.new()
	papel.bg_color = Color("e2d6b0")
	papel.border_color = Color("6b553a")
	papel.set_border_width_all(3)
	papel.set_corner_radius_all(5)
	papel.set_content_margin_all(24)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", papel)
	folha.add_theme_constant_override("separation", 10)
	pc.add_child(folha)
	painel.add_child(pc)
	pc.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	pc.grow_horizontal = Control.GROW_DIRECTION_BOTH
	pc.grow_vertical = Control.GROW_DIRECTION_BOTH


func abrir_oficina(lugar: String) -> void:
	onde = lugar
	oficina.visible = true
	hud.visible = false
	for c in lista.get_children():
		lista.remove_child(c)
		c.queue_free()
	var t := _rotulo(34)
	t.text = "Fogueira" if lugar == "fogueira" else "Fornalha"
	lista.add_child(t)
	for r in Itens.RECEITAS:
		if r.onde != lugar:
			continue
		var b := Button.new()
		var feito: bool = r.has("melhora") and jogador.melhorias[r.melhora]
		var nota: String = r.get("nota", "")
		if r.get("da", "") in Itens.COMIDA:
			nota = "%d horas de disposição" % Itens.COMIDA[r.da]
		var tenho := "   (você tem %d)" % jogador.bolsa[r.da] if r.has("da") and jogador.bolsa[r.da] else ""
		b.text = "%s: %s%s%s" % [r.nome, "pronto" if feito else Itens.texto_custo(r.custo), tenho, "\n" + nota if nota else ""]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y = 50
		b.add_theme_font_size_override("font_size", 17)
		b.disabled = not jogador.pode_fazer(r)
		b.pressed.connect(func():
			jogador.fazer(r)
			abrir_oficina(onde))
		lista.add_child(b)
	var f := Button.new()
	f.text = "Voltar (Esc)"
	f.custom_minimum_size.y = 44
	f.pressed.connect(func(): fechou_oficina.emit())
	lista.add_child(f)


func _botao_troca(pai: Control, texto: String, pode: bool, f: Callable) -> void:
	var b := Button.new()
	b.text = texto
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size.y = 34
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 16)
	b.disabled = not pode
	b.pressed.connect(f)
	pai.add_child(b)


## Conversa: fala, pedido do dia e trocas. Shift + clique troca de cinco em cinco.
func abrir_conversa(m: Morador) -> void:
	conversa.visible = true
	hud.visible = false
	for c in papo.get_children():
		papo.remove_child(c)
		c.queue_free()
	var pontos := int(jogador.amizade.get(m.id, 0))
	var t := _rotulo(30)
	t.text = m.ficha.nome
	papo.add_child(t)
	var s := _rotulo(15)
	s.modulate.a = 0.8
	s.text = "%s em %s   %s" % [m.oficio.faz, Vila.NOMES[m.ficha.vila], Gente.nivel(pontos)]
	papo.add_child(s)
	var f := _rotulo(18)
	f.text = Gente.saudacao(m.id, ciclo, pontos, clima.chuva > 0.15, m.vila.festa)
	f.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	f.custom_minimum_size.x = 440
	papo.add_child(f)
	var de_novo := func(): abrir_conversa(m)
	var p := jogador.pedido_de(m.id)
	var lp := _rotulo(17)
	lp.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lp.custom_minimum_size.x = 440
	if p.is_empty():
		lp.text = "Obrigado pela ajuda de hoje. Amanhã talvez eu precise de outra coisa."
		papo.add_child(lp)
	else:
		lp.text = "Hoje preciso de %s. Pago %d moedas." % [Gente.nome_item(p.item, p.qtd), p.paga]
		papo.add_child(lp)
		_botao_troca(papo, "Entregar (você tem %d)" % jogador.quanto(p.item), jogador.quanto(p.item) >= p.qtd, func():
			jogador.entregar(m.id)
			de_novo.call())
	var lm := _rotulo(17)
	lm.text = "Você tem %d moedas" % jogador.bolsa.moeda
	papo.add_child(lm)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 14)
	papo.add_child(cols)
	var lados := [VBoxContainer.new(), VBoxContainer.new()]
	for i in 2:
		lados[i].size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cols.add_child(lados[i])
		var tl := _rotulo(16)
		tl.text = ["Comprar (moedas)", "Vender (moedas)"][i]
		lados[i].add_child(tl)
	for k in m.oficio.vende:
		_botao_troca(lados[0], "%s   %d" % [Itens.NOMES[k], Gente.PRECO[k]], jogador.bolsa.moeda >= Gente.PRECO[k], func():
			jogador.comprar(k, mini(5, jogador.bolsa.moeda / Gente.PRECO[k]) if Input.is_key_pressed(KEY_SHIFT) else 1)
			de_novo.call())
	var tem := []
	for k in m.oficio.compra:
		for e in (Itens.PEIXES.keys() if k == "peixe" else [k]):
			if jogador.bolsa[e] > 0:
				tem.append(e)
	for k in tem:
		_botao_troca(lados[1], "%s (%d)   %d" % [Itens.NOMES[k], jogador.bolsa[k], Gente.venda(k)], true, func():
			jogador.vender(k, mini(5, jogador.bolsa[k]) if Input.is_key_pressed(KEY_SHIFT) else 1)
			de_novo.call())
	if tem.is_empty():
		var nada := _rotulo(15)
		nada.modulate.a = 0.75
		nada.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nada.text = "Compro: " + ", ".join(m.oficio.compra.map(func(k): return "peixe" if k == "peixe" else Itens.NOMES[k].to_lower())) + "."
		lados[1].add_child(nada)
	var d := _rotulo(14)
	d.modulate.a = 0.7
	d.text = "Shift + clique: cinco de uma vez"
	papo.add_child(d)
	_botao_troca(papo, "Até logo (Esc)", true, func(): fechou_oficina.emit())


## Barra da pesca: segure o botao para subir a faixa e manter o peixe dentro dela.
func _desenhar_pesca() -> void:
	if pesca == null or pesca.fase != "briga":
		return
	var c := medidor.size * Vector2(0.64, 0.5)
	var alt := 300.0
	var r := Rect2(c.x, c.y - alt * 0.5, 34, alt)
	medidor.draw_rect(r.grow(4), Color(0, 0, 0, 0.5))
	var tz := pesca.tamanho_zona()
	medidor.draw_rect(Rect2(r.position.x, r.end.y - (pesca.zona + tz) * alt, 34, tz * alt), Color(0.45, 0.72, 0.4, 0.85))
	medidor.draw_circle(Vector2(r.position.x + 17, r.end.y - pesca.peixe * alt), 9.0, Color(0.95, 0.85, 0.6))
	medidor.draw_rect(Rect2(r.end.x + 12, r.position.y - 4, 10, alt + 8), Color(0, 0, 0, 0.5))
	medidor.draw_rect(Rect2(r.end.x + 14, r.end.y - pesca.progresso * alt, 6, pesca.progresso * alt), Color(0.95, 0.7, 0.35))


func avisar(t: String, segundos := 2.4) -> void:
	if _some > 3.0 and segundos < 3.0:
		return   # um recado longo na tela nao e atropelado por "+1 pedra"
	aviso.text = t
	_some = segundos


func atualizar() -> void:
	recursos.text = "Madeira %d    Pedra %d" % [jogador.bolsa.madeira, jogador.bolsa.pedra]
	var tem := []
	for k in jogador.bolsa:
		if jogador.bolsa[k] > 0 and k != "madeira" and k != "pedra" and k != "flecha":
			tem.append("%s %d" % [Itens.NOMES[k], jogador.bolsa[k]])
	bolsa.text = "\n".join(tem)
	ferramentas.visible = not jogador.construindo
	for i in Jogador.FERRAMENTAS.size():
		var nome: String = Jogador.FERRAMENTAS[i]
		if i == 3:
			nome += " %d" % jogador.agua
		elif i == 5:
			nome += " %d" % jogador.bolsa.flecha
		ferramentas.get_child(i).get_child(0).text = "%d\n%s" % [i + 1, nome]
		ferramentas.get_child(i).modulate.a = 1.0 if i == jogador.ferramenta else 0.5
	barra.visible = jogador.construindo
	obra.visible = jogador.construindo
	if jogador.construindo:
		var t: String = Construcao.ORDEM[jogador.indice]
		var p: Dictionary = Construcao.PECAS[t]
		var custo := "%d madeira" % p.madeira + (" e %d pedra" % p.pedra if p.pedra else "")
		obra.text = "%s: %s\nClique colocar   R girar   G encaixe   X demolir   B sair" % [p.nome, custo]
		for i in barra.get_child_count():
			var id: String = Construcao.ORDEM[i]
			barra.get_child(i).visible = jogador.liberada(id)
			barra.get_child(i).modulate = Color(1, 1, 1, 1.0 if i == jogador.indice else 0.55) if jogador.tem(id) else Color(1, 0.6, 0.55, 1.0 if i == jogador.indice else 0.5)


func _process(dt: float) -> void:
	if hud.visible:
		_some -= dt
		_some_marco -= dt
	marco.modulate.a = clampf(_some_marco * 2.0, 0.0, 1.0)
	aviso.modulate.a = clampf(_some * 2.0, 0.0, 1.0)
	if jogador and hud.visible:
		relogio.text = ciclo.texto() + ("\nDisposição %dh" % ceili(jogador.disposto_ate - ciclo.total()) if jogador.disposto() else "")
		relogio.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		medidor.queue_redraw()
		var o := diario.proximo() if diario else []
		proximo.text = "" if o.is_empty() else "%s\nJ  diário" % o[1]
		if diario and diario.festa_dia == ciclo.dia and not diario.festa_feita:
			proximo.text = "Festa em Vale Sereno às 18h\nJ  diário   M  mapa"
		dica.text = jogador.dica
