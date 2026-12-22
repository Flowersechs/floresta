class_name Mapa
extends Control
## Mapa desenhado a partir do relevo: vilas, cama do jogador e cavernas ja visitadas.

const LADO := 256
var vistas := []           # cavernas em que o jogador ja entrou
var main: Node
var foto: ImageTexture


func preparar(m: Node) -> void:
	main = m
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	while vistas.size() < main.cavernas.size():
		vistas.append(false)


## So pinta na primeira vez que o mapa abre.
func _pintar() -> void:
	var t: Terreno = main.terreno
	var im := Image.create(LADO, LADO, false, Image.FORMAT_RGB8)
	var passo := float(Terreno.TAM) / LADO
	for j in LADO:
		for i in LADO:
			var x := (i + 0.5) * passo - Terreno.MEIO
			var z := (j + 0.5) * passo - Terreno.MEIO
			var h := t.altura(x, z)
			var c := Color("c9bd93").lerp(Color("a08f68"), clampf(h / 26.0, 0.0, 1.0))
			c = c.lerp(Color("8f9a68"), t.mascara(x, z).r * 0.45)
			var luz := (h - t.altura(x + 2.5, z + 2.5)) * 0.11
			c = c.lightened(clampf(luz, 0.0, 0.3)) if luz > 0.0 else c.darkened(clampf(-luz, 0.0, 0.4))
			if h < Terreno.NIVEL_AGUA:
				c = Color("6f93a0").darkened(clampf((Terreno.NIVEL_AGUA - h) * 0.08, 0.0, 0.3))
			elif fposmod(h, 5.0) < 0.35:
				c = c.darkened(0.12)
			im.set_pixel(i, j, c)
	foto = ImageTexture.create_from_image(im)


func _process(_dt: float) -> void:
	if main == null:
		return
	for i in main.cavernas.size():
		if not vistas[i] and main.jogador.fundura > 0.3 and main.cavernas[i].fundura(main.jogador.position) > 0.3:
			vistas[i] = true
	if visible:
		queue_redraw()


func _draw() -> void:
	if main == null:
		return
	if foto == null:
		_pintar()
	var tam := minf(size.x, size.y) * 0.84
	var r := Rect2((size - Vector2(tam, tam)) * 0.5, Vector2(tam, tam))
	draw_rect(r.grow(14), Color("4a3b28"))
	draw_rect(r.grow(9), Color("d8cba2"))
	draw_texture_rect(foto, r, false)
	var fonte := get_theme_default_font()
	var em := func(p: Vector3) -> Vector2: return r.position + (Vector2(p.x, p.z) / Terreno.TAM + Vector2(0.5, 0.5)) * tam
	var nome := func(p: Vector2, texto: String):
		var larg := fonte.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		var o := Vector2(clampf(p.x - larg * 0.5, r.position.x + 4, r.end.x - larg - 4), p.y + 26)
		draw_string_outline(fonte, o, texto, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 6, Color("e6dcb8"))
		draw_string(fonte, o, texto, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("33291b"))
	var tinta := Color("4a2f1d")
	for v in main.vilas:
		var p: Vector2 = em.call(v.centro)
		for d: Vector2 in [Vector2(-8, 2), Vector2(7, -3)]:
			draw_rect(Rect2(p + d + Vector2(-5, -2), Vector2(10, 8)), tinta)
			draw_colored_polygon(PackedVector2Array([p + d + Vector2(-7, -2), p + d + Vector2(0, -9), p + d + Vector2(7, -2)]), Color("8a4a2c"))
		nome.call(p, Vila.NOMES[v.indice])
	for i in main.cavernas.size():
		if vistas[i]:
			var p: Vector2 = em.call(main.cavernas[i].boca)
			draw_circle(p, 6, Color("241d16"))
			nome.call(p, "Caverna")
	for q in main.obra.pecas:
		if q.get_meta("tipo") == "cama":
			var p: Vector2 = em.call(q.position)
			draw_circle(p, 6, Color("a8452e"))
			nome.call(p, "Sua casa")
	var j: Vector2 = em.call(main.jogador.position)
	var a: float = -main.jogador.rotation.y
	var seta := PackedVector2Array()
	for q: Vector2 in [Vector2(0, -12), Vector2(8, 9), Vector2(0, 4), Vector2(-8, 9)]:
		seta.append(j + q.rotated(a))
	draw_colored_polygon(seta, Color("c2331f"))
	draw_polyline(seta + PackedVector2Array([seta[0]]), Color.WHITE, 1.5, true)
	draw_string(fonte, r.position + Vector2(12, 26), "N ↑", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("33291b"))
