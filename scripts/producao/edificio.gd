# edificio.gd — um edifício de uma cidade: em obra, ativo ou desligado.
# Faz uma receita por vez (a troca vale no dia seguinte) e pode evoluir de
# nível (produz mais e mais rápido, com mais gente). Guarda o
# progresso da produção contínua (frações) e, nas oficinas, o lote em
# andamento e o motivo de estar parada.
class_name Edificio
extends RefCounted

enum Estado { OBRA, ATIVO, DESLIGADO }

var tipo: Dictionary
var receita: Dictionary
var receita_amanha: Dictionary = {}   # troca pedida: vale a partir do dia seguinte
var bioma := -1                 # terreno ocupado (-1 = não ocupa terreno)
var vaga := ""                  # "rio"/"costa" (vaga de água) ou o id da jazida
var fator := 1.0                # rendimento pelo lugar (e chuva, nas lavouras)
var estado := Estado.OBRA
var obra_segundos := 0.0        # tempo de obra já feito
var progresso := {}             # produção contínua acumulada por item (guarda a fração)
var lote := false               # lote em andamento
var lote_segundos := 0.0        # tempo de trabalho no lote
var sobra := 0.0                # tempo do lote anterior que passou do fim
var parada := ""                # por que está parada ("" = não está)
var nivel := 1
var evoluindo := false          # obra de evolução para o próximo nível
var evolucao_segundos := 0.0
var trabalhadores := 0          # pessoas trabalhando aqui agora (Trabalho.distribuir)


func nome() -> String:
	return tipo.nome


## Receita sem entradas: produz um pouco a cada momento, sem lotes.
func continua() -> bool:
	return not civico() and receita.entradas.is_empty()


## Construção da cidade (não produz; dá efeitos).
func civico() -> bool:
	return Catalogo.eh_civico(tipo)


## Efeito da construção cívica (água, lazer...), já com o nível e a equipe.
## Zero se estiver em obra, desligada ou sem manutenção.
func efeito(chave: String) -> float:
	if not civico() or estado != Estado.ATIVO or parada != "":
		return 0.0
	return float(tipo.efeitos.get(chave, 0.0)) * multiplicador() * ritmo()


## Ocupa gente: em obra (equipe já reservada) e ativo. Desligado libera.
func empregos() -> int:
	return 0 if estado == Estado.DESLIGADO else equipe_do_nivel(nivel + (1 if evoluindo else 0))


## Quanto rende com a equipe de agora: 1 completa; metade da equipe
## rende 25% com [trabalho] expoente = 2.
func ritmo() -> float:
	var vagas := empregos()
	return 1.0 if vagas == 0 else pow(float(trabalhadores) / vagas, Config.numero("trabalho", "expoente"))


## Pessoas que o edifício usa no nível dado.
func equipe_do_nivel(n: int) -> int:
	return ceili(float(tipo.empregos) * (1.0 + float(Catalogo.evolucao("pessoas_por_nivel")) * (n - 1)))


## Quanto mais o nível produz (1 no nível 1; 1,5 no 2; 2 no 3).
func multiplicador() -> float:
	return 1.0 + float(Catalogo.evolucao("producao_por_nivel")) * (nivel - 1)


## Parte do tempo de lote que o nível leva (1 no nível 1; 0,8 no 2; 0,64 no 3).
func rapidez() -> float:
	return pow(1.0 - float(Catalogo.evolucao("lote_mais_rapido_por_nivel")), nivel - 1)


func entrada(item: String) -> float:
	return float(receita.entradas[item]) * multiplicador()


func saida(item: String) -> float:
	return float(receita.saidas[item]) * multiplicador()


func dias_lote() -> float:
	return float(receita.dias) * rapidez()


## Espaço urbano ocupado (sempre, mesmo desligado).
func espaco() -> int:
	return int(tipo.espaco)


## Produção contínua do item por dia, com a equipe completa e o bônus.
func por_dia(item: String) -> float:
	return saida(item) * fator / rapidez()


## Dias que falta de obra.
func dias_de_obra_faltando() -> float:
	var dia := Config.numero("tempo", "segundos_por_dia")
	return maxf(0.0, float(tipo.dias_obra) * dia - obra_segundos) / dia
