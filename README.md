# Floresta

Jogo cozy de sobrevivência leve em uma floresta realista. Godot 4.8 (OpenGL), PC Windows.

    tools/testar.sh                    # confere scripts e roda os testes em paralelo (ou só os citados: logica novo roca pesca caverna fauna salvo salvo2 tiros vila clima diario)
    tools/fotografar.sh PASTA_WINDOWS  # ABRE O JOGO NA TELA: só com autorização. Exporta e tira fotos (segundo argumento: `acabamento` menu, chuva, diário e festa; `novidades` roça, pesca, cavernas; `caca`; `vilas`; `custo` mede cada parte da imagem)

- `scripts/terreno.gd`, `floresta.gd`, `plantas.gd`: relevo, plantio e modelos das plantas
- `scripts/construcao.gd`: peças, encaixes e colisões
- `scripts/roca.gd`, `pesca.gd`, `caverna.gd`: cultivo, pesca e cavernas (o tunel e uma malha a parte; o shader do terreno recorta a boca)
- `scripts/fauna.gd`, `bicho.gd`: animais (comportamento, rastros, flechas; esqueleto e poses). As malhas `assets/models/bicho_*.res` saem de `tools/bichos.gd`; `tools/previa.gd` fotografa as poses
- `scripts/vila.gd`, `morador.gd`, `gente.gd`: vilas (lugar, casas, caminhos), moradores (rotina, poses, caminho) e tabelas de ofícios, preços, pedidos e falas. O relevo não muda; árvores dentro da vila mantêm o número, só não aparecem
- `scripts/mapa.gd`: mapa da tecla M
- `scripts/clima.gd`: chuva e neve; a previsão sai da semente e do dia, então não é salva. Uma grade de alturas impede a chuva dentro das casas
- `scripts/diario.gd`: objetivos (tecla J); com 12 cumpridos, as três vilas fazem a festa final
- `scripts/som.gd`: gravações, ambiente por lugar e hora, trilha. `tools/sons.mjs` corta as gravações e `tools/musica.mjs` compõe as músicas de `assets/som/`
- `tools/pessoas.json`, `pessoas.gd`, `pessoas_fotos.mjs`: montam `assets/pessoas/` a partir do MakeHuman; `previa_gente.gd` fotografa. `enxugar_modelos.mjs` reduz modelos do Poly Haven
- `scripts/itens.gd`: tabelas de itens, plantas, peixes e receitas
- `scripts/jogador.gd`, `ciclo.gd`, `interface.gd`, `som.gd`, `main.gd`
- `tools/fetch_assets.py` e `montar_galhos.mjs`: origem das fotos de galhos, casca e chão

`tools/dados/mundo_antigo*.json` são cópias de mundos salvos reais: os testes `salvo` e `salvo2` garantem que versões novas o abrem intacto.

O mapa sai da semente do mundo: mudar a geração ou a ordem do plantio invalida mundos salvos.

Materiais e modelos escaneados: Poly Haven (polyhaven.com), CC0. Corpos, roupas e cabelos: MakeHuman (makehumancommunity.org), CC0.

Sons: lista em `CREDITOS.md`, todos CC0.

Versão 1.0: todas as etapas prontas.

## Licença

O código deste projeto usa a licença MIT (veja `LICENSE`). Modelos, texturas, pessoas e gravações de terceiros continuam em CC0, conforme `CREDITOS.md`.
