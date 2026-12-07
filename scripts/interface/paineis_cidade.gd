# paineis_cidade.gd — os painéis de cidade abertos. Sem alfinete há um
# painel só, que troca de cidade. Com um painel fixado, clicar em outra
# cidade abre outro painel no canto de baixo à direita.
class_name PaineisCidade
extends Node


## Mostra a cidade: na frente, se já está aberta; senão no painel solto
## (ou num painel novo, se todos estão fixados).
func mostrar(c: Cidade) -> PainelCidade:
	for p in _paineis():
		if p.visible and p.cidade == c:
			p.trazer_para_frente()
			return p
	var livre: PainelCidade = null
	for p in _paineis():
		if not p.fixado:
			livre = p
			break
	if livre == null:
		livre = PainelCidade.new()
		add_child(livre)
	livre.mostrar(c)
	return livre


## Fecha os painéis sem alfinete (ao abrir outro menu).
func fechar_soltos() -> void:
	for p in _paineis():
		if p.visible and not p.fixado:
			p.fechar()


func _paineis() -> Array[PainelCidade]:
	var lista: Array[PainelCidade] = []
	for filho in get_children():
		if filho is PainelCidade:
			lista.append(filho)
	return lista
