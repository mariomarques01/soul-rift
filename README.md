# Soul Rift

Ação sobrenatural em primeira pessoa para celular: capture fantasmas, use os poderes deles e pague com corrupção.
Feito em **Godot 4.7.2** (renderizador Compatibility), jogável no navegador, Android e iOS.

## Uma partida
Bunker → Mansão Vesper (salas sorteadas) → quebrar 3 selos → Cemitério e O Coveiro → Cripta (3 altares) e a Mãe da Cripta → Igreja (3 sinos) e O Sineiro → Hospital (3 quadros de luz) e O Cirurgião → extração.
O progresso só anda para a frente: a missão seguinte começa na última fase alcançada (`Game.phase`).
Dá para extrair antes, a partir do primeiro selo. Ao cair, você perde 65% do que juntou.

## Controles
| | Celular | Teclado e mouse |
|---|---|---|
| Andar / olhar | arrastar à esquerda / à direita | WASD / mouse |
| Mirar e atirar | segurar o botão de tiro e arrastar | mouse, clique esquerdo |
| Esquiva / salto fantasma | um toque / dois toques | espaço / Q |
| Exorcismo (mire no fantasma) / círculo sagrado | tocar / segurar | 1 / 2 |
| Flash da câmera espiritual (quem resiste ao exorcismo) | botão | 3 |
| Grito, demônio | botão que aparece quando dá para usar | E, G |
| Recarga | automática | R |
| Capturar / interagir | botão de contexto (segure) | C |
| Almas equipadas (até duas) | botões com o nome do poder | F / V |

## Pastas
- `scripts/` regras e telas: `mission.gd` (partida), `player.gd`, `foe.gd` (base das entidades), `scares.gd` (diretor de sustos), `hud.gd`, `hub.gd`
- `shaders/` tudo que é superfície, névoa, portal e tela
- `tools/sculpt*.py` e `tools/human.py` (precisa do MakeHuman clonado em `$MAKEHUMAN`) esculpem as entidades e geram os `.glb`; `tools/gen_sfx.py`, `tools/church_sfx.py` e `tools/real_sfx.py` geram os sons
- `tests/run.sh` regras + robô que joga partidas inteiras (`GODOT=/caminho/godot tests/run.sh`)

## Publicação
Cada envio testa, exporta e atualiza a branch `gh-pages` (`.github/workflows/pages.yml`).
Em *Settings → Pages*, a origem deve ser *Deploy from a branch* → `gh-pages` → `/ (root)`.

## Créditos
Mortos, móveis e cemitério: KayKit, de Kay Lousberg (CC0). Fontes Cinzel e Rajdhani (OFL). Licenças em `assets/licenses/`.
Anatomia de base do Hunter, da Noiva e dos fantasmas: MakeHuman (CC0), de makehumancommunity/makehuman.
Sons: trechos CC0 do acervo ESC-50 (lista em `assets/licenses/ESC-50-clipes-CC0.txt`) misturados a síntese própria. Falas em latim: eSpeak NG (`tools/voice_sfx.py`).
Entidades esculpidas e shaders: feitos para este projeto.
