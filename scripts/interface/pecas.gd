# pecas.gd — pedaços de interface com ícones, usados pelos painéis:
# um item com o número, uma receita ("[uva] 3 + [barril] 1 → [vinho] 1")
# e uma lista de custos. Passar o mouse mostra o nome do item.
class_name Pecas

const LADO := 26   # ícone pequeno, dentro de textos

## Efeitos das construções da cidade: ícone, nome curto e dica.
const EFEITOS := {
	"agua": ["recurso_agua", "água", "Água: pessoas abastecidas (crescimento mais rápido)"],
	"lazer": ["recurso_felicidade", "lazer", "Lazer: deixa o povo feliz"],
	"religiao": ["edificio_templo", "religião", "Religião: deixa o povo feliz"],
	"atratividade": ["recurso_atratividade", "atratividade", "Atratividade: vai atrair gente e comércio"],
	"desenvolvimento": ["recurso_desenvolvimento", "desenvolv.", "Desenvolvimento: bônus na produção"],
}


## Ícone + número (ex.: [tábuas] 15). Com "falta", o número fica vermelho.
static func item(id: String, quantidade: float, falta := false, lado := LADO, dica_texto := "") -> HBoxContainer:
	var caixa := HBoxContainer.new()
	caixa.add_theme_constant_override("separation", 2)
	caixa.tooltip_text = dica_texto if dica_texto != "" else Itens.nome(id)
	caixa.mouse_filter = Control.MOUSE_FILTER_STOP
	caixa.add_child(Icones.criar(id, lado))
	var n := Label.new()
	n.text = Formato.decimal(quantidade).trim_suffix(",0")
	n.add_theme_color_override("font_color", Estilo.ALERTA if falta else Estilo.CREME)
	caixa.add_child(n)
	return caixa


## Uma receita com ícones. Produção contínua: "[uva] 3 por dia". Com o
## edifício, mostra as quantidades do nível dele (e do terreno).
static func receita(r: Dictionary, e: Edificio = null) -> HBoxContainer:
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 6)
	var entradas := {}
	var saidas := {}
	for item: String in r.entradas:
		entradas[item] = e.entrada(item) if e else float(r.entradas[item])
	for item: String in r.saidas:
		if e == null:
			saidas[item] = float(r.saidas[item])
		else:
			saidas[item] = e.por_dia(item) if r.entradas.is_empty() else e.saida(item)
	if not entradas.is_empty():
		_juntar(linha, entradas)
		linha.add_child(_sinal("→"))
	_juntar(linha, saidas)
	var dias := (e.dias_lote() if e else float(r.dias))
	linha.add_child(_sinal("por dia" if entradas.is_empty() else "em %s dia%s" % [Formato.decimal(dias).trim_suffix(",0"), "" if dias == 1.0 else "s"]))
	return linha


## Efeitos de uma construção da cidade (ex.: [máscaras] +15 lazer). Com o
## edifício, já com o nível dele.
static func efeitos(t: Dictionary, e: Edificio = null) -> HBoxContainer:
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 10)
	for chave: String in t.efeitos:
		var valor := float(t.efeitos[chave]) * (e.multiplicador() if e else 1.0)
		var peca := item(EFEITOS[chave][0], valor, false, LADO, EFEITOS[chave][2])
		var numero: Label = peca.get_child(1)
		numero.text = "+%s %s" % [Formato.numero(valor) if valor >= 100.0 else Formato.decimal(valor).trim_suffix(",0"), EFEITOS[chave][1]]
		numero.add_theme_color_override("font_color", Estilo.BOM)
		linha.add_child(peca)
	return linha


## Pessoas com o ícone de população (ex.: [povo] 30 ou [povo] +15).
static func pessoas(n: int, falta: bool, prefixo := "") -> HBoxContainer:
	var caixa := item("recurso_populacao", n, falta, LADO, "Pessoas que trabalham aqui")
	var numero: Label = caixa.get_child(1)
	numero.text = prefixo + numero.text
	return caixa


## Texto cinza ao lado dos ícones (ex.: "2 espaço · obra 3 dias").
static func dica(texto: String) -> Label:
	return _sinal(texto)


## Nome do edifício no topo do cartão (Cinzel), ocupando a sobra da linha.
static func nome_de_edificio(texto: String) -> Label:
	var nome := Label.new()
	nome.text = texto
	nome.add_theme_font_override("font", Estilo.fonte_titulo())
	nome.add_theme_font_size_override("font_size", 15)
	nome.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nome.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return nome


## Custo de obra: cada item com o número; vermelho o que a cidade não tem.
static func custo(itens: Dictionary, estoque: Inventario) -> HBoxContainer:
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 8)
	for id: String in itens:
		linha.add_child(item(id, float(itens[id]), estoque.quantidade(id) < float(itens[id])))
	return linha


## Ícone de recurso da barra do topo + texto, com dica.
static func recurso(id: String, dica: String) -> Array:
	var caixa := HBoxContainer.new()
	caixa.add_theme_constant_override("separation", 4)
	caixa.tooltip_text = dica
	caixa.mouse_filter = Control.MOUSE_FILTER_STOP
	caixa.add_child(Icones.criar(id, 30))
	var l := Label.new()
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	caixa.add_child(l)
	return [caixa, l]


static func _juntar(linha: HBoxContainer, itens: Dictionary) -> void:
	var primeiro := true
	for id: String in itens:
		if not primeiro:
			linha.add_child(_sinal("+"))
		primeiro = false
		linha.add_child(item(id, float(itens[id])))


static func _sinal(texto: String) -> Label:
	var l := Label.new()
	l.text = texto
	l.add_theme_color_override("font_color", Estilo.SUAVE)
	return l
