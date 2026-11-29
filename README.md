# Dimensionamento de trincas em imagens de campos de fases

Código em MATLAB que mede o **comprimento** e a **área** de trincas a partir de imagens de pós-processamento de simulações de fratura com modelos de campos de fases. O comprimento medido é usado para calcular a tenacidade à fratura efetiva do modelo:

$$G_c^{ef} = \frac{\Delta D}{\Delta a}$$

em que $\Delta D$ é a energia dissipada, fornecida pelo simulador, e $\Delta a$ é o comprimento propagado da trinca, medido por este código.

O código foi desenvolvido na iniciação científica *"Avaliação da tenacidade à fratura efetiva de um modelo de campos de fases através de método de segmentação de imagens"* (FEM/Unicamp, com apoio da FAPESP). A descrição completa do método e dos testes de validação está no relatório final do projeto.

## O que o código faz

1. Identifica a trinca pelos pixels cuja cor está próxima de uma **cor alvo**, com uma tolerância por canal RGB.
2. Separa a máscara em **trincas independentes**, que são grupos de pixels conectados.
3. Decide a **direção principal** de cada trinca (horizontal ou vertical).
4. Gera o **esqueleto** da trinca: em cada coluna (ou linha), coloca um pixel no ponto médio de cada segmento contínuo da cor alvo.
5. Mede o comprimento pela **soma das distâncias euclidianas** entre pixels consecutivos do esqueleto. Em **trincas divergentes**, mede cada ramo separadamente a partir do *pixel pivô*, o ponto em que a trinca se divide.
6. Converte pixels em metros por uma escala obtida do próprio corpo e calcula a área da trinca.

Casos tratados: trincas horizontais, inclinadas e verticais; corpos que não ocupam toda a imagem; múltiplas trincas com direções diferentes; e trincas que se dividem em dois ramos.

## Requisitos

- MATLAB (testado em versões recentes)
- Image Processing Toolbox (funções `bwconncomp` e `impixelinfo`)

## Como usar

1. Baixe o repositório: botão **Code → Download ZIP**, ou use
   ```
   git clone https://github.com/Feitosza/Script-para-dimensionamento-de-trincas-em-materiais.git
   ```
2. Abra o MATLAB na pasta do repositório.
3. Edite os parâmetros no início do arquivo `esqueleto13_2.m` (tabela abaixo).
4. Execute o script. O programa abre a imagem original e a imagem binarizada com o esqueleto e escreve os resultados na janela de comandos.

### Parâmetros de entrada

| Variável | Significado | Valor usado no projeto |
|---|---|---|
| `imread('...')` | Caminho da imagem de entrada | `fullfile('exemplos', 'teste03.png')` |
| `cor_alvo` | Cor RGB que representa a trinca | `[0, 0, 200]` (azul do mapa de dano) |
| `tolerancia` | Diferença máxima aceita em cada canal RGB | `90` |
| `comprimento_real_m` | Comprimento real, em metros, da maior linha horizontal do corpo na imagem. Define a escala pixel-metro | dimensão real do corpo |
| `identificar_direcao` | `true`: detecta se cada trinca é horizontal ou vertical. `false`: considera todas horizontais | `true` |
| `ativar_binarizacao` | Gera a imagem binarizada (material preto, fundo branco, esqueleto vermelho) | `true` |
| `nova_cor` | Cor do esqueleto | `[255, 0, 0]` |

Para escolher a cor alvo clicando na imagem, descomente o bloco "Seleção da cor alvo" no código.

### Saídas

- comprimento de cada trinca, em pixels e em metros, e sua orientação;
- comprimento total de todas as trincas;
- área total trincada, em m²;
- estrutura `estatisticas_trincas`, com os pixels, os ramos e o retângulo envolvente de cada trinca.

## Imagens de exemplo

A pasta `exemplos/` traz as imagens usadas na validação do código, em ordem crescente de complexidade:

| Imagem | O que testa |
|---|---|
| `faixa_solo.png` | Faixa horizontal única (cor alvo: branco, `[255, 255, 255]`) |
| `xadrez.png` | Mais de uma faixa por coluna (cor alvo: branco) |
| `teste01.png` | Trinca inclinada |
| `teste02.png` | Corpo que não ocupa toda a imagem |
| `teste03.png` | Duas trincas verticais |
| `teste05.png` | Trincas vertical e horizontal na mesma imagem |

Nas imagens sintéticas (`faixa_solo` e `xadrez`), troque `cor_alvo` para `[255, 255, 255]`. Como essas imagens não têm escala física, mantenha `comprimento_real_m = 1` e use o resultado em pixels.

## Limitações conhecidas

- Pequenas ramificações na ponta da trinca geram trechos extras de esqueleto, que entram no comprimento.
- Na divergência, só os dois ramos extremos (menor e maior coordenada) são percorridos. Divisões em mais de dois ramos simultâneos não são totalmente contabilizadas.
- A escala pixel-metro usa a maior linha horizontal do material. A imagem precisa ter fundo branco e o corpo inteiro visível.

## Como citar

Se usar este código, cite:

> TOLEDO, A. F. A. *Dimensionamento de trincas em imagens de campos de fases* (código MATLAB). Faculdade de Engenharia Mecânica, Unicamp, 2026. Disponível em: https://github.com/Feitosza/Script-para-dimensionamento-de-trincas-em-materiais.git

O GitHub também gera a citação pelo botão **Cite this repository**, a partir do arquivo `CITATION.cff`.

## Autor

Arthur Feitosa Alves Toledo, sob orientação do Prof. Dr. Marco Lúcio Bittencourt. Faculdade de Engenharia Mecânica, Universidade Estadual de Campinas.

## Licença

Distribuído sob a licença MIT. Veja o arquivo `LICENSE`.
