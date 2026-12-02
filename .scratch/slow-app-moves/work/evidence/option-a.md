<!-- Report of the Option A agent (Fable, fresh context, brief in options-brief.md), 2026-12-02. Unedited. -->

## Opção A: timeout de AX maior para moves (park e restore) do que para leituras

Veredito curto: **não como correção única da Issue**. Só vale como paliativo barato, com T ≈ 10 s, se o dono aceitar verificação apenas manual.

### 1. O que mudaria

Hoje o timeout de 1 s é aplicado em dois pontos do caminho de um move:
- no elemento do app, em `Sources/KokoPlatform/Accessibility/AccessibilityWorker.swift:77` (constante em `:16`);
- no elemento da janela, em `Sources/KokoPlatform/Accessibility/AccessibilityElement.swift:62` (`window(_:inApp:)`, chamado por `perform` em `:46`).

Mudança:
- uma segunda constante (ex. `moveMessagingTimeout`);
- parâmetro de timeout em `run` (`AccessibilityWorker.swift:69`) e em `window(_:inApp:)`;
- `park` e `restore` (`AccessibilityWorker+Windows.swift:34`, `:48`) passam o valor maior; `focus` (`:61`) e `windowCandidates` (`:11`) ficam em 1 s.

Tamanho: cerca de 15 a 25 linhas de código, mais comentários e spec.

Variantes que importam:
- **Escopo: o timeout precisa valer para o corpo inteiro do move, não só para as escritas.** A primeira chamada de park e restore é uma leitura (`isEnhancedUserInterfaceOn`, `AccessibilityWorker+Windows.swift:36`, `:50`), e ela lança antes de qualquer passo. No run3 o restore falhou 1,03 s após o switch (17:25:53.886 → 54.912), ou seja, um único timeout. Uma variante "só nas escritas" não corrige nada.
- **Valor:** eu escolheria 10 s. Os stalls medidos são 4,4 s e 5,4 s (reload real), 8 s (sleep) e 7,0 s (reload do incidente); 5 a 6 s deixaria os dois últimos de fora.
- **Focus fica em 1 s:** ele roda na mesma lane depois do restore (`EffectDispatcher.swift:236-243`), então encontra o app já respondendo.

### 2. O que corrige e o que não corrige

| Caso | Resultado com T = 10 s |
| --- | --- |
| Park falho (run2, 7,7 s) | Corrige: o park cai quando o Unity volta, em vez de ficar cerca de 2 min sobre o WS 2. |
| Restore falho (run3, 7,6 s) | Corrige: o WS 6 fica vazio até cerca de 7,6 s e o Unity aparece sozinho. |
| Hotkey do workspace já mostrado (run4) | Não toca: continua `effects 0`. Só fica mais raro chegar nesse estado. |
| Focus falho (run3) | Corrige por consequência, pela ordem da lane. |
| Stall maior que T (13–18 s) | Não corrige: mesma falha de hoje, com o log saindo aos 10 s. Não se sabe se o AX ficou bloqueado o tempo todo nesses refreshes. |
| App que nunca volta | Não corrige, e cada efeito segura a lane 10 s em vez de 1 s. |
| 6 → 2 → 6 num stall | Estado final correto, mas com flicker: o park fica em `current`, o restore em `pending`, e os dois rodam em sequência quando o Unity volta. Hoje os dois falham e a janela fica no lugar certo por acaso. |

### 3. Riscos e novos modos de falha

- **Thread por app e scans (o principal).** A leitura do scan entra na fila da mesma thread, atrás do move preso. Hoje, com o app travado, ela falha em cerca de 1 s. Com A, enquanto houver um move preso, todo scan espera o prazo inteiro de 3 s (`WindowScan.swift:14`), e o scan aguarda todos os apps (`WindowScan.swift:27`). A observação dos apps saudáveis atrasa 3 s.
- **Cancelamento de scans (Issue relacionada).** Como cada trigger cancela o scan em voo (`Engine+Observing.swift:73`), scans de 3 s são cancelados com mais facilidade. A piora a inanição descrita ali até aquela Issue ser resolvida.
- **Sem acúmulo na fila.** Leituras canceladas são puladas quando a thread libera (`AccessibilityWorker.swift:75`).
- **Lanes.** Um efeito em voo não é cancelável por um switch novo; só `stop()` cancela (`EffectDispatcher.swift:88-95`). A fila continua limitada pelo latest-wins por janela (`:212-213`). Um app com N janelas travado ocupa a lane N × T.
- **Orçamento por chamada, não por efeito.** Um restore faz várias chamadas AX, cada uma com T.
- **Cap de re-park.** Sem mudança de regra. Um re-park com move pendente é descartado sem contar (`EffectDispatcher.swift:130-133`).
- **Quit e relaunch.** O quit corta em 3 s (`Engine+Termination.swift:7`), então A não ajuda nem piora ali. Nada é persistido.
- **Múltiplos displays.** Só pelo código: o timeout é por elemento e não depende de display. O plano de restore entre displays tem mais passos, logo pior caso mais longo. Não testado em hardware.
- **Regra do projeto.** Contraria a letra de SW-6 ("about 1 s", `docs/swift.md:21`).

### 4. Testabilidade

Fraca. O timeout vive abaixo do protocolo `WindowSystem`. O `FakeWindowSystem` não tem noção de timeout: `hungPIDs` dorme 10 s fixos (`Tests/KokoPlatformTests/Support/FakeWindowSystem.swift:17`, `:233`). `AccessibilityWorkerTests` usa o próprio processo e não faz chamada AX.

Um teste só poderia afirmar que `park` usa a constante maior, e isso passa trivialmente. Nenhum teste automático fica vermelho com este bug. A verificação real seria manual, com `tools/repro.sh` (`BUSY=sleep` e `BUSY=reload`) num build com T = 10.

### 5. Spec e docs

- `docs/spec/parking-and-rescue.md`: "Each app's moves run on their own" (`:75`, "at most 1 second"), a tabela de valores fixos (`:191`), "A failed move is logged", e os dois "What you see when … fails" (passam a valer só para stalls maiores que T). O open point do gatilho de scan continua aberto.
- `docs/spec/windows-come-and-go.md:209`, `docs/swift.md:21` (SW-6) e os comentários em `AccessibilityWorker.swift:14-16` e `WindowScan.swift:8-13`.

### 6. Veredito

- **Contra D:** A é melhor. O dono viu e reportou o Unity sobre o WS 2 por 2 min, e A resolve os reloads medidos.
- **Contra C:** A cobre também o restore, que C não cobre. Mas C cobre o park com stall de qualquer duração.
- **Contra B:** B cobre tudo que A cobre, mais os stalls maiores que T, e pode ser testado com o fake. Com B feito, A vira redundante.

**Argumento mais forte contra A:** ela não elimina a divergência entre estado e tela, só troca o limite de 1 s por 10 s. O incidente original tem refreshes de 13 a 18 s, e a falha volta idêntica acima de T. O preço é scans de 3 s durante o stall e nenhum teste capaz de ficar vermelho.

### Não verificado

- Que uma chamada AX com timeout maior de fato completa quando o app volta: é o comportamento esperado, mas não rodei nada.
- A semântica por elemento de `AXUIElementSetMessagingTimeout`: de memória, não consultei a documentação.
- Por que o park do run2 falhou em 1,8 s e não em 1,0 s: é compatível com uma leitura à frente na fila da thread, mas não confirmei.
- Qualquer comportamento em múltiplos displays.
