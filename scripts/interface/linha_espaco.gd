# linha_espaco.gd — a linha "Espaço urbano: 17 de 18 lotes · 1 livre" das
# abas Construir e Construções, com uma barra. Passar o mouse explica de
# onde vem o espaço e como ganhar mais (a dica também serve ao resumo).
class_name LinhaEspaco
extends HBoxContainer

const ICONE := 24
const FONTE := 15

var _texto := Label.new()
var _barra := Kit.barra(Estilo.OURO)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_constant_override("separation", 8)
	var icone := Icones.criar("tijolos", ICONE)
	icone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(icone)
	_texto.add_theme_font_size_override("font_size", FONTE)
	_texto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_texto)
	_barra.custom_minimum_size.x = 120
	_barra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_barra.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_barra)


func mostrar(c: Cidade) -> void:
	var total := c.espaco_total()
	var livre := c.espaco_livre()
	_texto.text = "Espaço urbano: %d de %d lotes · %s" % [total - livre, total, "%d livre(s)" % livre if livre > 0 else "cheio"]
	_texto.add_theme_color_override("font_color", Estilo.ALERTA if livre <= 0 else Estilo.CREME)
	_barra.value = float(total - livre) / maxi(1, total)
	(_barra.get_theme_stylebox("fill") as StyleBoxFlat).bg_color = Estilo.ALERTA if livre <= 0 else Estilo.OURO
	tooltip_text = dica(c)


## Como o espaço funciona e o que falta para o próximo aumento.
static func dica(c: Cidade) -> String:
	var linhas := PackedStringArray()
	linhas.append("Cada construção ocupa lotes de espaço urbano (quantos, está na ficha dela), mesmo desligada.")
	linhas.append("A cidade tem %d lotes como base e ganha mais %d a cada categoria nova." % [Config.numero("espaco", "base"), Config.numero("espaco", "por_nivel")])
	var n := c.nivel()
	if n < Cidade.CATEGORIAS.size():
		var minimo := Cidade.minimo_da_categoria(n + 1)
		linhas.append("Para ter mais: chegue a %s habitantes e vire %s (faltam %s)." % [Formato.numero(minimo), Cidade.CATEGORIAS[n], Formato.numero(maxf(0.0, minimo - c.habitantes()))])
	else:
		linhas.append("A cidade já está na maior categoria.")
	linhas.append("Destruir uma construção libera os lotes dela.")
	return "\n".join(linhas)
