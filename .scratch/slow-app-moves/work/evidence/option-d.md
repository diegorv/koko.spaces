<!-- Report of the Option D agent (Fable, fresh context, brief in options-brief.md), 2026-12-02. Unedited. -->

## Opção D (não mudar nada, fechar como wontfix): avaliação

**Veredito curto: não recomendo D.** O comportamento observado bate com a letra da spec, mas a spec o marcava `untested`, e o teste mostrou um resultado pior do que o texto sugere.

### 1. O que mudaria
Só documentos:
- **Issue** `.scratch/slow-app-moves/issues/01-…md`: `Status: wontfix`, com um comentário resumindo `FINDINGS.md` (run2 a run5) e o motivo.
- **Spec** `docs/spec/parking-and-rescue.md`: as seções "What you see when a park fails" (:101) e "What you see when a restore fails" (:133) continuam `untested`, porque não há teste automatizado. Ganham a nota do que foi visto à mão em 2026-12-02, em um display.
- **Open point** "What triggers the scan that re-parks…": passa a ter resposta parcial. Em run2 nenhuma notificação AX chegou depois que o Unity voltou a responder, e o pedido que estourou o timeout não foi aplicado depois.

Variantes:
- **D1:** wontfix puro.
- **D2:** wontfix com as correções de spec do item 5.
- **D3:** D2 com gatilho de revisão. Reabrir quando `01-coalesce-window-scans` entrar e medir de novo, ou quando `effect not carried out` de park/restore aparecer em mais de um dia de uso.

Se D for imposta, eu escolheria D3: o Issue de coalescência muda o comportamento dos scans durante o travamento e pode reduzir o problema sem código novo.

### 2. O que o dono aguenta
- **Park falho (run2):** o Unity fica em tela cheia sobre o outro workspace enquanto `koko state` diz `parked`. Só sai quando um scan roda depois de o app voltar. Em run2 isso levou cerca de 2 min, sem nenhum evento entre 17:22:46 e 17:24:38. Os gatilhos são mouse-up (`PointerService.swift:92`), ativação de app, notificações AX e mudança de ids de janela (`Engine+Observing.swift:144`). Digitar num terminal não gera nenhum deles.
- **run5 mostra o lado bom:** um scan em voo quando o Unity voltou re-estacionou em 150 ms. Em run2-click o re-park veio só no segundo scan, 1,27 s após o mouse-up. Não descobri por que o primeiro deu `effects 0`.
- **Restore falho (run3):** o workspace 6 fica vazio, com o Unity no park point e o estado `shown`. O log "left at park point" exige que o app responda no scan (`WorkspaceState+Observed.swift:777-790`) e não move nada.
- **Hotkey do workspace já mostrado (run4):** não faz nada. `switchDesk` com `target == active` só chama `reassertEveryDisplay` (`WorkspaceState+Switch.swift:124`), e `assertDesk` pula janela `.shown` no próprio display (`:334-338`). Também não emite foco. A saída é ir a outro workspace e voltar.
- **Foco falho (run3):** o Unity não recebe o foco. Para onde vai o teclado nesse caso, não verifiquei; pode ficar no app do workspace anterior, já estacionado.
- **Refreshes de 13–18 s:** se o AX fica bloqueado o tempo todo é desconhecido (dois switches passaram). No pior caso, toda troca nessa janela falha.
- **App que nunca volta:** a janela fica visível para sempre sobre os outros workspaces, porque app `notAnswering` não é re-estacionado (spec :109). Só force quit resolve; aceitável.
- **6 → 2 → 6 no mesmo travamento:** park e restore falham, o Unity nunca saiu do lugar e o estado volta a `shown`. Fica certo por acidente, sem o foco. Na ordem inversa (2 → 6 → 2) também fica coerente.

**Frequência (estimativa):** o `Editor.log` da sessão de cerca de 49 min tem 16 domain reloads (70 s somados, máximo 20 s) e 18 refreshes de 1 s ou mais (203 s somados, 6 acima de 10 s). Isso inclui a inicialização e pelo menos 2 reloads provocados pela triagem. Dá uns 5–7% do tempo com a main thread ocupada, como teto. O uso é correlacionado: o dono sai do Unity quando ele trava e volta quando o agente termina, que é quando compila. No incidente, 4 de 6 trocas falharam em 40 s; ocioso, 15 trocas sem falha. Eu esperaria algumas ocorrências por hora de trabalho com agentes, em rajadas.

### 3. Riscos de deixar
- **Divergência silenciosa:** não há HUD, e `koko state` e a barra mentem até o próximo scan.
- **Cancelamento de scans:** `Engine+Observing.swift:73` cancela o scan em voo a cada gatilho, e cada scan espera até 3 s pelo app travado (`WindowScan.swift:14`). Clicar durante o travamento adia o re-park. Corrigir a coalescência melhora D, mas não cria gatilho para quem só usa o teclado.
- **Cap de re-parks:** o re-park conta no cap ao ser enfileirado, não ao dar certo (`EffectDispatcher.swift:143`). Três re-parks falhos num Unity que responde e trava de novo (run5 teve um intervalo de 0,12 s) deixam a janela visível por até 60 s.
- **Relaunch:** `takeVisibilities` (`WorkspaceState+Relaunch.swift:172`) refaz a visibilidade pela lista do CoreGraphics, então um relaunch corrige os dois casos. Li só esse trecho.
- **Vários displays:** não testado em hardware. Pelo código, um park falho deixa a janela sobre o display onde estava. Um restore falho com o park point centrado em display vizinho é coberto por "A restored window still at its park point" (:117), com testes de core apenas.

### 4. Testabilidade
- Hoje não há teste que siga um park falho até o re-park (a própria spec diz isso em :107).
- Não há teste de que a janela escapada de um app `notAnswering` não é re-estacionada (:115).
- Não há teste do caso run4.
- Restore falho tem só os testes de log (`EngineDispatchTests.swift:705`, `:724`, `:744`).
- O material existe: `FakeWindowSystem` tem `failingCalls` e `hungPIDs` (`Support/FakeWindowSystem.swift:21`, `:52`, `:233-234`). Daria para escrever testes de Engine que fixam o comportamento atual: park falho, scan com o app travado sem re-park, scan com o app de volta re-estaciona uma vez, e hotkey do workspace mostrado com `effects 0`.

### 5. Mudanças de spec que D ainda exige
- "What you see when a park fails": trocar "comes from the next window event" pelo fato medido. Sem mouse-up, ativação ou mudança de janelas, nada acontece (2 min em run2).
- "What you see when a restore fails": acrescentar que o hotkey do workspace já mostrado não pede outro restore (run4) e que o foco também falha.
- Open point do gatilho: registrar que não chega notificação AX de moved depois de um move recusado por timeout.
- "Not covered": citar o Issue fechado como o motivo de "A failed move is retried" continuar fora.

### 6. Veredito
**Não fazer D como resposta final.**
- O argumento mais forte contra D: o dono reportou isso como bug, e o fluxo dele (Unity com agentes editando scripts) bate no caso várias vezes por hora. O resultado é uma janela errada cobrindo metade de outro workspace por tempo indefinido, sem aviso. "Working as specified" vale só pela letra.
- A favor de D: custo zero, o koko ainda não está em uso real, tudo se recupera com um clique ou um vai-e-volta, e nada de dado se perde.
- A (timeout maior) sozinha não cobre os 4–5 s medidos sem atrasar a fila do app.
- B ou C atacam a causa visível. C é a menor e reusa o caminho de escaped já testado, mas não cobre o restore.
- D serve como resíduo de qualquer uma delas, para o app que nunca volta e para os documentos do item 5.

**Não verifiquei:** o comportamento em vários displays, o destino do teclado após o foco falho, se o AX fica bloqueado durante todo o refresh de 13–18 s, e o caminho completo do relaunch. Não rodei nenhum teste nem comando `koko`.
