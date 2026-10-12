# Relatório de balanceamento — Out/2026 (frente BALANCEAMENTO)

> Escopo: auditoria carta a carta (Missão A) + IA de balanceamento e baterias
> (Missão B). **Atenção:** todas as baterias abaixo foram medidas ANTES do
> commit `01b0d94` (kit de golpes por criatura, chefes com mecânica). Os números
> de winrate descrevem o jogo com os inimigos antigos; uma bateria nova é
> obrigatória depois que a frente de inimigos fechar a afinação.

## 1. Auditoria carta a carta

Ferramenta `tools/audit_cards.lua`, trava `tools/test_card_audit.lua` (na suíte).
Joga cada carta num `Game` real (sozinha, com Força/Destreza 3, forjada +1/+2),
mede deltas reais e compara com os dados; renderiza a descrição nos 5 idiomas
(base e forjada) e cobra vocabulário/formato; jokers medidos com cartas-sonda e
um turno inimigo inteiro. Detalhes em `memory/card_audit.md`.

### Divergências descrição × comportamento corrigidas

| # | carta(s) | defeito | correção |
|---|---|---|---|
| 1 | Golpe Duplo, Raios Gêmeos, Presas Gêmeas, Medalhão Estelar | "Causa X de dano 2 vezes" somava a Força **uma** vez | Força vale por golpe (`EffectSystem.hitCount`); Golpe Duplo perdeu `strength_scaling` (mesmo número de antes) |
| 2 | toda carta de efeito/joker forjada | `passive` lia o catálogo, ignorando a forja | `passive` recompilado sobre a cópia da instância |
| 3 | Guardião do Escudo, Juggernaut, Baluarte Eterno, Estrepes | "quando o inimigo atacar, sofre N" | na verdade a **primeira defesa do turno arma N de Espinhos** — texto novo nos 5 idiomas |
| 4 | Barreira de Fogo, Escudo de Espinhos, Manto de Espinhos | não diziam "Espinhos" (o status da tela) | "arma N de Espinhos" |
| 5 | Sangria, Tempestade Primordial, Deus do Abismo, Abraço Sombrio, Cálice | números cravados no texto | `{value3}`, `{stacks4}`, `{pct}` (I18n ganhou 4º efeito e percentual) |
| 6 | Envenenar, Explosão de Cadáver | sem a duração do veneno | duração no texto |
| 7 | painel de detalhe (linhas de efeito) | "Dobra dano" para ×1.5, "Reflete N", "armadura", canalizar sem dizer o orbe, 5 tipos caindo no texto PT dos dados | bloco `effects.*` refeito nos 5 idiomas + compostos por `orbType`/`debuffName` |
| 8 | status Vulnerável | "dano de ataques" | amplia todo dano exceto DoT |
| 9 | 36 cartas | texto de reserva (`description` dos dados) defasado | `tools/balance_sync_desc.lua` + trava no `test_card_audit` |

Padronização: um termo por conceito e idioma (Compra/Ganha; Verursache/Heile;
Sombra/Shadow/Ombre/Schatten; Gelo/Glace/Eis; "em cartas de ataque/defesa";
"no início de cada turno"; "nesta batalha" só em mana máxima).

## 2. IA de balanceamento (piloto v6)

- `tools/balance_ai.lua`: busca exaustiva sobre os subconjuntos jogáveis da mão
  (até 10 cartas), simulados com o pipeline do jogo, pontuados em HP (golpe
  congelado agora + custo do resto da luta, tempo-até-matar turno a turno com
  DoT). Motor (compra/mana) com orçamento próprio.
- Deck building por **simulação** (`autoplay.evalDeckSim`): cada opção de
  recompensa/loja/tesoura (inclusive PULAR) é jogada contra o chefe do ato e uma
  luta comum à frente, mesmas seeds para todas.
- Instrumento corrigido: inimigo morto pelo pulso dos orbes ainda golpeava
  (o mago apanhava de cadáver); guard de não-progresso encerrava o turno após
  carta de custo 0; seed agora também em `math.random` (intent do inimigo).
- Banco de batalhas (`love . balance_bench`): mesmos retratos, mesma seed, só a
  decisão muda. v5 → v6: **11,0 → 8,1 HP perdidos por batalha**, mortes 19 → 13
  (482 batalhas).

### Como rodar

```
love . balance_sim 30 mage 500000        # uma classe por processo
love . balance_bench 6 all 700000 v5,v6  # A/B do combate
love . test_one audit_cards              # relatório completo da auditoria
love . test_one balance_sync_desc        # depois de mexer em número de carta
```

## 3. Baterias (inimigos pré-01b0d94)

| bateria | guerreiro | mago | ladino |
|---|---|---|---|
| piloto v5 (30/classe, seed 600000) | 7% | 0% | 0% |
| v6 só combate (40/classe) | 8% | 0% | 0% |
| **v6 completo** (40/classe, seed 620000) | **70%** | 23% | 25% |
| main `d68dc4e` + passivas por ato `82b5852` (30/classe) | 47% | ~28% | 43% |

Lição: o winrate de 0-7% era do **piloto**, não do jogo — o deck building por
simulação multiplicou a vitória por 10. Ritmo medido (v6, seed 620000): mago e
ladino causam ~15% menos dano/turno que o guerreiro do A3 em diante e sofrem
~70% mais por turno; morrem no chefe do A3 e nos atos 5-6.

Rodadas de número da frente (r1/r2, não integradas — substituídas pela afinação
do main): r2 chegou a 55/23/33.

## 4. Pendências

- Bateria nova com os inimigos do `01b0d94` antes de qualquer ajuste de carta.
- Mago segue abaixo da meta (40-60%). Hipótese em aberto: o piloto valoriza
  mal orbes de longo prazo (o modelo de futuro desconta o evoke a 50%).
- Amostra por carta (3-14 runs com a carta) é ruidosa demais para nerf/buff
  carta a carta; use reforços amplos por classe ou baterias de 100+ runs.
