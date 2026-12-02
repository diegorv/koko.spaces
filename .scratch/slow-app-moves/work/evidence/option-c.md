<!-- Report of the Option C agent (Fable, fresh context, brief in options-brief.md), 2026-12-02. Unedited. -->

## Opção C — escanear depois de um park que falhou

**Resumo:** a versão literal (um scan logo após a falha) não corrige nada: os logs mostram que esse scan já acontece hoje e volta com `effects 0`. Só funciona repetindo o scan até o app responder, e mesmo assim cobre apenas o park. Não fecharia o Issue só com C.

### 1. O que mudaria

O scan logo após a falha já existe e não adianta:
- run2: o park falha às 17:22:40.237 e `#1342 observed … effects 0` chega às 17:22:41.260 (`run2/stream.log:13-14`).
- run5: `#1399` repete o padrão (`run5-reload/stream.log:14-15`).
- Motivo: a leitura do app parado falha, vira `notAnswering` (`AccessibilityElement.swift:22-23`, `AppAnswer+Reading.swift`) e o core não mexe nas janelas dele.

Variantes:
- **C1, um scan imediato:** inútil, pelo motivo acima.
- **C2, um scan após atraso fixo:** perde qualquer travamento maior que o atraso.
- **C3, repetir até o app responder (a que eu escolheria):** reaproveita o tick de 2 s que já existe.

Mudanças da C3, cerca de 30–50 linhas de produção mais testes:
- `EffectDispatcher.swift:274` (catch de `carryOut`): avisar o Engine quando um `.park` falha com `.cannotComplete`, por um callback como o `reparkCapped` (`:65-71`). Só esse erro, para um park recusado não gastar o teto.
- `Engine.swift:232`: ligar o callback a um conjunto de pids aguardando.
- `Engine+Observing.swift:154`: o tick pede scan também quando o conjunto não está vazio, mantendo o `!isScanInFlight`.
- `Engine.swift:502`: tirar o pid quando o app respondeu com o botão do mouse solto (`WorkspaceState+Observed.swift:375`), o processo sumiu ou a janela não está mais parked.
- Valor a decidir: por quanto tempo insistir. Eu poria 60 s, igual a `reparkPeriod`.

### 2. O que corrige e o que não corrige

| Caso | Resultado com C3 |
| --- | --- |
| Park falho (run2) | Corrige. Unity volta ao park point até uns 2–3 s depois de responder (≈17:22:48), em vez de 2 min. |
| Restore falho (run3) | Não corrige. O scan só registra `shown in the state but seen at its park point` (`Engine.swift:509`); a spec diz "report only" por decisão do dono. |
| Hotkey do workspace já mostrado (run4) | Não corrige. |
| Focus falho (run3) | Não corrige. |
| Travamento de 13–18 s | Corrige se o limite for maior que ele. Não sei se o Unity responde leituras e recusa escritas nesse intervalo; se sim, cada re-park falho gasta o teto. |
| App que nunca volta | Não corrige. A janela fica visível; o polling para no limite ou quando o processo morre. |
| 6 → 2 → 6 no mesmo travamento | Seguro. O re-park nasce do estado no momento do scan (`WorkspaceState+Observed.swift:423-428`); com a janela já `shown`, nada é emitido. Não há replay de efeito velho, a vantagem real sobre B. O foco continua perdido. |

### 3. Riscos

- **Worker de uma thread por app:** cada leitura de polling prende a thread do Unity por até 1 s, e um park ou restore novo espera atrás dela (`AccessibilityWorker.swift:69-84`). Como o tick respeita `!isScanInFlight`, não acumula.
- **Lanes do `EffectDispatcher`:** o re-park entra pela lane normal. Um park falho também grava `landings` (`EffectDispatcher.swift:242`), então scans tirados antes da falha são descartados (`:134`), o que é o comportamento certo.
- **Prazo de 3 s do scan:** com app parado o scan volta em cerca de 1 s (run2: 1,02 s), atrasando as observações dos outros apps nesse tanto a cada 2 s.
- **Cancelamento de scans (Issue relacionado):** C3 não cancela scans em voo, mas cliques do usuário cancelam os dele (`Engine+Observing.swift:73`). Clicando uma vez por segundo, o re-park só chega quando o usuário para. C herda esse bug e melhora quando aquele Issue for feito.
- **Teto de re-park:** o re-park conta no 3/min (`EffectDispatcher.swift:138-143`). Três falhas seguidas deixam a janela visível e, sem nova falha, o polling para; volta-se ao comportamento de hoje.
- **Relaunch:** o conjunto fica só em memória. No relaunch a janela vista na tela vira `shown` (`WorkspaceState+Relaunch.swift:184-186`); não rastreei o que acontece depois.
- **Múltiplos displays:** C não toca em geometria; usa o caminho de escape já testado no core com 2–3 displays. Nada verificado em hardware.

### 4. Testabilidade

- O seam existe: `FakeWindowSystem.failingCalls` falha o park sem mover a janela (`FakeWindowSystem.swift:234`) e `FakeScheduler.advance` dispara o tick.
- Teste que fica vermelho hoje: switch, park falha, limpar `failingCalls`, avançar 2 s, esperar um segundo `.park` e a janela no park point. Hoje o tick não escaneia porque os ids não mudaram.
- Armadilha: simular o travamento com `.notAnswering` remove as janelas da lista do fake (`:240-246`). Quando o app "volta", os ids mudam e o tick atual já escaneia, então o teste passaria sem a mudança. É preciso usar `hungPIDs`, que custa 3 s reais por scan, ou ajustar o fake.

### 5. Spec e docs

Em `docs/spec/parking-and-rescue.md`:
- "What you see when a park fails": passa a `tested` e descreve o polling e seu limite.
- "A failed move is logged and not retried" e "Not covered": ajustar o texto.
- Fixed values: nova linha para o limite.
- Open points: remover o item do gatilho do re-park.
- Multiple displays: registrar que não foi verificado em hardware.

"What you see when a restore fails" fica igual.

### 6. Veredito

**Não fazer C sozinha como resposta ao Issue.**
- **Contra D (não mudar nada):** C3 é melhor. Dois minutos com o Unity cobrindo outro workspace é o sintoma que o dono relatou, e C3 o resolve com pouco código e sem risco de efeito velho.
- **Contra B (retry quando o app responder):** C é mais segura, mas cobre só o park. Se B for feita, C fica redundante.
- **Contra A (timeout maior):** não avaliei A a fundo. A também cobre restore e focus, mas só até o novo limite; C3 cobre parks além dele. As duas se complementam.

Se o dono quiser o menor conserto seguro, C3 serve como metade "park", deixando restore e focus explicitamente abertos.

**Argumento mais forte contra C:** é polling para compensar um estado que diverge da tela, cobre um de quatro sintomas, e a metade que falta (reparar uma janela `shown` presa no park point) já foi recusada pelo dono uma vez. Vira um remendo assimétrico que uma solução geral tornaria código morto.

**Não verificado:** nada foi executado, nem testes nem build. As linhas de `Editor.log` vêm do FINDINGS, não conferi. Não sei se o Unity responde leituras durante os refreshes longos.
