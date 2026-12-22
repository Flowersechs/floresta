class_name Itens
## Tabelas do jogo: nomes, plantacoes, peixes e receitas.

const NOMES := {
	madeira = "Madeira", pedra = "Pedra", carvao = "Carvão", ferro = "Minério de ferro", ouro = "Ouro", barra = "Barra de ferro",
	s_trigo = "Semente de trigo", s_cebola = "Semente de cebola", s_batata = "Muda de batata-doce", s_couve = "Semente de couve", s_abobora = "Semente de abóbora",
	trigo = "Trigo", cebola = "Cebola", batata = "Batata-doce", couve = "Couve", abobora = "Abóbora",
	perca = "Perca", truta = "Truta", carpa = "Carpa", bagre = "Bagre", salmao = "Salmão",
	peixe_assado = "Peixe assado", pao = "Pão", sopa = "Sopa de legumes", abobora_assada = "Abóbora assada", ensopado = "Ensopado de peixe",
	carne = "Carne de caça", couro = "Couro", flecha = "Flecha", carne_assada = "Carne assada", ensopado_caca = "Ensopado de caça",
	moeda = "Moeda",
}

const ESTACOES := ["Primavera", "Verão", "Outono", "Inverno"]

## dias = dias de jogo com a terra molhada; epoca = estacoes em que cresce
const CULTURAS := {
	trigo = {nome = "Trigo", dias = 2.0, epoca = [0, 1, 2], rende = 3},
	cebola = {nome = "Cebola", dias = 1.5, epoca = [0, 2], rende = 3},
	batata = {nome = "Batata-doce", dias = 2.0, epoca = [0, 1], rende = 3},
	couve = {nome = "Couve", dias = 2.0, epoca = [0, 1, 2, 3], rende = 2},
	abobora = {nome = "Abóbora", dias = 3.0, epoca = [1, 2], rende = 2},
}

## horas = [inicio, fim] (pode virar a meia-noite); forca = dificuldade; cm = tamanho
const PEIXES := {
	perca = {cm = [15, 32], forca = 0.35, horas = [0, 24], epoca = [0, 1, 2, 3], peso = 5, cor = Color(0.5, 0.52, 0.3)},
	truta = {cm = [22, 55], forca = 0.55, horas = [5, 11], epoca = [0, 1, 2, 3], peso = 5, cor = Color(0.55, 0.45, 0.32)},
	carpa = {cm = [30, 80], forca = 0.65, horas = [10, 19], epoca = [0, 1, 2], peso = 3, cor = Color(0.6, 0.46, 0.22)},
	bagre = {cm = [35, 95], forca = 0.8, horas = [18, 5], epoca = [0, 1, 2, 3], peso = 5, cor = Color(0.27, 0.26, 0.23)},
	salmao = {cm = [45, 90], forca = 0.95, horas = [5, 20], epoca = [2], peso = 3, cor = Color(0.68, 0.4, 0.34)},
}

## horas de disposicao que cada comida da
const COMIDA := {ensopado_caca = 12.0, ensopado = 10.0, carne_assada = 8.0, sopa = 7.0, abobora_assada = 5.0, peixe_assado = 5.0, pao = 4.0}

## "peixe" no custo aceita qualquer especie
const RECEITAS := [
	{onde = "fogueira", nome = "Peixe assado", custo = {peixe = 1}, da = "peixe_assado"},
	{onde = "fogueira", nome = "Pão", custo = {trigo = 3}, da = "pao"},
	{onde = "fogueira", nome = "Sopa de legumes", custo = {batata = 1, cebola = 1}, da = "sopa"},
	{onde = "fogueira", nome = "Abóbora assada", custo = {abobora = 1}, da = "abobora_assada"},
	{onde = "fogueira", nome = "Ensopado de peixe", custo = {peixe = 1, batata = 1, couve = 1}, da = "ensopado"},
	{onde = "fogueira", nome = "Carne assada", custo = {carne = 1}, da = "carne_assada"},
	{onde = "fogueira", nome = "Ensopado de caça", custo = {carne = 1, batata = 1, cebola = 1}, da = "ensopado_caca"},
	{onde = "fogueira", nome = "5 flechas", custo = {madeira = 2, pedra = 1}, da = "flecha", qtd = 5},
	{onde = "fogueira", nome = "Botas macias", custo = {couro = 3}, melhora = "botas", nota = "Seus passos fazem menos barulho"},
	{onde = "fornalha", nome = "Barra de ferro", custo = {ferro = 2, carvao = 1}, da = "barra"},
	{onde = "fornalha", nome = "Machado de ferro", custo = {barra = 3, madeira = 2}, melhora = "machado", nota = "Corta com metade dos golpes"},
	{onde = "fornalha", nome = "Picareta de ferro", custo = {barra = 3, madeira = 2}, melhora = "picareta", nota = "Quebra com metade dos golpes"},
	{onde = "fornalha", nome = "Regador grande", custo = {barra = 2}, melhora = "regador", nota = "Molha também os canteiros vizinhos"},
	{onde = "fornalha", nome = "Vara reforçada", custo = {barra = 1, ouro = 2}, melhora = "vara", nota = "Cansa o peixe mais depressa"},
	{onde = "fornalha", nome = "Arco reforçado", custo = {barra = 1, couro = 2, madeira = 4}, melhora = "arco", nota = "Puxa mais rápido e atira mais forte"},
]


static func na_hora(h: float, faixa: Array) -> bool:
	return h >= faixa[0] and h < faixa[1] if faixa[0] < faixa[1] else h >= faixa[0] or h < faixa[1]


static func vazia() -> Dictionary:
	var b := {}
	for k in NOMES:
		b[k] = 0
	b.s_trigo = 6
	b.flecha = 8
	return b


static func texto_custo(custo: Dictionary) -> String:
	var t := []
	for k in custo:
		t.append("%d× %s" % [custo[k], "peixe" if k == "peixe" else NOMES[k].to_lower()])
	return ", ".join(t)
