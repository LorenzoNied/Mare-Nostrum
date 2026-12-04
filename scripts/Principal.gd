# Principal.gd — o "maestro" da partida. Controla em que fase o jogo está:
#   INICIO    -> janela de nome/cor do reino
#   NASCER    -> o jogador escolhe no mapa onde fundar (prévia em tempo real)
#   CONFIRMAR -> pergunta "Fundar aqui?"
#   JOGANDO   -> controles parecidos com o Crownage:
#       clique em terra livre perto da fronteira = conquista um pedacinho ali
#       arrastar = mover o mapa
#       botão "Reiniciar" na barra do topo = começa outra partida
extends Node2D

enum Estado { INICIO, NASCER, CONFIRMAR, JOGANDO }

const ARRASTE_MINIMO := 8.0   # pixels de tela para contar como "arrastar"

@onready var mapa: Node2D = $Mapa
@onready var icones: Node2D = $Icones
@onready var camera: Camera2D = $Camera
@onready var info: CanvasLayer = $InfoPixel
@onready var barra: CanvasLayer = $BarraTopo
@onready var tela_inicio: CanvasLayer = $TelaInicio

var estado := Estado.INICIO
var jogador: Reino

var _dados_inicio := []           # [nome do reino, nome da capital, cor]
var _local := Vector2i.ZERO       # onde o jogador clicou para fundar
var _dialogo := ConfirmationDialog.new()
var _dialogo_reiniciar := ConfirmationDialog.new()

# Prévia do território (recalculada sempre que o mouse muda de célula).
var _previa_celula := Vector2i(-99999, -99999)

# Mouse no jogo.
var _apertado := false
var _aperto_tela := Vector2.ZERO
var _mouse_fixo := Vector2i(-1, -1)  # só no teste automático: célula no lugar do mouse
var _aviso := ""
var _ultima_celula := Vector2i(-1, -1)


func _ready() -> void:
	camera.zoom_mudou.connect(_ao_mudar_zoom)
	_ao_mudar_zoom(camera.zoom.x)
	tela_inicio.confirmado.connect(_ao_confirmar_inicio)
	Territorio.crescimento_terminou.connect(_ao_terminar_crescimento)
	barra.reiniciar_pedido.connect(func(): _dialogo_reiniciar.popup_centered())
	_dialogo.title = "Fundar capital"
	_dialogo.ok_button_text = "Fundar aqui"
	_dialogo.cancel_button_text = "Escolher outro lugar"
	_dialogo.confirmed.connect(_fundar)
	_dialogo.canceled.connect(func(): estado = Estado.NASCER)
	add_child(_dialogo)
	_dialogo_reiniciar.title = "Reiniciar partida"
	_dialogo_reiniciar.dialog_text = "Começar uma nova partida?\nO reino atual será perdido."
	_dialogo_reiniciar.ok_button_text = "Reiniciar"
	_dialogo_reiniciar.cancel_button_text = "Continuar jogando"
	_dialogo_reiniciar.confirmed.connect(_reiniciar)
	add_child(_dialogo_reiniciar)
	if "--previa" in OS.get_cmdline_user_args():
		_gerar_previas()


func _ao_mudar_zoom(z: float) -> void:
	mapa.ao_mudar_zoom(z)
	for icone in icones.get_children():
		icone.ao_mudar_zoom(z)


## Ponto do mundo no centro de uma célula do mapa.
func _mundo(c: Vector2i) -> Vector2:
	return DadosMapa.mundo(Vector2(c) + Vector2(0.5, 0.5))


# ---------------- Fases da partida --------------------------------------

func _ao_confirmar_inicio(nome: String, capital: String, cor: Color) -> void:
	_dados_inicio = [nome, capital, cor]
	estado = Estado.NASCER
	camera.esquerdo_arrasta = false
	info.definir_ajuda("Clique no mapa onde quer fundar %s   ·   Arrastar: botão direito   ·   Roda: zoom" % capital)


func _fundar() -> void:
	jogador = Territorio.criar_reino(_dados_inicio[0], _dados_inicio[1], _dados_inicio[2])
	var inicio := Time.get_ticks_msec()
	var ganhos := Territorio.fundar(jogador, _local)
	print("%s fundada com %d pixels em %d ms" % [jogador.nome_capital, ganhos, Time.get_ticks_msec() - inicio])
	var icone := Node2D.new()
	icone.set_script(load("res://scripts/IconeCapital.gd"))
	icones.add_child(icone)
	icone.configurar(jogador)
	icone.ao_mudar_zoom(camera.zoom.x)
	barra.mostrar(jogador)
	estado = Estado.JOGANDO
	camera.esquerdo_arrasta = true
	camera.ir_para(_mundo(_local), Config.numero("camera", "zoom_ao_fundar", 1.5))
	mapa.definir_previa(null)
	info.definir_ajuda("Clique em terra livre perto da fronteira: conquistar   ·   Arrastar: mover o mapa   ·   Roda: zoom")


# Apaga o território de todos e volta para a tela de escolher nome e cor.
func _reiniciar() -> void:
	Territorio.reiniciar()
	get_tree().reload_current_scene()


# ---------------- Mouse e teclado ---------------------------------------

func _process(_delta: float) -> void:
	var c: Vector2i = _mouse_fixo if _mouse_fixo.x >= 0 else mapa.celula_sob_mouse()
	match estado:
		Estado.NASCER:
			_atualizar_previa(c)
		Estado.JOGANDO:
			if c != _ultima_celula:
				_ultima_celula = c
				_descrever_jogo(c)


func _unhandled_input(evento: InputEvent) -> void:
	var b := evento as InputEventMouseButton
	if b == null or b.button_index != MOUSE_BUTTON_LEFT:
		return
	if estado == Estado.NASCER and b.pressed:
		_clicar_para_fundar()
	elif estado == Estado.JOGANDO:
		if b.pressed:
			_apertado = true
			_aperto_tela = b.position
		elif _apertado:
			_apertado = false
			# Só é clique se o mouse quase não andou (senão foi arrastar o mapa).
			if b.position.distance_to(_aperto_tela) <= ARRASTE_MINIMO:
				_clicar_no_jogo(mapa.celula_sob_mouse())
				_descrever_jogo(mapa.celula_sob_mouse())


# Clique simples em terra livre perto da fronteira: conquista um pedacinho ali.
func _clicar_no_jogo(c: Vector2i) -> void:
	if not DadosMapa.dentro(c.x, c.y) or Territorio.dono(c.x, c.y) != 0:
		return
	if not DadosMapa.eh_terra(c.x, c.y):
		return
	_aviso = "" if Territorio.expandir_clique(jogador, c) else Territorio.motivo_erro


func _clicar_para_fundar() -> void:
	var c: Vector2i = mapa.celula_sob_mouse()
	if not Territorio.pode_fundar(c):
		return
	_local = c
	estado = Estado.CONFIRMAR
	var b := Biomas.nome(DadosMapa.bioma(c.x, c.y)).to_lower()
	_dialogo.dialog_text = "Fundar %s aqui?\n(%s, %d m de altitude)" % [
		_dados_inicio[1], b, DadosMapa.altitude_m(c.x, c.y)]
	_dialogo.popup_centered()


# ---------------- Prévia do território ao nascer (tempo real) -----------

func _atualizar_previa(c: Vector2i) -> void:
	if c == _previa_celula:
		return
	_previa_celula = c
	if not Territorio.pode_fundar(c):
		mapa.definir_previa(null)   # aqui não dá para fundar: fica só o mouse
		return
	var j = Territorio.preparar_previa(c)
	var img := Image.create_from_data(j.l, j.a, false, Image.FORMAT_R8, Territorio.calcular_previa(j))
	mapa.definir_previa(ImageTexture.create_from_image(img), Vector2(j.x0, j.y0))


# ---------------- Textos do painel --------------------------------------

func _ao_terminar_crescimento(cr, motivo: String) -> void:
	if motivo == "dinheiro":
		_aviso = "Parou: dinheiro insuficiente!"
	elif cr.tomados == 0:
		_aviso = "Não há terra livre para crescer aqui."
	_ultima_celula = Vector2i(-1, -1)


func _descrever_jogo(c: Vector2i) -> void:
	var linhas: Array[String] = []
	if DadosMapa.dentro(c.x, c.y) and Territorio.dono(c.x, c.y) == 0:
		var a := DadosMapa.amostra(c.x, c.y, false)
		var motivo := Territorio.motivo_nao_fundar(c, false)
		if motivo == "":
			var n := int(Config.numero("expansao", "clique_celulas", 15))
			linhas.append("Clique: conquistar ~%d células (~%s)" % [n,
				Formato.numero(Territorio.preco_pixel(a[0], jogador) * n)])
		elif a[2] & DadosMapa.F_TERRA:
			linhas.append(motivo)
	var crescendo := Territorio.crescimentos.size()
	if crescendo > 0:
		linhas.append("Crescendo: %d" % crescendo)
	if _aviso != "":
		linhas.append(_aviso)
	info.texto_extra = "\n".join(linhas)


# ---------------- Prévias (godot --path . -- --previa) ------------------
# Tira fotos da tela em lugares fixos para conferir o visual e fecha o jogo.

func _foto(nome: String) -> void:
	for k in 12:  # dá tempo de os blocos carregarem
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var pasta := ProjectSettings.globalize_path("res://tools/previas/")
	DirAccess.make_dir_recursive_absolute(pasta)
	get_viewport().get_texture().get_image().save_png(pasta + nome + ".png")
	print("Prévia: ", nome)


func _olhar(lon: float, lat: float, z: float) -> void:
	camera.position = _mundo(DadosMapa.celula_de(lon, lat))
	camera._definir_zoom(z)


func _gerar_previas() -> void:
	await get_tree().create_timer(0.5).timeout
	tela_inicio.hide()
	_olhar(12.6, 41.95, 0.4)
	await _foto("01_celulas_zoom_maximo")
	_olhar(12.0, 43.0, 0.05)
	await _foto("01b_rios_pequenos")
	_ao_confirmar_inicio("Reino de Teste", "Roma Nova", Config.cor("reino_1"))
	var roma := DadosMapa.celula_de(12.5, 41.9)
	_olhar(12.5, 41.9, 0.3)
	_mouse_fixo = roma
	await _foto("02_previa_nascer")
	_mouse_fixo = roma + Vector2i(-30, 0)
	_olhar(12.2, 41.9, 0.3)
	await _foto("02b_mouse_no_mar")
	_local = roma
	_fundar()
	await get_tree().create_timer(1.5).timeout
	camera._definir_zoom(0.3)
	await _foto("03_capital_fundada")
	# Cliques em terra livre perto da fronteira (o último é do outro lado do Tibre).
	for d in [Vector2i(12, 0), Vector2i(0, -12), Vector2i(8, 9), Vector2i(-6, 2)]:
		_clicar_no_jogo(roma + d)
		print("Clique ", d, ": ", _aviso if _aviso != "" else "ok")
	await get_tree().create_timer(2.0).timeout
	print("Outro lado do rio conquistado: ", Territorio.dono(roma.x - 6, roma.y + 2) == jogador.id)
	await _foto("04_cliques")
	_olhar(12.5, 41.9, 0.012)
	await _foto("05_de_longe")
	print("Dinheiro: %.1f · células: %d · km²: %.0f" % [jogador.dinheiro, jogador.pixels, jogador.area_km2()])
	get_tree().quit()
