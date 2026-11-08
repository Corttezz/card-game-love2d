# Página da Steam do Grimoire: v2 (20/10/2026)

Pacote completo de material da loja, feito do jogo real. A pesquisa que embasa cada escolha está em `research-2026-10-20.md`, nesta pasta.

## O que existe e onde

| Peça | Arquivo | Origem |
|---|---|---|
| Trailer principal (78 s) | `build/trailer/grimoire_trailer_main.mp4` | gravação do jogo + `tools/trailer_build.py` |
| Trailer com abertura do grimório (81 s) | `build/trailer/grimoire_trailer_book.mp4` | idem + 8 s gerados (Veo 3.1 Lite) re-pixelizados |
| Trailer dos chefes (54 s) | `build/trailer/grimoire_trailer_bosses.mp4` | idem |
| Gancho (22 s), para redes e anúncio | `build/trailer/grimoire_hook_20s.mp4` | idem |
| Cápsulas, 3 conceitos (road / hall / book) | `steam/store/v2/<conceito>/*.png` | `tools/store_capsules.py` |
| Comparativo das cápsulas, inclusive em 120x45 | `steam/store/v2/_comparativo.png` | idem |
| 10 screenshots 1920x1080 (en) | `steam/store/v2/screenshots/en/` | quadros da gravação |
| 5 GIFs para a descrição | `steam/store/v2/gifs/` | gravação sem CRT |
| Cápsulas v1 (12/out) | `steam/store/*.png` | `tools/store_art.py` |

**Vídeos:**
- O `build/` está fora do git.
- O master sai em H.264 CRF 17 a 1080p30, com AAC 256k e −14 LUFS.
- O `_web.mp4` (720p, até 14 MB) é só para revisão.
- Para refazer: `python tools/trailer_build.py [nome]`. As gravações ficam em `%APPDATA%/LOVE/card-game-trailer/trailer` (ver `memory/trailer_capture.md`).

## Decisões (minhas, revisáveis)

### Trailer principal

Estrutura medida nos 8 trailers de referência:
- **Abertura sem logo:** os primeiros 6 s, que viram o microtrailer automático da loja, mostram a mão viva, as cartas voando com "COMBO" e o mundo-domo com o castelo.
- **Loop inteiro até 20 s:** combate, depois "A ROGUELIKE DECKBUILDER", recompensa com revelação rara ("BUILD A LIVING DECK"), encruzilhada ("CHOOSE YOUR ROAD").
- **Seis biomas** em cerca de 2 s cada ("SIX ACTS"), seguidos da loja ("JOKERS. RELICS. PACKS.").
- **Silêncio antes do chefe**, o mesmo recurso que o jogo usa: a música morre na porta do castelo e entram os olhos no escuro, só com efeitos.
- **A música volta como drop** na entrada do Rei-Carniça. Depois vêm Lich, Tirano, Monarca e Rainha ("SIX BOSSES" / "SIX RULES").
- **Pico em 81% da duração** (a referência é 78%), corte seco, morte do chefe e o coringa-troféu subindo.
- **Cartão final:** logo + "A ROGUELIKE DECKBUILDER" + "WISHLIST ON STEAM" por 5 s.
- Os cartões de texto têm de 2 a 4 palavras, na fonte do próprio jogo (Grimoire Pixel), com no máximo 7 cartões.

### Versões

- **`book`:** a mesma estrutura, abrindo com o grimório no altar do menu. As páginas brilham, uma carta gira no ar e cai na carta real do jogo (Eclipse Halo).
  - É o único trecho gerado por IA: 8 s, 12 créditos.
  - O clip passou por **re-pixelização** antes de entrar: 1 pixel da arte = 4 da tela, paleta das imagens de referência, sem pontilhado, e os últimos 0,8 s fundem com a arte limpa. Sem isso o brilho saía liso, com "cara de IA".
  - **Recomendação:** use o `main` como 1º vídeo da página, porque o `book` atrasa o gameplay para 5,8 s e o microtrailer pegaria só o livro. O `book` serve como 2º vídeo ou em redes.
- **`bosses`:** cinco entradas de chefe completas, com a música do Tirano, mais "LEARN THEIR RULES" e "BREAK THEM". Funciona como 2º vídeo da página (a Steam mostra no máximo 2 antes dos screenshots) ou para o anúncio dos chefes.
- **`hook`:** 22 s, sem texto até o logo. Para TikTok, Shorts e anúncios: o Steam Next Fest e a imprensa pedem um corte curto.

### Cápsulas

Três conceitos, todos com arte do jogo em escala inteira (nearest) e o logo pixel do `store_art.py`:
- **hall:** a Rainha do Eclipse na porta de luz do salão dela, com coringas de chefe nas laterais. **É a minha recomendação para header, main e small.** É a silhueta de maior contraste entre os concorrentes; a pesquisa mostra 8 de 11 capas em par quente/frio, e a nossa é preto/branco/violeta, que se destaca.
- **book:** o grimório aberto no altar com três cartas. **Recomendo para a library capsule e a vertical**, porque diz o nome do jogo (grimório + cartas) sem precisar ler.
- **road:** a v1 refinada (estrada, castelo, Rainha, leque de cartas). É a mais "explicativa" do loop, mas a menos marcante.

**Regras checadas:**
- O logo ocupa 34 a 38% da altura no header. A referência é 40% ou mais: Balatro tem 47%. O logo é largo e não cabe mais alto sem cortar.
- Em 120x45 os três ficam legíveis (ver comparativo).
- Sem texto além do nome, sem nota, prêmio ou CTA.

### Screenshots (ordem)

| # | Cena | Cor dominante |
|---|---|---|
| 1 | Combate com mão viva, prévia de dano e intenção | violeta |
| 2 | Salão do Tirano com as correntes (mecânica) | vermelho |
| 3 | Combo no gelo | azul-gelo |
| 4 | Loja (Balcão do Mercador) | madeira |
| 5 | Recompensa com coringa raro | dourado |
| 6 | Encruzilhada | violeta-noite |
| 7 | Salão do Lich | roxo |
| 8 | Seleção de classe (emblema do mago) | |
| 9 | Combo no crepúsculo (ato 6) | |
| 10 | Salão do Rei-Carniça | |

Os 4 primeiros (os que o hover da Steam mostra) têm quatro cores dominantes diferentes. Todos são gameplay puro, como a regra "exclusively gameplay" exige.

### GIFs da descrição (520 a 600 px, 1,5 a 5,3 MB)

| GIF | Cena |
|---|---|
| `01_living_hand` | mão com hover e carta viva |
| `02_combo` | cartas voando e "COMBO! Volley" |
| `03_road` | a estrada e o castelo crescendo |
| `04_boss_entrance` | olhos no escuro, corvos, Rei-Carniça |
| `05_rare_joker` | revelação rara |

Gravados com o CRT desligado: com o CRT, o grão dobrava o tamanho. Não achei limite oficial de tamanho de GIF na descrição (só uma sugestão de 15 MB num fórum).

## Descrição curta (escolher 1, até cerca de 300 caracteres)

1. "A dark roguelike deckbuilder bound in an old grimoire. Walk the road around a tiny dying world, fight what climbs over the horizon, bend every hand with jokers, and break six bosses in their halls before you reach the castle." (225)
2. "Choose a class emblem, draft a deck of living cards and stack jokers that twist every play. Six acts, six bosses with their own rules, one road toward the castle. A pixel-art deckbuilder for players who like to plan three turns ahead." (234)
3. **Minha recomendação** (234): "A pixel-art roguelike deckbuilder. Draft living cards, stack jokers that twist every play, and walk a single road across six cursed acts. Every act ends in a hall, and every boss plays by its own rules. Learn them. Break them."

## Descrição longa (rascunho, en)

> **Slay the Spire runs. Balatro jokers. A cursed grimoire.**
>
> [GIF 02_combo]
>
> **Build a living deck.** Every card in Grimoire is animated pixel art. Draft attacks, walls and spells as a Warrior, a Mage or a Rogue, and watch every play chain into Volley, Wall and Pair combos.
>
> [GIF 05_rare_joker]
>
> **Bend every hand with jokers.** Passive jokers tick in order after each play. Collect as many as you find and choose which ones ride with you.
>
> [GIF 03_road]
>
> **Choose your road.** Six acts, six biomes, one castle on the horizon. Battles, elites, shops, campfires and events, with a hand-drawn journey map of every branch you did not take.
>
> [GIF 04_boss_entrance]
>
> **Six bosses. Six rules.** The Carrion King's crows, the Lich's ritual runes, the Tyrant's chains, the Monarch's frost, the Colossus' roots, the Queen's moon. Learn them, then break them.
>
> **Features**
> - 3 classes, 130+ living cards, jokers and relics
> - 6 acts with their own enemies, weather and bosses
> - Damage preview that shows the exact number before you commit
> - Endless mode and 10 Grimoire Seals of escalating difficulty
> - Full keyboard and gamepad support, 5 languages

A âncora "Slay the Spire runs. Balatro jokers." fica só na descrição longa, nunca na curta (risco de revisão). Confira os números de cartas e idiomas antes de publicar.

## Pendências antes de publicar

1. **Licença da música e dos SFX.**
   - O trailer usa a faixa do Rei-Carniça e a do Tirano: geradas localmente com ACE-Step 1.5, uso comercial ok.
   - Os efeitos sonoros do jogo vêm do ElevenLabs no plano gratuito, que NÃO permite uso comercial. Antes de subir o trailer, regenere os SFX num plano pago, ou regrave o áudio do trailer depois que o jogo trocar os SFX (o `trailer_build` reconstrói o áudio sozinho a partir do log).
2. **Declarar conteúdo gerado por IA** no formulário da Steam (arte PixelLab, música e SFX, os 8 s do `book`).
3. **Screenshots em pt-BR** (por enquanto só en): gravar de novo com `TRAILER_LOCALE=pt_BR`.
4. **A captura do mundo** usada nas cápsulas `road` é de 12/out. Os postes e a grama mudaram depois: recapturar com `python tools/store_art.py capture` antes de usar `road`.
