# cidade.gd — a "ficha" de uma cidade: população, estoque, edifícios e
# categoria. O estoque e os edifícios são de cada cidade; o ouro é do reino.
class_name Cidade
extends RefCounted

## Categorias pelo número de habitantes (os mínimos ficam no balanco.cfg).
const CATEGORIAS: Array[String] = ["Vilarejo", "Vila pequena", "Vila", "Vila grande", "Cidade pequena",
	"Cidade média", "Cidade grande", "Metrópole", "Grande metrópole", "Petrópolis"]

var reino: Reino
var numero := 0                    # número da cidade dentro do reino (1 = capital)
var nome := ""
var celula := Vector2i.ZERO
var populacao := 0.0               # guarda frações: 0,2 morador por dia vira 1 em 5 dias
var estoque := Inventario.new()
var edificios: Array[Edificio] = []
var satisfacao := 0.0              # bens necessários atendidos ontem (0 a 1)
var desejos_atendidos := 0.0       # bens desejados atendidos ontem (0 a 1)
var atendidos := {}                # parte atendida ontem de cada bem pedido (item -> 0 a 1)
var imposto := 0.0                 # ouro que a cidade pagou ao reino na última virada do dia
var crescimento_rapido := false    # só pelo menu de debug


func habitantes() -> int:
	return floori(populacao)


func eh_capital() -> bool:
	return numero == 1


# ---------------- Comida --------------------------------------------------

## Pontos de comida que o povo come por dia.
func consumo_diario() -> float:
	return populacao / Config.numero("populacao", "habitantes_por_ponto")


## Para quantos dias a comida em estoque dá, no consumo de hoje.
func dias_de_comida() -> float:
	var consumo := consumo_diario()
	return estoque.pontos_de_comida() / consumo if consumo > 0.0 else INF


## Quanto a comida deve subir (ou cair) por dia: produção menos consumo.
func saldo_de_comida() -> float:
	return Producao.comida_por_dia(self) - consumo_diario()


# ---------------- Gente e espaço ------------------------------------------

## Vagas de trabalho dos edifícios (em obra, ativos e evoluindo). Se a
## população cair abaixo disso, o povo é dividido entre eles (Trabalho).
func empregados() -> int:
	var total := 0
	for e in edificios:
		total += e.empregos()
	return total


func moradores_livres() -> int:
	return maxi(0, habitantes() - empregados())


func espaco_total() -> int:
	return int(Config.numero("espaco", "base") + Config.numero("espaco", "por_nivel") * nivel())


func espaco_livre() -> int:
	var usado := 0
	for e in edificios:
		usado += e.espaco()
	return espaco_total() - usado


# ---------------- Categoria -----------------------------------------------

## 1 (Vilarejo) a 10 (Petrópolis).
func nivel() -> int:
	var n := 1
	for k in range(2, CATEGORIAS.size() + 1):
		if habitantes() >= Config.numero("categorias", "nivel_%d" % k):
			n = k
	return n


func categoria() -> String:
	return CATEGORIAS[nivel() - 1]


## Habitantes mínimos da categoria n (1 a 10).
static func minimo_da_categoria(n: int) -> float:
	return 0.0 if n <= 1 else Config.numero("categorias", "nivel_%d" % n)


## Ex.: "Capital do reino · Vila grande".
func titulo() -> String:
	return ("Capital do reino · " if eh_capital() else "") + categoria()
