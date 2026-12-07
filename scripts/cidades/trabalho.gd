# trabalho.gd — quem trabalha onde. Cada edifício em obra, ativo ou
# evoluindo pede uma equipe (desligado não pede). Com gente para todas, cada
# um fica completo. Faltando gente, o povo é dividido em proporção, em
# pessoas inteiras: ninguém trabalha em dois lugares. Equipe incompleta rende
# bem menos: ritmo = (parte da equipe) ^ [trabalho] expoente.
class_name Trabalho

const FOLGA := 0.0001


## Põe em cada edifício quantas pessoas trabalham nele (e.trabalhadores).
static func distribuir(c: Cidade) -> void:
	var vagas := c.empregados()
	var gente := mini(c.habitantes(), vagas)
	var parte := 1.0 if vagas == 0 else float(gente) / vagas
	var restos: Array = []   # [fração que sobrou, ordem, edifício]
	for k in c.edificios.size():
		var e := c.edificios[k]
		var exato := e.empregos() * parte
		e.trabalhadores = floori(exato + FOLGA)
		gente -= e.trabalhadores
		if e.trabalhadores < e.empregos():
			restos.append([exato - e.trabalhadores, k, e])
	# quem ficou mais perto de ganhar mais uma pessoa ganha primeiro
	restos.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] + FOLGA or (absf(a[0] - b[0]) <= FOLGA and a[1] < b[1]))
	for r: Array in restos:
		if gente <= 0:
			break
		r[2].trabalhadores += 1
		gente -= 1


## Parte das vagas da cidade que tem gente (1 = todas completas).
static func parte_ocupada(c: Cidade) -> float:
	var vagas := c.empregados()
	return 1.0 if vagas == 0 else minf(1.0, float(c.habitantes()) / vagas)


## Edifícios com equipe incompleta (para mostrar no painel).
static func incompletos(c: Cidade) -> Array[Edificio]:
	distribuir(c)
	return c.edificios.filter(func(e: Edificio) -> bool: return e.trabalhadores < e.empregos())
