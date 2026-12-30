# A iluminação das fases

Este documento cobre as fases ao ar livre, que têm hora, e — mais abaixo, em
"Fase fechada" — as de dentro, como a oficina (fase 1), que têm luz própria.

O jogo tem hora. O `world1` começa ao **entardecer**, com o sol quase se pondo;
no mirante o sol se põe e a fase fica no **crepúsculo** — só um pouco mais
escura; a **noite** cai no pátio da oficina (fase 1.2), com a fornalha
queimando depois do painel, e a lua subindo; daí em diante é noite em todas as fases (a Cacau só chega à `fase2_torre` de
noite). A hora é uma só para o jogo inteiro. Tudo isso sai de um sistema só, em
`scripts/luz/`, com uma regra de estilo:

> **O céu é pixel art; a luz é lisa.**
> O céu é feito de faixas com a emenda pontilhada, e o brilho do sol é feito de
> anéis, no tamanho do pixel do cenário — são desenho, como o resto do fundo.
> Já a LUZ (postes, fogo, laser, holofotes, o brilho da lua) é um degradê
> contínuo: ela clareia a arte sem deixar a marca dela por cima.

Quem quiser a luz em degraus pontilhados também tem a chave: `pixelada` no
`PostesDeLuz`, nas luzes soltas e nos `Holofotes`; `brilho_pixelado` no sol e
na lua.

## As peças

| Nó na cena | Script | O que faz |
|---|---|---|
| `Atmosfera` | `atmosfera.gd` | O regente: guarda a hora e distribui as cores dela para todo mundo. |
| `BG/Ceu` | `ceu_pixel.gd` | O céu: degradê em faixas, estrelas, clarão em volta do astro. |
| `BG/CamadaDoSol/Sol` | `astro_pixel.gd` | O sol: um sprite comum + o halo em anéis. |
| `BG/CamadaDaLua/Lua` | `astro_pixel.gd` | A lua (`assets/Area Aberta/Lua/2.png`) + o halo dela. Só no pátio e na torre: o `world1` não tem lua. |
| `BG/NuvensDoFundo`, `BG/Nuvens` | `nuvens.gd` | Duas faixas de nuvens passando (cloud1 a cloud6). |
| `PostesDeLuz` | `postes_de_luz.gd` | Acende todo poste pintado no TileMap. |
| `JanelasAcesas` | `janelas_acesas.gd` | Acende, à noite, toda janela pintada nos prédios (na `fase2_torre`). |
| `BG/BASE/.../Holofotes` | `arte_iluminada.gd` | Os holofotes do foguete lá no fundo, à noite. |

Mais duas, para usar onde quiser:

| Cena / script | Para quê |
|---|---|
| `scenes/luz/poste_de_luz.tscn` | Um poste de rua inteiro (arte + luz), para arrastar no editor. |
| `scenes/luz/luz_de_poste.tscn` | Uma luz de lâmpada comprida, para acender o que não é tile. |
| `scripts/luz/luz_pontual.gd` | Uma luz redonda: fogo, laser, tela, farol. |

E os três horários, que são arquivos de cor: `assets/luz/entardecer.tres`,
`crepusculo.tres` e `noite.tres`.

## O que você mexe, e onde

**Mudar o sol de lugar.** Arraste `BG/CamadaDoSol/Sol` no editor. O quadro da
tela, para as camadas do fundo, é o retângulo de (0, 0) a (1185, 667) — a
janela de 1600 × 900 dividida pelo zoom 1,35 do `world1`. O clarão do céu e o
halo vão junto.

**Mudar a cara do sol.** Selecione o `Sol` e use o Inspector:

- a arte do disco é a `Texture` (é um Sprite2D: troque o PNG, mude a escala);
- grupo **Brilho** — `alcance`, as duas cores, `intensidade` e `cobertura`
  (1 cobre o céu com a tinta do brilho, 0 só clareia);
- grupo **Pixel art** — `brilho_pixelado` (ligado no sol do `world1`: o halo
  em anéis; desligado, um degradê liso), `aneis` e `pontilhado` (0 = anéis
  secos, 1 = todo pontilhado);
- grupo **Pontas** — `pontas` acima de 0 dá raios ao sol;
- grupo **Animação** — o brilho respira (`quadros_por_segundo`, `respiro`).

**A lua** é igual: `BG/CamadaDaLua/Lua`, com o brilho liso. Ela existe no pátio
e na `fase2_torre`; a noite do `world1` é só de estrelas. O tamanho é a `Scale`
do nó. No pátio (zoom 1,35, com as camadas do fundo descidas 67 px — ver o
cabeçalho de `fase1_2_exterior.gd`) o quadro da tela, para ela, vai de
(0, -67) a (1185, 600).

**Estrelas.** `BG/Ceu` → `densidade`: quanto maior, mais estrelas (as grandes,
em cruz, acompanham). `tamanho_das_estrelas`: o pixel delas — 1 é metade do
pixel do céu; 2 volta ao tamanho da granulação.

**Mudar as cores de um horário.** Abra `assets/luz/entardecer.tres` (ou
`crepusculo`, ou `noite`) no Inspector com a fase aberta: a prévia acompanha.
Cada arquivo tem o céu (quatro cores, de cima para baixo), as estrelas, a luz
que bate no fundo, a cor do ar, a luz ambiente do mundo, as nuvens e a força
dos postes. Os três arquivos valem para todas as fases.

**A música de cada horário.** Na `Atmosfera`, grupo **Música**: a do
entardecer, a do crepúsculo (o sol já posto) e a da noite, e o volume. Elas
tocam em todo lugar de céu aberto e trocam junto com a hora. O padrão (no
`atmosfera.gd`) vale para todas as fases; mudar no Inspector de uma fase muda
só ela. Ver "A música" no `COMO_EDITAR_AS_FASES.md`.

**Em que hora a fase começa.** Na **hora da partida**, que é uma só para o
jogo inteiro e só anda para a frente: *entardecer* até o sol se pôr no mirante,
*crepúsculo* até a noite cair no pátio, *noite* daí em diante. Toda fase ao ar
livre abre nessa hora — se é tarde, é tarde em todas; se é noite, é noite em
todas — e um pôr do sol ou anoitecer que aconteça numa vale para as outras.
O `momento` da `Atmosfera` é só o que o editor mostra (o `world1` em
*Entardecer*, o pátio em *Crepúsculo*, a torre em *Noite*: a hora em que a
Cacau costuma estar lá). Para prender uma fase numa hora, desligue
`segue_a_partida`: aí ela abre no `momento` e não mexe na hora do jogo.

**Mudar a hora jogando (debug).** A tecla **Ç** passa para a hora seguinte, em
qualquer mapa: tarde → crepúsculo → noite → tarde. Muda a hora do jogo inteiro,
na hora e sem cena. Só funciona rodando pelo editor (build de debug).

**Ver a noite sem mudar a fase.** `Atmosfera` → `previa_no_editor`. É só o que
o editor mostra — não é gravado na cena. A última opção, *Tudo claro (para
pintar)*, tira o escuro e apaga as lâmpadas enquanto você trabalha.

**Nuvens.** Cada nó `Nuvens` é uma faixa. No Inspector: `quantidade`, de que
tamanho (`menor` / `maior`, de 1 a 6), a `faixa` de altura, o `vento` (negativo
sopra para a esquerda), a `distancia` (quanto desbotam no céu) e a `semente`
(troque o número para embaralhar). A ordem dos nós dentro do `BG` é a ordem de
desenho: nuvem acima da serra na árvore = atrás da serra na tela.

**Pássaros.** Só na abertura do jogo: um bando do pacote (birds2) que cruza o
céu, cantando (`sounds/passaros.mp3`), enquanto a câmera desce. Quando entra, a
altura, a velocidade e o volume do canto ficam no Inspector da
`AberturaDaHistoria` (world1), grupo **Pássaros**. O voo, a batida das asas e a
cor (que segue o horário) são do `scripts/luz/bando_de_passaros.gd`. Nada fica
gravado na cena.

**Postes.** Poste é tile: pinte o braço da lâmpada (as três células do
`Props-01.png`) em qualquer TileMapLayer e a luz aparece sozinha — no editor,
enquanto você pinta. Cor, força, alcance, tremor e mariposas são do nó
`PostesDeLuz`, e valem para todos os postes da fase; `pixelada` troca a luz
lisa pela luz em degraus. O poste tem **8 tiles** de
altura (o braço em cima, a base embaixo); os do `world1` foram acertados para
esse tamanho.

**Poste que se arrasta.** Tile não se arrasta: para isso existe a cena
`scenes/luz/poste_de_luz.tscn` (script `poste_de_luz.gd`), com a mesma arte e
a luz dentro. A origem é o PÉ do poste, no meio da haste — solte em cima do
chão. No Inspector, `altura` (em tiles, 8 por padrão) e `espelhado` (braço
para a esquerda); a luz se acomoda sozinha no tubo. Para mudar a luz de um
poste só, botão direito na instância → "Filhos Editáveis" e mexa no nó `Luz`.
Os postes da rua da fase 2 já são essa cena.

**Janelas acesas.** De noite as casas da `fase2_torre` estão com a luz acesa lá
dentro. Janela também é tile: o nó `JanelasAcesas` acha toda janela pintada —
o bloco de 2 × 3 tiles do `Buildings.png` — e acende todas, todas iguais: o
vidro de uma cor só, o clarão em volta e a luz que sai e bate no caixilho e na
parede. Pintou uma janela nova, ela acende; apagou, some. No Inspector do nó,
valendo para todas: `cor` (a do vidro, do clarão e da luz), `energia` e
`alcance` (a luz na parede) e `clarao`. A força vem da hora, como a dos postes:
fraca ao entardecer, com tudo à noite, apagada no *Tudo claro (para pintar)*.
Outra arte de janela se ensina em `JANELAS`, no começo do script. O nó fica
logo depois do `Cenario` na árvore, para as janelas ficarem atrás dos postes e
da Cacau.

A luz na parede é uma luz de verdade, e o Godot soma no máximo 15 luzes num
mesmo desenho — e o cenário da rua é um desenho só. Por isso as janelas
vizinhas de um andar dividem uma luz (com uma poça em cada janela): as 63
janelas da rua são 23 luzes, e no pior lugar a câmera pega 8 luzes da fase,
postes incluídos. O teste confere que não passa de 12, para sobrar lugar para a
lanterna e o maçarico da Cacau. Com o zoom do editor bem afastado, alguns
andares perdem a luz na parede (o vidro e o clarão ficam): é só no editor.

**Acender outra coisa.** Arraste `scenes/luz/luz_de_poste.tscn` para a cena (o
ponto do nó é o centro do tubo), ou ponha um Node2D com o script
`luz_pontual.gd` para uma luz redonda. Com `segue_o_horario` ligado ela só
acende onde está escuro (é o caso do laser e do painel); desligado, brilha
sempre que estiver `acesa` (é o caso do fogo da fornalha).

**Holofotes no fundo.** `BG/BASE/SpritesTiros(4)/Holofotes`: cada filho é um
foco. Arraste, mude `raio`, `cor`, `forca`; `piscar` faz farol. Para acender
outro ponto da base, duplique um foco (cabem 8).

## A cena do mirante

Quem dirige é `scripts/colisao_cena_foguete.gd` (a Area2D `ColisaoCenaFoguete`):

1. a Cacau pisa no mirante: susto, fala, balão de coração — como sempre;
2. com o coração batendo (ele fica no ar até a fala do passo 4), o sol começa a descer atrás da serra. O céu vai
   do dourado ao roxo, as primeiras estrelas aparecem, o fundo e o mundo
   escurecem um pouco e os postes dão a piscada;
3. o sol some e a fase fica no crepúsculo;
4. ela fala: "Está anoitecendo, amei essa paisagem mas preciso ir..."
   (`timelines/cacau_anoitecendo.dtl`), e o controle volta.

Não há tela preta e **não fica de noite**: só escurece de leve. Ela fica parada
do começo ao fim e o HUD some junto. Os tempos estão no Inspector da
`ColisaoCenaFoguete` (`respiro_antes_do_sol`, `respiro_depois_do_sol`) e da
`Atmosfera` (`duracao_do_por_do_sol`, `descida_do_sol`, `hora_dos_postes`).
O quanto escurece é o `crepusculo.tres` (`ambiente`, `luz_do_fundo`).

Depois disso é crepúsculo (`EstadoMundo.sol_se_pos`): o `world1` abre assim
quando ela volta do laboratório, e a cena não repete — nem se ela morrer antes
de chegar lá (`EstadoMundo.viu_o_foguete`).

## A noite caindo, no pátio

Quem dirige é a fornalha (`scripts/fases/retorta.gd`, `_cair_a_noite`).
Resolver o painel da temperatura ainda não muda a hora: com a boca do forno
aberta, a fornalha fica pegando fogo e **o tempo não passa**. É quando a Cacau
**fecha a porta do forno** (a que fica encostada ao lado dele), com o fogo
ainda aceso lá dentro, que o tempo avança:

1. a Cacau para e o HUD sai de cena;
2. o céu vai do crepúsculo à noite, as estrelas acendem, o fundo e o mundo
   escurecem e, no meio disso, os dois postes do pátio acendem piscando — até
   ali estavam apagados (`Atmosfera.anoitecer`);
3. a lua sobe de trás da serra até o lugar em que o nó `Lua` foi deixado;
4. a brasa apaga, a porta salta de volta para o lugar dela, o carvão pula para
   fora e o controle volta — já de noite.

Se a queima falhar, se a pessoa sair do painel ou enquanto a porta não for
fechada, a hora não muda.

Só acontece uma vez. Os tempos e a altura da subida estão na `Atmosfera` do
pátio, grupo **Anoitecer** (`duracao_do_anoitecer`, `subida_da_lua`). Depois
disso é noite pelo resto da partida (`EstadoMundo.anoiteceu`): o pátio e o
`world1` já abrem escuros.

**Os postes do pátio só acendem de noite.** São dois, da cena
`poste_de_luz.tscn`, no nó `Postes` (`PosteEntrada`, na ponta por onde a Cacau
chega, e `PosteFornalha`, depois da fornalha, com o braço virado para ela):
arraste para mudar o lugar, ou duplique para pôr mais. Quem os segura apagados
é a `Atmosfera` do pátio, grupo **Anoitecer**:

- `postes_so_de_noite` — ligado, os postes da fase (os da cena e os pintados no
  TileMap) ficam apagados no entardecer e no crepúsculo, e de noite ficam com
  tudo. Desligado, eles seguem a força de cada hora, como no `world1`. Janelas
  e luzes soltas não entram nessa regra: continuam seguindo a hora.
- `hora_dos_postes_no_anoitecer` — em que ponto da noite caindo (0 a 1) eles
  dão a piscada e acendem, um depois do outro.

A prévia do editor acompanha: com `previa_no_editor` em *Crepúsculo* eles
aparecem apagados, em *Noite*, acesos.

## Fase fechada (a oficina, fase 1)

Dentro de um galpão a hora do jogo não entra: a fase tem a luz DELA, sempre a
mesma. É o mesmo sistema, com três nós na raiz de `fase1_oficina.tscn`:

| Nó | O que faz |
|---|---|
| `Atmosfera` | Escurece o mundo. Em vez dos três horários, usa o **`Perfil Fixo`** (grupo *Interior*): `assets/luz/oficina.tres`. |
| `PostesDeLuz` | Acende as lâmpadas pintadas no cenário. |
| `Luzes/` | Luzes redondas soltas (`luz_pontual.gd`): a placa da porta e os dois domos de vidro. |

**As lâmpadas são tiles.** São as do `Props-01.png` — o braço do poste. Na
oficina você usou as duas pontas dele lado a lado (uma luminária de 2 tiles);
com o pedaço do meio ela fica com 3. Pinte onde quiser, em qualquer camada, e a
luz aparece na hora, no editor mesmo: embaixo de plataforma e de teto baixo é
onde ela rende mais, porque a poça de luz chega no chão. Apagou os tiles, a luz
some.

**O que dá para mexer.**

- *O quanto a fase é escura e de que cor:* abra `assets/luz/oficina.tres` e
  mude `Ambiente` (grupo *Mundo*) com a fase aberta — a prévia acompanha. Mais
  perto do branco = mais clara. `Postes` (grupo *Luzes artificiais*) é a força
  de todas as lâmpadas de uma vez.
- *A cara das lâmpadas:* nó `PostesDeLuz` — `cor`, `energia`, `alcance` (até
  onde a luz desce), `abertura` (a largura do cone), `feixe` (o facho no ar).
  Vale para todas.
- *Uma luz a mais em algum canto:* duplique um filho de `Luzes` e arraste, ou
  ponha um Node2D novo com o script `luz_pontual.gd` (`cor`, `energia`,
  `raio`). Serve para o que não é lâmpada: uma tela, uma placa, um objeto que
  merece destaque.
- *Pintar enxergando:* a fase fica escura no editor também (é a prévia do
  jogo). Na `Atmosfera`, `previa_no_editor` → **Tudo claro (para pintar)**
  mostra o cenário sem escuro nenhum. Não é gravado: ao reabrir a cena volta a
  prévia do jogo.

**O que acende sozinho.** Os espinhos de laser jogam um clarão vermelho em
volta enquanto estão de pé, e ele apaga quando recolhem (`espinhos_laser.gd`;
as serras não, são lâmina). O laser da barreira e o tiro das torretas já tinham
a luz deles. Balões, teclas e textos do mundo continuam fora do escuro, como
nas outras fases.

**Outra fase fechada.** Copie os nós `Atmosfera` e `PostesDeLuz` da oficina.
Para uma luz diferente, duplique o `oficina.tres`, mude as cores e aponte o
`Perfil Fixo` para a cópia. Do perfil, num interior, só valem `Ambiente` e
`Postes` — sol, lua e céu não existem lá dentro.

## Como funciona por dentro

**Um perfil por horário.** `PerfilDeLuz` é um recurso com todas as cores de uma
hora. A `Atmosfera` aplica um deles — ou a mistura de dois, a cada quadro do pôr
do sol — chamando `receber_perfil()` em quem está no grupo
`atmosfera_clientes` (céu, astros, nuvens, holofotes) e escrevendo
`intensidade` em quem está no grupo `luz_artificial` (postes e luzes que
seguem o horário).

**O fundo se veste sozinho.** Toda camada de arte do `BG` que não tenha
material próprio recebe o `camada_de_fundo.gdshader`: a luz do horário
multiplica a arte, e o ar come a camada conforme a distância. A profundidade
vem do `motion_scale` da ParallaxLayer (quem anda menos está mais longe). Onde
a câmera não anda (o pátio, com tudo em 0), vale a ordem das camadas. Para
mandar na mão, dê à ParallaxLayer o metadado `profundidade`, de 0 (perto) a 1
(longe) — a `BG/BASE` do `world1` usa 0,3 para a base não sumir na neblina.

**Nada disso é gravado na cena.** Céu, halo, nuvens e holofotes são desenhados
direto no servidor de render; as luzes dos postes e das janelas são filhas internas; o
material do fundo vai por baixo do `material` (vazio) do nó. No `.tscn` fica só
o que está no Inspector. Dá para olhar a noite no editor e salvar sem medo.

**O céu anda menos que a serra; a lua não anda.** O céu, o sol e as nuvens
estão em camadas com o mesmo `motion_scale.y` (e o mesmo `motion_offset`),
menor que o da serra do fundo — no `world1`, 0,1 contra 0,2. Os quatro andam
juntos para o clarão do céu e as nuvens não se soltarem do sol; a serra, mais
perto, anda mais que eles, e quando a câmera sobe (a grua da abertura, o
mirante) ela desce mais que o sol, em vez de tudo descer grudado como um quadro
só. Com a câmera no chão está tudo onde sempre esteve: o `motion_offset.y` de
7,6 dessas camadas compensa a troca de 0,2 para 0,1 (a conta está no
`ceu_pixel.gd`). No mirante o sol começa o pôr do sol um pouco mais alto e
ainda termina atrás da serra. A serra não pode andar mais que a `BG/BASE`
(0,25), que fica na frente dela: no mirante ela afundaria atrás do horizonte da
base. A lua está numa camada presa na tela — ela é grande, e presa ao
horizonte sairia do quadro lá embaixo.

**O mundo.** A luz ambiente é um `CanvasModulate` interno da `Atmosfera`. As
luzes dos postes, das janelas e as pontuais são `PointLight2D` com a textura pintada por
conta (`textura_de_luz.gd`: lisa por padrão, em degraus com `pixelada`; ela é
guardada, e dez postes usam a mesma).

**A interface não escurece.** No jogo, tudo o que desenha uma arte de
`res://assets/UI/` (balões, teclas), todo `Label` e todo nó do grupo
`luz_propria` fica fora da luz ambiente. O contrário — algo da pasta da UI que
é do mundo, como a placa da estrada — vai no grupo `recebe_luz`.

## Pôr o sistema numa fase nova

1. No `BG` (ParallaxBackground), antes das camadas de arte: uma ParallaxLayer
   com `ceu_pixel.gd`; uma ParallaxLayer comum com um Sprite2D + `astro_pixel.gd`
   dentro (sol ou lua, pelo `tipo`); uma ou duas ParallaxLayer com `nuvens.gd`.
2. Na raiz: um Node com `atmosfera.gd` (`fundo` apontando para o `BG`) e um
   Node2D com `postes_de_luz.gd`. Se a fase tiver prédios com janela, um
   Node2D com `janelas_acesas.gd` logo depois do TileMap do cenário.
3. Tire qualquer `CanvasModulate` que a fase já tenha: o da `Atmosfera` é o
   único que vale no mundo.

O jeito mais rápido é copiar esses nós da `fase2_torre.tscn`.

## Teste

```
godot --headless --path . res://tools/teste_atmosfera.tscn
```

Confere os postes (altura, luz e a luz lisa), os três horários, a cena do mirante inteira
com o diálogo de verdade, a volta ao `world1` no crepúsculo, a noite caindo no
pátio com a lua subindo, a torre, as janelas acesas da torre (toda janela
pintada acende, todas iguais, com o vidro de uma cor só, e nunca mais luzes na
tela do que o Godot soma num desenho), a oficina por dentro (a luz que não muda com
a hora, uma luz para cada lâmpada pintada, o clarão dos espinhos), a
interface fora da luz e as luzes próprias. No pátio, confere também que os
postes ficam apagados até a noite cair e acendem no meio dela.
