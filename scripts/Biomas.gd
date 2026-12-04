# Biomas.gd — a lista de biomas do jogo, com número e nome de cada um.
# Outros scripts escrevem Biomas.FLORESTA em vez de um número solto.
# (Os números são os mesmos do gerador, tools/gerar_mapa.mjs.)
class_name Biomas

const MAR := 0
const LAGO := 1
const PLANICIE := 2
const DELTA := 3
const LITORAL := 4
const FLORESTA := 5
const COLINAS := 6
const MONTANHA := 7
const DESERTO := 8
const DESERTO_PROFUNDO := 9   # inabitável
const PICO := 10              # inabitável
const QUANTIDADE := 11

const NOMES := [
	"Mar", "Lago", "Planície fértil", "Delta / várzea", "Litoral",
	"Floresta", "Colinas / estepe", "Montanhas", "Deserto",
	"Deserto profundo (inabitável)", "Picos (inabitável)",
]

## Nome da chave de cor em balanco.cfg [cores] para cada bioma.
const CHAVE_COR := [
	"mar_medio", "lago", "planicie", "delta", "litoral",
	"floresta", "colinas", "montanha", "deserto", "deserto_profundo", "pico",
]

## Nome usado nas chaves de custo/preço do balanco.cfg ("" = não se ocupa).
const CHAVE_TERRENO := [
	"", "", "planicie", "delta", "litoral", "floresta", "colinas", "montanha", "deserto", "", "",
]


static func nome(id: int) -> String:
	return NOMES[id] if id >= 0 and id < NOMES.size() else "?"


static func eh_agua(id: int) -> bool:
	return id == MAR or id == LAGO


## Dá para morar/ocupar este bioma? (mar, lago, deserto profundo e picos: não)
static func habitavel(id: int) -> bool:
	return id >= 0 and id < QUANTIDADE and CHAVE_TERRENO[id] != ""
