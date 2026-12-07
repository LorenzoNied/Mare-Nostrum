# resumo_cidade.gd — coluna da esquerda do painel da cidade: o resumo em
# letras grandes (gente, trabalhadores, espaço, crescimento, comida, bens
# necessários e desejados, impostos) e, no fim, o botão que abre a janela
# de consumo detalhado (ConsumoCidade). Passar o mouse explica cada conta.
class_name ResumoCidade
extends VBoxContainer

const LARGURA := 280
const ICONE := 32
const FONTE := 18

var _cidade: Cidade
var _linhas := VBoxContainer.new()


func _ready() -> void:
	custom_minimum_size.x = LARGURA
	add_theme_constant_override("separation", 8)
	add_child(Estilo.secao("Resumo"))
	_linhas.add_theme_constant_override("separation", 6)
	_linhas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_linhas)
	var botao := Kit.vestir_botao(Estilo.botao("Estatísticas de consumo", func() -> void:
		ConsumoCidade.abrir(self, _cidade)))
	botao.icon = Icones.textura("recurso_satisfacao")
	botao.add_theme_constant_override("icon_max_width", 24)
	botao.tooltip_text = "O trabalho, o que o povo consome por dia, o que foi atendido e o que está faltando."
	add_child(botao)


func mostrar(c: Cidade) -> void:
	_cidade = c
	for filho in _linhas.get_children():
		filho.queue_free()
	_linha("recurso_populacao", "Habitantes", Formato.numero(c.habitantes()), Estilo.CREME, c.categoria())
	_trabalhadores(c)
	_linha("recurso_satisfacao", "Livres", Formato.numero(c.moradores_livres()), Estilo.CREME, "Pessoas que podem ir trabalhar numa obra nova.")
	_linha("tijolos", "Espaço urbano", "%d / %d" % [c.espaco_total() - c.espaco_livre(), c.espaco_total()],
		Estilo.ALERTA if c.espaco_livre() <= 0 else Estilo.CREME, LinhaEspaco.dica(c))
	var fator := Estatisticas.fator_crescimento(c)
	_linha("recurso_felicidade", "Crescimento", "× " + Formato.decimal(fator), Estilo.BOM if fator >= 1.0 else Estilo.ALERTA,
		"Multiplica o crescimento do dia: felicidade (×%s a ×%s), bens necessários (×%s a ×%s) e água (até +%d%%)." % [
			Formato.decimal(Config.numero("felicidade", "crescimento_minimo")), Formato.decimal(Config.numero("felicidade", "crescimento_maximo")),
			Formato.decimal(Config.numero("necessarios", "crescimento_sem")), Formato.decimal(Config.numero("necessarios", "crescimento_com")),
			roundi(Config.numero("agua", "bonus_maximo") * 100.0)])
	var saldo := c.saldo_de_comida()
	_linha("recurso_comida", "Comida por dia", ("+" if saldo >= 0.0 else "−") + Formato.decimal(absf(saldo)), Estilo.BOM if saldo >= 0.0 else Estilo.ALERTA,
		"Produção de comida menos o que o povo come, em pontos por dia.")
	_bens(c, "tunica", "Necessários", c.satisfacao, Necessidades.pedido(c),
		"Roupa, louça, vinho...: o que o povo precisa. Atendidos, a população cresce de ×%s (nada) a ×%s (tudo)." % [
			Formato.decimal(Config.numero("necessarios", "crescimento_sem")), Formato.decimal(Config.numero("necessarios", "crescimento_com"))])
	_bens(c, "joias", "Desejados", c.desejos_atendidos, Necessidades.desejos(c),
		"Não são obrigatórios: atendidos, aumentam o imposto (até +%d%%) e a felicidade." % roundi(Config.numero("impostos", "bonus_desejos") * 100.0))
	_imposto(c)


# Parte atendida ontem de uma lista de bens; a dica diz o que falta.
func _bens(c: Cidade, icone: String, nome: String, parte: float, lista: Dictionary, explica: String) -> void:
	if lista.is_empty():
		_linha(icone, nome, "—", Estilo.SUAVE, explica + "\nO povo desta categoria ainda não pede nenhum.")
		return
	var faltam := PackedStringArray()
	for item: String in lista:
		if c.atendidos.get(item, 1.0 if c.estoque.quantidade(item) >= lista[item] else 0.0) < 0.99:
			faltam.append(Itens.nome(item))
	var cor := Estilo.BOM if parte >= 0.99 else (Estilo.OURO if parte >= 0.5 else Estilo.ALERTA)
	_linha(icone, nome, "%d%%" % roundi(parte * 100.0), cor,
		explica + "\n" + ("Faltando: %s." % ", ".join(faltam) if not faltam.is_empty() else "Nada faltando."))


# "Impostos +14/dia", com a conta na dica.
func _imposto(c: Cidade) -> void:
	var conta := Impostos.conta(c)
	var linhas := PackedStringArray([
		"Base: %s habitantes × %s = %s" % [Formato.numero(c.habitantes()), ("%.2f" % Config.numero("impostos", "por_habitante")).replace(".", ","), Formato.decimal(conta.base)],
		"Bens desejados: +%d%%" % roundi(conta.desejos * 100.0),
		"Atratividade: +%d%% (cheio com %s pontos para cada 100 habitantes)" % [roundi(conta.atratividade * 100.0), Formato.decimal(Config.numero("impostos", "atratividade_por_100"))],
		"Felicidade: ×%s (abaixo de %d%% o povo paga menos)" % [Formato.decimal(conta.felicidade), roundi(Config.numero("impostos", "felicidade_sem_corte"))],
		"Entra no ouro do reino na virada do dia."])
	_linha("recurso_denario", "Impostos", "+%s/dia" % Formato.decimal(conta.total), Estilo.OURO, "\n".join(linhas))


# "Trabalhadores 73 de 100" e a barra (vermelha quando falta gente).
func _trabalhadores(c: Cidade) -> void:
	var vagas := c.empregados()
	var tem := mini(c.habitantes(), vagas)
	var parte := Trabalho.parte_ocupada(c)
	var falta := parte < 1.0
	_linha("ferramentas", "Trabalhadores", "%s de %s" % [Formato.numero(tem), Formato.numero(vagas)], Estilo.ALERTA if falta else Estilo.CREME,
		("Faltam %s pessoas: cada edifício recebe parte da equipe e rende só %d%%." % [Formato.numero(vagas - tem),
		roundi(pow(parte, Config.numero("trabalho", "expoente")) * 100.0)]) if falta else "Todas as vagas dos edifícios (em obra e ativos) têm gente.")
	var barra := Kit.barra(Estilo.ALERTA if falta else Estilo.BOM)
	barra.value = parte
	barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_linhas.add_child(barra)


func _linha(icone: String, nome: String, valor: String, cor: Color, dica: String) -> void:
	var linha := HBoxContainer.new()
	linha.tooltip_text = dica
	linha.mouse_filter = Control.MOUSE_FILTER_STOP
	linha.add_theme_constant_override("separation", 8)
	linha.add_child(Icones.criar(icone, ICONE))
	var rotulo := Label.new()
	rotulo.text = nome
	rotulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rotulo.add_theme_font_size_override("font_size", FONTE)
	linha.add_child(rotulo)
	var n := Label.new()
	n.text = valor
	n.add_theme_font_size_override("font_size", FONTE)
	n.add_theme_color_override("font_color", cor)
	linha.add_child(n)
	_linhas.add_child(linha)

