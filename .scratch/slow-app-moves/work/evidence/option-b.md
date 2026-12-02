<!-- Report of the Option B agent (Fable, fresh context, brief in options-brief.md), 2026-12-02. Unedited. -->

## Opção B: tentar de novo um park ou restore que falhou

Tudo abaixo vem de leitura de código e das capturas da triagem. Nada foi executado.

### 1. O que mudaria

Só `Sources/KokoPlatform/Engine/EffectDispatcher.swift`, cerca de 50 a 70 linhas de produção:

- `carryOut` (`:249-291`) passa a dizer se a falha foi `AccessibilityError.cannotComplete`.
- `drain` (`:236-246`), nesse caso, devolve o efeito ao início de `lane.pending`, a menos que já exista ali um move mais novo da mesma janela. Depois encerra e agenda a retomada da lane com `scheduler.schedule(after:)`.
- `Lane` (`:29-38`) ganha o agendamento e o prazo. `stop()` (`:88-95`) cancela o agendamento.

Variantes que importam:

- **Gatilho.** Não é preciso sonda nem scan: a primeira chamada de um park ou restore é uma leitura (`isEnhancedUserInterfaceOn`, `AccessibilityWorker+Windows.swift:36` e `:50`) que lança `cannotComplete` (`AccessibilityElement.swift:152`). Com o app travado, cada tentativa custa 1 s e não envia escrita. Eu usaria a própria tentativa como sonda.
- **Limite.** Eu escolheria pausa de 1 s entre tentativas e desistência 30 s após a primeira falha. Isso cobre 4,4 s, 5,4 s, 8 s e os 18,2 s.
- **Escopo.** Só `cannotComplete`. Outros códigos falham de forma permanente: o spec registra restores do Calculator falhando sem nada visível.
- **Focus.** Eu não o repetiria por conta própria. Com a lane pausada, o focus fica em `pending` atrás do restore e roda uma vez quando o restore passa.

### 2. O que resolve, caso a caso

- **Park falho (run2):** resolve. O park entra cerca de 1 a 2 s depois de o Unity voltar, em vez de 2 min.
- **Restore falho (run3):** resolve.
- **Focus falho (run3):** resolve de forma indireta, porque o focus deixa de ser tentado com o app travado.
- **Hotkey do workspace já mostrado (run4):** não muda, continua `effects 0`. Só deixa de ser necessário dentro do limite.
- **Travamento maior que o limite:** volta ao comportamento de hoje (re-park por "escaped" no próximo scan, ou trocar e voltar).
- **App que nunca responde:** cerca de 15 tentativas em 30 s, depois desiste.
- **6 → 2 → 6 num travamento:** o restore novo remove o park pendente (`:213`), e o estado final fica certo sem a janela piscar. Isso exige checar "há move mais novo?" antes de devolver o efeito à fila.

### 3. Riscos

- **Worker de uma thread por app:** cada tentativa ocupa a thread por até 1 s. Uma leitura de scan pode esperar atrás dela, mas o app já estaria `notAnswering`.
- **Lanes:** a pausa bloqueia toda a lane do app, o que é correto, porque tudo ali falharia. As outras lanes não são afetadas.
- **Scans e o prazo de 3 s:** com o retry pendente, a janela fica em `windowsBeingMoved` (`:151-155`). As observações ignoram a posição dela e o re-park é descartado como `movePending` (`:130`).
- **Cap de re-park:** o retry não conta para o cap de 3 por minuto.
- **Relato "left at park point":** atrasa até a desistência (até 30 s).
- **Cancelamento de scans (Issue relacionada):** B não depende de scan, então é imune.
- **Movimento tardio:** uma janela pode se mover até 30 s depois do pedido. Um focus atrasado pode roubar o teclado se nenhum focus mais novo o descartar (`:175-178`).
- **Quit:** `finished()` (`:195`) não pode esperar um retry agendado. Ao vivo, o teto já é de 3 s (`Engine+Termination.swift:7`).
- **App relançado ou morto:** a lane é por pid. Se o AX devolver `-25204` para um pid morto, haveria 30 s de tentativas inúteis, recriando o worker a cada scan (`LiveWindowSystem.swift:46`, `:141`). Não verifiquei qual erro o AX devolve nesse caso.
- **Relançar o koko:** o retry vive só em memória e se perde. Fica igual a hoje.
- **Múltiplos displays (só código, sem hardware):** o efeito repetido leva o ponto ou frame calculado na decisão. Uma mudança de display gera um re-assert que substitui o pendente. O restore lê os displays na hora da chamada (`LiveWindowSystem.swift:89`).

### 4. Testabilidade

- **Seam:** `WindowSystem`, com `FakeWindowSystem.failingCalls` (lança `cannotComplete`, `FakeWindowSystem.swift:234`) e `FakeScheduler.advance`. Os fakes existentes bastam.
- **Teste que fica vermelho hoje:** park falha, a falha é removida, o relógio avança, e esperam-se `calls == [park, park]` e a janela no park point. Hoje há um só park e a janela não se move.
- **Limite do teste:** `hungPIDs` dorme 10 s e depois tem sucesso, então não imita o timeout de 1 s. Que o Unity real aceita a repetição só se prova com `tools/repro.sh`.
- **Testes existentes afetados:** os três de "left at park point" (`EngineDispatchTests.swift:705`, `:723`, `:744`) avançam 1 s e mudariam de resultado. `RandomEngineRun.swift:924` casa cada chamada com um evento e precisaria entender repetições. Isso é mudança de comportamento `tested` e pede aprovação do dono.

### 5. Spec e docs

Em `docs/spec/parking-and-rescue.md`:

- "A failed move is logged and not retried" inverte para timeouts.
- "What you see when a park fails" e "What you see when a restore fails" ganham o retry e o limite.
- "Observations ignore…" passa a incluir o retry pendente.
- Fixed values ganha 1 s e 30 s.
- O open point do gatilho de re-park perde peso.

Não vi necessidade de ADR novo. O ADR-0005 não é tocado.

### 6. Veredito

**Fazer, na forma estreita acima.** É a única opção que cobre park e restore com um mecanismo só.

- **Contra A:** um timeout longo deixa o move velho em `current`, onde não pode ser substituído, e no 6 → 2 → 6 a janela sairia e voltaria.
- **Contra C:** não cobre o restore (run3), depende de scans que hoje são cancelados e gasta o cap.
- **Contra D:** o dono viu 2 min de Unity sobre o workspace errado, e todo reload de domínio (4 a 5 s) pode repetir isso.

**Argumento mais forte contra B:** ela põe uma máquina de tempo no dispatcher (pausa, prazo, cancelamento, quit) e inverte uma regra `tested`, com retrabalho em testes, para um defeito visível e recuperável com uma troca de workspace ou um clique. Se o dono considerar o caso raro, D ou A custam menos.

**Não verificado:**
- se o AX ficou bloqueado durante os refreshes de 13 a 18 s;
- o erro do AX para pid morto;
- qualquer comportamento em hardware com mais de um display.
