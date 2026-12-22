class_name Gente
## Quem mora nas vilas: oficios, precos, pedidos do dia e falas.

const FICHAS := {
	marta = {nome = "Marta", vila = 0, oficio = "cozinha"},
	bento = {nome = "Bento", vila = 0, oficio = "roca"},
	iara = {nome = "Iara", vila = 0, oficio = "pesca"},
	tome = {nome = "Tomé", vila = 0, oficio = "lenha"},
	rosa = {nome = "Rosa", vila = 1, oficio = "forja"},
	caetano = {nome = "Caetano", vila = 1, oficio = "mina"},
	dora = {nome = "Dora", vila = 1, oficio = "cozinha"},
	nilo = {nome = "Nilo", vila = 1, oficio = "caca"},
	joaquim = {nome = "Joaquim", vila = 2, oficio = "pesca"},
	luzia = {nome = "Luzia", vila = 2, oficio = "roca"},
	davi = {nome = "Davi", vila = 2, oficio = "caca"},
	helena = {nome = "Helena", vila = 2, oficio = "lenha"},
}

## lugares = onde passa o dia; "peixe" vale qualquer especie
const OFICIOS := {
	cozinha = {faz = "Cozinha", lugares = ["banca", "horta", "poco", "banca"], vende = ["pao", "sopa", "ensopado"], compra = ["trigo", "cebola", "batata", "couve", "abobora", "carne", "peixe"],
		pede = [["trigo", 6], ["cebola", 4], ["batata", 4], ["couve", 3], ["carne", 2], ["peixe", 3]],
		falas = ["Sopa boa começa com cebola. O resto é paciência.", "Quem come bem trabalha melhor: um ensopado segura meio dia de serviço.", "Se achar abóbora madura, não deixe passar."]},
	roca = {faz = "Lavoura", lugares = ["horta", "horta", "poco", "horta"], vende = ["s_trigo", "s_cebola", "s_batata", "s_couve", "s_abobora"], compra = ["trigo", "cebola", "batata", "couve", "abobora"],
		pede = [["trigo", 8], ["cebola", 5], ["batata", 5], ["couve", 4], ["madeira", 12]],
		falas = ["Terra seca não cresce nada. Molhe todo dia.", "Couve aguenta até o inverno. O resto, só na estação certa.", "Cada pé colhido devolve semente. Guarde sempre umas duas."]},
	pesca = {faz = "Pesca", lugares = ["banca", "passeio", "poco", "banca"], vende = ["perca", "peixe_assado"], compra = ["peixe", "madeira"],
		pede = [["truta", 2], ["carpa", 2], ["bagre", 2], ["perca", 4], ["madeira", 8]],
		falas = ["Truta é bicho da manhã: depois das onze, desista.", "Bagre só sai de noite, no fundo. Leve a lanterna.", "Salmão sobe no outono. É quando eu não durmo."]},
	lenha = {faz = "Marcenaria", lugares = ["lenha", "lenha", "passeio", "lenha"], vende = ["madeira", "flecha"], compra = ["madeira", "couro", "barra"],
		pede = [["madeira", 20], ["pedra", 12], ["couro", 2], ["barra", 1]],
		falas = ["Tronco bom é o que cai para o lado que você quer.", "Casa sem alicerce de pedra apodrece em dois invernos.", "Com amizade, eu ensino você a fazer uns móveis."]},
	forja = {faz = "Forja", lugares = ["forja", "forja", "banca", "forja"], vende = ["carvao", "barra"], compra = ["ferro", "carvao", "ouro", "barra"],
		pede = [["ferro", 4], ["carvao", 5], ["madeira", 15], ["ouro", 1]],
		falas = ["Fogo fraco não derrete ferro. Carvão, sempre carvão.", "Uma vara com ouro na ponteira cansa qualquer peixe.", "Machado de ferro corta com metade dos golpes. Vale cada barra."]},
	mina = {faz = "Mina", lugares = ["lenha", "poco", "passeio", "banca"], vende = ["pedra", "carvao"], compra = ["ferro", "ouro", "pedra"],
		pede = [["pedra", 20], ["ferro", 3], ["pao", 2], ["carvao", 4]],
		falas = ["O ouro fica no fundo da caverna, onde quase ninguém vai.", "Veio esgotado volta com o tempo. A montanha não tem pressa.", "Entrou em caverna sem luz, saiu com galo na testa."]},
	caca = {faz = "Caça", lugares = ["passeio", "lenha", "banca", "passeio"], vende = ["flecha", "carne"], compra = ["carne", "couro", "flecha"],
		pede = [["couro", 2], ["carne", 3], ["flecha", 10], ["carne_assada", 2]],
		falas = ["Cervo ouve você correndo a mais de trinta metros. Agache.", "Siga as pegadas: elas dizem há quanto tempo o bicho passou.", "Javali não foge sempre. Se ele bufar, suba em algum lugar."]},
}

const PRECO := {madeira = 2, pedra = 2, carvao = 4, ferro = 5, ouro = 15, barra = 16, s_trigo = 2, s_cebola = 3, s_batata = 3, s_couve = 3, s_abobora = 5,
	trigo = 3, cebola = 4, batata = 4, couve = 5, abobora = 8, perca = 5, truta = 8, carpa = 9, bagre = 12, salmao = 18,
	peixe_assado = 6, pao = 9, sopa = 9, abobora_assada = 9, ensopado = 16, carne = 7, couro = 8, flecha = 2, carne_assada = 8, ensopado_caca = 17}

const ESTACAO := ["A primavera deixou o chão macio, bom de plantar.", "Que calor. De tarde, só a sombra da mata.", "As folhas estão virando. Hora de guardar lenha.", "Neve de novo. Venha se esquentar no fogo."]
const NIVEIS := [[0, "Ainda não se conhecem bem"], [4, "Conhecidos"], [12, "Amigos"], [30, "Grandes amigos"]]


static func venda(item: String) -> int:
	return maxi(1, int(PRECO[item] * 0.6))


static func nivel(pontos: int) -> String:
	var t := ""
	for n in NIVEIS:
		if pontos >= n[0]:
			t = n[1]
	return t


## Pedido do dia de cada pessoa: sempre o mesmo para o mesmo dia, e possivel na estacao.
static func pedido(quem: String, dia: int, estacao: int) -> Dictionary:
	var l: Array = OFICIOS[FICHAS[quem].oficio].pede.filter(func(p):
		return estacao in Itens.PEIXES[p[0]].epoca if Itens.PEIXES.has(p[0]) else true)
	var p: Array = l[posmod(hash(quem) / 7 + dia * 5 + dia / 3, l.size())]
	var valor: int = 7 if p[0] == "peixe" else PRECO[p[0]]
	return {item = p[0], qtd = p[1], paga = ceili(valor * p[1] * 1.15) + 2}


static func saudacao(quem: String, ciclo: Ciclo, pontos: int, chove := false, festa := false) -> String:
	var h := ciclo.hora
	var t := "Bom dia" if h > 4.0 and h < 12.0 else ("Boa tarde" if h >= 12.0 and h < 18.0 else "Boa noite")
	t += ". " if pontos < 4 else (", que bom ver você. " if pontos < 30 else ", minha amizade de sempre! ")
	var falas: Array = OFICIOS[FICHAS[quem].oficio].falas
	var k := posmod(hash(quem) + ciclo.dia + int(h / 6.0), falas.size() + 1)
	if festa:
		return "Boa noite! " + FESTA[posmod(hash(quem), FESTA.size())]
	if chove and ciclo.estacao() != 3:
		return t + CHUVA[posmod(hash(quem) + ciclo.dia, CHUVA.size())]
	return t + (ESTACAO[ciclo.estacao()] if k == falas.size() else falas[k])


const CHUVA := ["Entre, saia dessa chuva. O fogo está aceso.", "A horta agradece essa água, e eu agradeço o descanso.", "Com chuva os peixes beliscam mais e a caça escuta menos."]
const FESTA := ["Que noite! Faz anos que as três vilas não se juntavam.", "Tudo isto começou quando você chegou, sabia?", "Fique perto do fogo, a música vai longe.", "Trouxe o melhor que eu tinha para a mesa."]


static func nome_item(k: String, qtd := 1) -> String:
	return "%d× %s" % [qtd, "peixe de qualquer tipo" if k == "peixe" else Itens.NOMES[k].to_lower()]
