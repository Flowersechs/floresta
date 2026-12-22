class_name Diario
extends Node
## Objetivos do jogo. Com doze cumpridos, as vilas se juntam para uma festa: e o fecho da historia.

signal cumpriu(id: String)
signal convite

const META := 12
const PREMIO := 10
const LISTA := [
	["arvore", "Corte uma árvore", "Machado (1) e clique, até ela cair"],
	["cama", "Construa um lugar com cama", "B abre a construção. A cama marca sua casa no mapa"],
	["vila", "Conheça uma vila", "M abre o mapa. A fumaça das chaminés também mostra o caminho"],
	["peixe", "Pesque um peixe", "Vara (5): lance na água, espere a boia afundar e clique"],
	["pedido", "Atenda um pedido", "Cada morador precisa de alguma coisa por dia"],
	["colheita", "Colha o que você plantou", "Enxada (3), semente (E) e água todo dia, ou chuva"],
	["ensopado", "Cozinhe um ensopado", "Na fogueira, com peixe ou caça e legumes"],
	["caverna", "Entre em uma caverna", "Leve a lanterna (F)"],
	["barra", "Forje uma barra de ferro", "Fornalha, minério de ferro e carvão"],
	["caca", "Siga rastros e cace um animal", "Arco (6). Agache com Ctrl e espere ele se distrair"],
	["amigo", "Faça uma amizade", "Converse todo dia e atenda pedidos"],
	["tres", "Conheça as três vilas", "Cada uma tem gente e ofícios diferentes"],
	["moedas", "Junte 150 moedas", "Venda o que sobra para quem usa"],
	["ferramentas", "Melhore três ferramentas", "Na fornalha ou na fogueira"],
	["especies", "Pesque quatro espécies", "Cada uma tem sua hora e estação"],
	["estacoes", "Veja as quatro estações", "Cada estação dura cinco dias"],
]

var main: Node
var feitos := {}
var visitas := {}          # indice da vila -> true
var contas := {}           # o que o jogador fez: colheita, barra, ensopado, caca, pedido
var festa_dia := 0         # dia marcado; 0 = ainda nao
var festa_feita := false
var _t := 0.0


func cumprido(id: String) -> bool:
	var j: Jogador = main.jogador
	match id:
		"arvore": return main.floresta.cortadas.size() > 0
		"cama": return main.obra.pecas.any(func(p): return p.get_meta("tipo") == "cama")
		"vila": return visitas.size() > 0
		"tres": return visitas.size() >= 3
		"peixe": return j.recordes.size() > 0
		"especies": return j.recordes.size() >= 4
		"caverna": return true in main.tela.mapa.vistas
		"amigo": return j.amizade.values().any(func(v): return int(v) >= 12)
		"moedas": return j.bolsa.moeda >= 150
		"ferramentas": return j.melhorias.values().count(true) >= 3
		"estacoes": return main.ciclo.dia > Ciclo.DIAS_ESTACAO * 3
	return int(contas.get(id, 0)) > 0


func contar(id: String) -> void:
	contas[id] = int(contas.get(id, 0)) + 1


func proximo() -> Array:
	for o in LISTA:
		if not feitos.has(o[0]):
			return o
	return []


func _process(dt: float) -> void:
	_t -= dt
	if main == null or _t > 0.0 or not (main.jogador.ativo or main.em_teste):
		return
	_t = 0.5
	conferir()


func conferir() -> void:
	for v in main.vilas:
		if v.centro.distance_to(main.jogador.position) < Vila.RAIO:
			visitas[str(v.indice)] = true
	for o in LISTA:
		if not feitos.has(o[0]) and cumprido(o[0]):
			feitos[o[0]] = main.ciclo.dia
			main.jogador.bolsa.moeda += PREMIO
			main.jogador.mudou.emit()
			cumpriu.emit(o[0])
			break   # um aviso por vez
	if feitos.size() >= META and not festa_feita and festa_dia < main.ciclo.dia:
		festa_dia = main.ciclo.dia + 1   # se a pessoa faltar, marcam de novo
		convite.emit()


## A festa vai das 17h30 as 23h30 do dia marcado, em Vale Sereno.
func em_festa() -> bool:
	return festa_dia == main.ciclo.dia and main.ciclo.hora >= 17.5 and main.ciclo.hora < 23.5


## Mundo de antes do diario: o que ja foi feito conta sem encher a tela de avisos.
func reconhecer() -> int:
	for k in main.jogador.amizade:
		visitas[str(Gente.FICHAS[k].vila)] = true
	if not main.jogador.pedidos.is_empty():
		contas.pedido = 1
	var n := 0
	for o in LISTA:
		if not feitos.has(o[0]) and cumprido(o[0]):
			feitos[o[0]] = main.ciclo.dia
			main.jogador.bolsa.moeda += PREMIO
			n += 1
	return n


func salvar() -> Dictionary:
	return {feitos = feitos, visitas = visitas, contas = contas, festa_dia = festa_dia, festa_feita = festa_feita}


func carregar(d: Dictionary) -> void:
	feitos = d.get("feitos", {})
	visitas = d.get("visitas", {})
	contas = d.get("contas", {})
	festa_dia = int(d.get("festa_dia", 0))
	festa_feita = bool(d.get("festa_feita", false))
