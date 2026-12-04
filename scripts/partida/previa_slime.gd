# previa_slime.gd — mostra o território que vai nascer, em quadradinhos. A
# forma persegue o mouse e se molda como um slime: cada célula é puxada por
# uma mola até a forma nova, então as da borda entram e saem aos poucos.
class_name PreviaSlime
extends Sprite2D

var _forca := Config.numero("territorio", "slime_forca")
var _atrito := Config.numero("territorio", "slime_atrito")
var _canto := Vector2i.ZERO            # célula do canto da forma
var _lado := 0
var _alvo := PackedFloat32Array()      # forma final
var _forma := PackedFloat32Array()     # forma que aparece agora
var _velocidade := PackedFloat32Array()
var _imagem: ImageTexture


func _ready() -> void:
	hide()


func definir_cor(cor: Color) -> void:
	material.set_shader_parameter("cor_reino", cor)


## Passa a perseguir a forma de uma nova área inicial.
func perseguir(area: Fundacao) -> void:
	var canto := area.janela.canto
	if visible and _lado == area.janela.lado:
		_forma = _deslocar(_forma, canto - _canto)
		_velocidade = _deslocar(_velocidade, canto - _canto)
	else:
		_comecar_do_zero(area.janela.lado)
	_canto = canto
	_alvo = area.forma()
	position = DadosMapa.mundo(canto)
	scale = DadosMapa.mundo(Vector2.ONE)
	show()


func _process(delta: float) -> void:
	if not visible:
		return
	var dt := minf(delta, 0.03)
	var bytes := PackedByteArray()
	bytes.resize(_forma.size())
	for i in _forma.size():
		var f := _forma[i]
		var v := _velocidade[i]
		if f != _alvo[i] or v != 0.0:
			v += ((_alvo[i] - f) * _forca - v * _atrito) * dt
			f += v * dt
			if absf(v) < 0.01 and absf(_alvo[i] - f) < 0.002:
				f = _alvo[i]
				v = 0.0
			_forma[i] = f
			_velocidade[i] = v
		bytes[i] = int(clampf(f, 0.0, 1.0) * 255.0)
	_imagem.update(Image.create_from_data(_lado, _lado, false, Image.FORMAT_R8, bytes))


func _comecar_do_zero(lado: int) -> void:
	_lado = lado
	_forma.resize(lado * lado)
	_forma.fill(0.0)
	_velocidade.resize(lado * lado)
	_velocidade.fill(0.0)
	_imagem = ImageTexture.create_from_image(Image.create_empty(lado, lado, false, Image.FORMAT_R8))
	texture = _imagem
	material.set_shader_parameter("t_forma", _imagem)


# Move os valores para continuarem no mesmo lugar do mapa quando a janela anda.
func _deslocar(valores: PackedFloat32Array, d: Vector2i) -> PackedFloat32Array:
	var saida := PackedFloat32Array()
	saida.resize(valores.size())
	for y in range(maxi(0, -d.y), mini(_lado, _lado - d.y)):
		for x in range(maxi(0, -d.x), mini(_lado, _lado - d.x)):
			saida[y * _lado + x] = valores[(y + d.y) * _lado + x + d.x]
	return saida
