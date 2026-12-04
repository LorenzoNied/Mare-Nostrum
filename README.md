# Mare Nostrum

Jogo de estratégia e economia no Mediterrâneo (Godot 4.7 + GDScript).

**Etapa atual: 2 — Território.** O relevo é lido em 25.600 × 13.031 pixels (~0,18 km) e juntado em **células de 6 × 6** (~1 km): o mapa do jogo tem 4.267 × 2.172 células, os "quadradinhos" que aparecem na tela, como no Crownage. Rios grandes do Natural Earth + rios pequenos calculados pelo relevo (1 célula); escolha do local da capital, território inicial redondo, dinheiro e expansão célula a célula.

## Como rodar

0. **Só na primeira vez** (o mapa gerado não vai para o git, é grande):
   `node tools/baixar_relevo.mjs` (baixa ~1,1 GB de relevo) e depois
   `node --max-old-space-size=8192 tools/gerar_mapa.mjs` (~2 minutos).
1. Abra o Godot (`C:\Users\Lorenzo\Godot\Godot_v4.7.2-stable_win64.exe`), clique em **Importar** e escolha o `project.godot` desta pasta.
2. Aperte **F5** para jogar.

**Controles** (no estilo do Crownage)
- Roda do mouse: zoom · Arrastar o mapa (ou WASD/setas): mover
- Início: escolha nome, capital e cor → passe o mouse no mapa: o **território que vai nascer ali aparece em tempo real** (círculo de ~10 células em volta da capital, cortado pelo mar, rios grandes e terreno inabitável). Onde não dá para fundar, fica só o mouse. → clique e confirme.
- **Clique em terra livre perto da fronteira** (até 5 células): o reino conquista um **pedacinho de ~15 células** ali, crescendo a partir da fronteira. Cada clique custa o preço dessas células.
- **Só terra firme tem dono**: mar, lagos e rios nunca. Dá para conquistar do outro lado de um rio, mas a água continua sem dono.
- **Reiniciar** (barra do topo): apaga o reino e começa outra partida (pede confirmação).
- **Inabitável** (não dá para nascer nem expandir): montanhas, picos (> 2.500 m) e deserto profundo (< 50 mm/ano).
- Tamanho da célula: `[mapa] pixels_por_celula` (gerador); zoom máximo = célula com ~24 pixels de tela (`zoom_max`).

## Como ajustar

- **Números do jogo** (zoom, território, custos de terreno, preços, cores): edite `config/balanco.cfg`, salve e aperte F5.
- **Regras dos biomas** (seção `[biomas]`) e geografia: depois de mudar, rode `node --max-old-space-size=8192 tools/gerar_mapa.mjs` (~2 min) e então F5.

## O que cada arquivo faz

| Arquivo | Em palavras simples |
|---|---|
| `CLAUDE.md` | Regras do projeto para a IA (imagens sempre geradas pelo Codex, com prompt aprovado antes). |
| `project.godot` | A "ficha" do projeto: nome, cena inicial, janela e scripts sempre carregados. |
| `config/balanco.cfg` | **Todos os números de ajuste**, com comentários. |
| `cenas/Principal.tscn` | A tela do jogo: mapa, ícones, câmera, painéis e janela de início. |
| `scripts/Principal.gd` | O "maestro": controla as fases (início → escolher local com prévia → jogando), o mouse e o reinício da partida. |
| `scripts/Config.gd` | Lê o `balanco.cfg` e entrega os números (`Config.numero(...)`). |
| `scripts/DadosMapa.gd` | A "memória" do mapa: bioma, altitude, rio, lago e costa de cada célula, lidos bloco a bloco conforme a necessidade. |
| `scripts/Biomas.gd` | A lista de biomas (número e nome). |
| `scripts/Territorio.gd` | Quem é dono de cada célula (guardado por bloco). Funda a capital (círculo cortado por mar, rios grandes e terreno inabitável), calcula a prévia e o motivo de não poder fundar, faz os cliques crescerem célula a célula, cobrando cada uma. |
| `scripts/Reino.gd` | A ficha de um reino: nome, capital, cor, dinheiro, tamanho. |
| `scripts/Mapa.gd` | Mostra o mapa: de longe, a visão geral (8x menor); de perto, os blocos detalhados, carregados só quando aparecem na tela. |
| `shaders/mapa.gdshader` | Pinta cada célula na placa de vídeo (fronteiras na beirada dos quadradinhos): bioma, relevo, mar, rios, neve, cor do dono, fronteiras e destaques. |
| `scripts/CameraMapa.gd` | Zoom no cursor, arrastar, viagem suave até a capital. |
| `scripts/IconeCapital.gd` | Marca a capital com o nome. Usa `assets/icones/capital.png` quando existir; até lá, um losango provisório. |
| `scripts/TelaInicio.gd` | Janela de nome do reino, capital e cor. |
| `scripts/BarraTopo.gd` | Barra do topo: reino, dinheiro, território e botão Reiniciar. |
| `scripts/InfoPixel.gd` | Painel da célula sob o mouse (bioma, clima, dono, preço) e a ajuda embaixo. |
| `scripts/Estilo.gd` | Visual de pergaminho e madeira dos painéis e botões. |
| `scripts/Formato.gd` | Escreve números no formato brasileiro (12.345). |
| `assets/mapa/` | Mapa pronto, criado pelo gerador: `blocos/` (325 blocos de 1024×1024), `visao_geral`, `clima` e `mapa_info.json`. Fora do git. |
| `assets/texturas/` | Texturas de pixel art dos biomas, **geradas pelo Codex** (`originais/`), e a folha `biomas.png` que o jogo usa. |
| `tools/preparar_texturas.gd` | Junta as texturas do Codex na folha `biomas.png` (rode depois de gerar novas: `Godot --headless --path . -s res://tools/preparar_texturas.gd`). |
| `tools/baixar_relevo.mjs` | Baixa os 11.622 pedaços de relevo (AWS Terrain Tiles). |
| `tools/gerar_mapa.mjs` | Gerador: lê relevo, rios, lagos e clima reais, aplica as regras de bioma, junta os pixels em células, calcula os rios pequenos (por onde a chuva escorre) e cria `assets/mapa/`. |
| `tools/ancoras_clima.mjs` | Temperatura e chuva reais de ~160 lugares, usadas para o clima de cada pixel. |
| `tools/testes/` | Testes rápidos (ex.: `teste_reiniciar.gd`). |
| `tools/previas/` | Fotos automáticas do jogo, criadas com `Godot --path . -- --previa`. |

## De onde vêm os dados

- Relevo e mar: AWS Terrain Tiles (formato terrarium, zoom 10; dados SRTM, ETOPO e outros), uso livre.
- Rios, lagos e ilhas pequenas: Natural Earth 1:10m + suplemento europeu (domínio público).
- Clima: aproximação feita a partir de dados reais de cidades.

## Etapas

1. ✅ Mapa · 2. ✅ Território · 3. Cidade viva · 4. Menu da cidade · 5. Construções · 6. Rotas · 7. Bots · 8. Economia completa · 9. Polimento e .exe

Para a Etapa 9: incluir `*.cfg, *.gz, *.json` no filtro de exportação ("arquivos não-recurso").
