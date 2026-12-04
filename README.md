# Mare Nostrum

Jogo de estratégia e economia no Mediterrâneo (Godot 4.7 + GDScript).

**Etapa atual: 2 — Território.** O mapa tem **25.600 × 13.031 células** (~180 m cada), os "quadradinhos" que aparecem na tela. Os Alpes e outras montanhas têm vales e 46 passagens reais.

## Como rodar

0. **Só na primeira vez** (o mapa gerado não vai para o git, é grande):
   `node tools/baixar_relevo.mjs` (baixa ~1,1 GB de relevo) e depois
   `node tools/gerar_mapa.mjs` (~3 minutos).
1. Abra o Godot (`C:\Users\Lorenzo\Godot\Godot_v4.7.2-stable_win64.exe`), clique em **Importar** e escolha o `project.godot` desta pasta.
2. Aperte **F5** para jogar.

**Controles** (no estilo do Crownage)
- Roda do mouse: zoom · Arrastar o mapa (ou WASD/setas): mover
- Início: escolha nome, capital e cor → passe o mouse no mapa: o **território que vai nascer ali** aparece em quadradinhos, na cor do reino. Ele tem tamanho fixo e se molda como um slime: perto de rio, mar ou montanha, escorre para os lados. Onde não dá para fundar, fica só o mouse.
- **Clique em terra livre perto da fronteira** (até 5 células): o reino conquista um **pedacinho de ~15 células** ali, crescendo a partir da fronteira. Cada clique custa o preço dessas células.
- **Só terra firme tem dono**: mar, lagos e rios nunca. Por enquanto, rios são barreiras: atravessá-los virá em outra etapa.
- **Reiniciar** (barra do topo): apaga o reino e começa outra partida (pede confirmação).
- **Inabitável**: encostas e picos (bem acima do vale mais próximo) e deserto profundo. Vales, planaltos e passagens são livres.
- **Rios**: de perto, quanto mais importante, mais largo; de longe, todos viram uma linha fina, e os pequenos vão sumindo.

## Como ajustar

- **Números do jogo** (zoom, território, custos de terreno, preços, cores): edite `config/balanco.cfg`, salve e aperte F5.
- **Biomas, montanhas e rios** (seções `[biomas]` e `[rios]`): depois de mudar, rode `node tools/gerar_mapa.mjs` (~3 min) e então F5.
- **Abrir outra passagem nas montanhas**: acrescente uma linha em `tools/gerador/passos_montanha.mjs` e rode o gerador.

## O que cada arquivo faz

Cada pasta cuida de um assunto, e cada arquivo de uma tarefa. As regras de organização estão no `CLAUDE.md`.

| Onde | Em palavras simples |
|---|---|
| `config/balanco.cfg` | **Todos os números de ajuste**, com comentários. |
| `cenas/partida.tscn` | A tela do jogo: mapa, prévia, câmera, fases e painéis. |
| **`scripts/nucleo/`** | **Ferramentas usadas por todos** |
| `config.gd` · `formato.gd` | Lê o `balanco.cfg` · escreve números no formato brasileiro (12.345). |
| **`scripts/mundo/`** | **O mapa** |
| `dados_mapa.gd` | A "memória": responde o que existe em cada célula. |
| `blocos_mapa.gd` | Lê do disco só os pedaços necessários, sem travar. |
| `biomas.gd` · `clima.gd` | A lista de biomas · temperatura e chuva de cada lugar. |
| `mapa.gd` · `camera_mapa.gd` | Mostra o mapa no detalhe certo para o zoom · zoom e arrastar. |
| **`scripts/territorio/`** | **As regras de território** |
| `territorio.gd` | A porta de entrada: reinos, preços, fundar e conquistar. |
| `reino.gd` · `donos.gd` | A ficha de um reino · quem é dono de cada célula. |
| `fundacao.gd` · `crescimento.gd` | Calcula o território inicial · faz um clique conquistar terra. |
| `janela.gd` · `fila_prioridade.gd` | Cópia de um pedaço do mapa e fila que deixam essas contas rápidas. |
| **`scripts/partida/`** | **As fases do jogo** |
| `partida.gd` | O "maestro": início → escolher onde nascer → jogar. |
| `fase_nascer.gd` · `fase_jogando.gd` | Controles de cada fase. |
| `previa_slime.gd` | A prévia que se molda embaixo do mouse. |
| **`scripts/interface/`** | **Painéis**: tela de início, barra do topo, informações da célula, ícone da capital e o estilo de pergaminho. |
| `shaders/` | `mapa` pinta cada célula na placa de vídeo; `slime` pinta a prévia. |
| `assets/mapa/` | Mapa pronto, criado pelo gerador. Fora do git. |
| `assets/texturas/` | Texturas dos biomas, **geradas pelo Codex**. |
| `tools/gerar_mapa.mjs` | O gerador do mapa. Cada passo mora em `tools/gerador/`: relevo, água, clima, rios, biomas, passagens e gravação. |
| `tools/baixar_relevo.mjs` · `tools/preparar_texturas.gd` | Baixa o relevo real · junta as texturas do Codex em uma folha. |
| `testes/` | Testes das regras, das passagens e do desempenho, e as fotos automáticas. O comando está no topo de cada arquivo. |

## De onde vêm os dados

- Relevo e mar: AWS Terrain Tiles (formato terrarium, zoom 10; dados SRTM, ETOPO e outros), uso livre.
- Rios, lagos e ilhas pequenas: Natural Earth 1:10m + suplemento europeu (domínio público).
- Clima: aproximação feita a partir de dados reais de cidades.

## Etapas

1. ✅ Mapa · 2. ✅ Território · 3. Cidade viva · 4. Menu da cidade · 5. Construções · 6. Rotas · 7. Bots · 8. Economia completa · 9. Polimento e .exe

Para a Etapa 9: incluir `*.cfg, *.gz, *.json` no filtro de exportação ("arquivos não-recurso").
