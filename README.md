# Soul Rift

Ação sobrenatural em terceira pessoa para celular: capture fantasmas, use os poderes deles e pague com corrupção.
Feito em **Godot 4.7.2** (renderizador Compatibility), jogável no navegador, Android e iOS.

## Uma partida
Bunker → Mansão Vesper (salas sorteadas) → quebrar 3 selos → fenda opcional → O Coveiro → extração.
Dá para extrair antes, a partir do primeiro selo. Ao cair, você perde 65% do que juntou.

## Controles
| | Celular | Teclado e mouse |
|---|---|---|
| Andar / olhar | arrastar à esquerda / à direita | WASD / mouse |
| Atirar, lâmina | botões | clique esquerdo, F |
| Esquiva, recarga | botões | espaço, R |
| Poderes, suprema | aparecem ao absorver | Q, E, G |
| Capturar / interagir | botão de contexto (segure) | C |

## Pastas
- `scripts/` regras e telas: `mission.gd` (partida), `player.gd`, `foe.gd` (base das entidades), `scares.gd` (diretor de sustos), `hud.gd`, `hub.gd`
- `shaders/` tudo que é superfície, névoa, portal e tela
- `tools/sculpt*.py` e `tools/human.py` (precisa do MakeHuman clonado em `$MAKEHUMAN`) esculpem as entidades e geram os `.glb`; `tools/gen_sfx.py` gera os sons
- `tests/run.sh` regras + robô que joga partidas inteiras (`GODOT=/caminho/godot tests/run.sh`)

## Publicação
Cada envio testa, exporta e atualiza a branch `gh-pages` (`.github/workflows/pages.yml`).
Em *Settings → Pages*, a origem deve ser *Deploy from a branch* → `gh-pages` → `/ (root)`.

## Créditos
Mortos, móveis e cemitério: KayKit, de Kay Lousberg (CC0). Fontes Cinzel e Rajdhani (OFL). Licenças em `assets/licenses/`.
Anatomia de base do Hunter e da Noiva: MakeHuman (CC0), de makehumancommunity/makehuman.
Entidades esculpidas, shaders e sons: feitos para este projeto.
