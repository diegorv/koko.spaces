# Avaliação da arquitetura de log do koko (commits 79f713de..41c9dbec)

## 1. Resumo

Os números não mostram um log "espalhado". As 1.740 linhas novas em `Sources/` ficaram concentradas: 67 % estão em `Sources/KokoPlatform/Engine/` e 49 % em quatro arquivos de funções puras que só montam texto. Os arquivos com chamada de log foram de 20 para 21. Os commits também reduziram os mecanismos de log: um único `EventLog` injetado substituiu 19 `Logger` soltos, e sobraram 5, quase todos de propósito. O incômodo do dono tem causa real, mas ela está em três pontos específicos:

1. `Engine.process`, o coração do shell, passou a misturar comportamento e log. São cerca de 38 das 139 linhas, em 7 pontos, mais 5 campos de estado que só o log usa.
2. Parte do log reconstrói fora do core as decisões que o core tomou (`DragLines.drop`, `EventChangeLines.Transitions`), copiando guardas e helpers privados. Essa é a dívida que cresce, e a Issue 11 vai aumentá-la.
3. Cada formato de linha fica fixado em até 4 lugares (montador, teste Swift, fixture e2e, spec).

Recomendação: não reestruturar. Registrar uma regra ("o porquê vem de uma consulta do core que o próprio reducer usa"), corrigir a Issue 11 antes de construí-la e mexer no resto só quando uma feature ou um bug pedir. Confiança média-alta.

## 2. Como o log funciona hoje

| Peça | Arquivo | Linhas | Papel |
|---|---|---|---|
| Formato do registro | `Sources/KokoCore/EventLog/EventLogRecord.swift`, `EventLogDayFile.swift` | 189 + 14 | JSON Lines, `seq`, ms, `private`; lido por `koko log` (`KokoCommand`) |
| Sink | `Sources/KokoPlatform/EventLogFile/EventLog.swift` | 63 | escreve no unified log (`os.Logger`, parte pública/privada) e, de `.notice` para cima, no arquivo do dia; `with(_:)` troca a categoria no mesmo arquivo |
| Escritor | `Sources/KokoPlatform/EventLogFile/EventLogFile.swift` | 175 | `AsyncStream` + task escritora, `events-AAAA-MM-DD.jsonl` 0600, 30 d / 100 MB, `finish()` no quit |
| Montadores de texto (puros) | `Engine/EventLogLine.swift`, `EventChangeLines.swift`, `DragLines.swift`, `StackingLines.swift` | 342 + 524 + 122 + 81 = 1.069 | `(before, after, event, index) -> texto` |
| Montador do socket (anterior) | `CommandSocket/CommandLogLine.swift` | 289 | linhas de requisição |
| Fiação | `Sources/KokoSpaces/KokoSpacesApp.swift:32-113` | — | um `EventLogFile`, um `EventLog(.events)`, 9 derivações `with(...)` injetadas (SW-16, SW-28) |

O caminho de uma linha: um evento chega a `Engine.process` (`Engine.swift:446`) → `state.handle` → o Engine chama um montador puro (`EventLogLine.processed`, `EventChangeLines.lines`, ...) → `eventLog.log(level:_:private:)` (`EventLog.swift:23`). Daí a linha vai (a) para o `Logger` (unified log, lido pelo oracle e2e com `category == "events"`, `e2e/src/oracles/events.ts:120`) e (b) para `EventLogFile.write` (`EventLogFile.swift:73`). O `write` atribui o `seq`, enfileira e a task anexa a linha ao arquivo do dia. O core não loga (ADR-0002, lint do ADR-0006). Quando o log precisa de um motivo, o core o expõe como valor (`Eligibility.decision`, `isResumable`).

## 3. Está espalhado?

### Largura (verificado por `git grep` em `79f713de~1` e `HEAD`)

| Medida | Antes | Agora |
|---|---|---|
| Arquivos em `Sources/` com chamada de log (fora `EventLog.swift`) | 20 | 21 (entrou `Engine+Settings.swift`) |
| Pontos de chamada (contagem por regex, aproximada) | ~61 | ~78 |
| Inicializadores que recebem `EventLog` | 4 (Engine, EffectDispatcher, LiveHUD, LiveCommandSocketServer) | 8 (+ LiveSettingsFile, CarbonHotkeyRegistry, LiveMouseTap, PointerService) |
| `Logger(subsystem:)` soltos | 19 (contagem da auditoria) | 5 (`TCCAccessibilityEntryResetter`, `LaunchAtLogin`, `BootSessionReader`, `SingleInstance` e o do próprio `EventLogFile`) |

Os pontos de log já existiam nos mesmos arquivos antes desses 15 commits. O que cresceu foi a profundidade dentro do Engine.

### Onde foram as 1.740 linhas de `Sources/` (`git diff --numstat 79f713de~1 HEAD`)

| Por camada | + linhas | % |
|---|---|---|
| `KokoPlatform/Engine/` | 1.158 | 67 % |
| `KokoCore` (formato, leitor `koko log`, consultas expostas) | 401 | 23 % |
| outros `KokoPlatform` (sink, arquivo, adaptadores) | 143 | 8 % |
| `KokoSpaces` (fiação) | 37 | 2 % |

| Por tipo | + linhas | Essencial ou acidental |
|---|---|---|
| Montadores de texto puros (EventChangeLines 524, EventLogLine +129, DragLines 122, StackingLines 81, `settingsWrittenLine` ~15) | ~870 | Essencial: alguém precisa montar o texto, e funções puras testáveis são o lugar certo. A parte acidental é a lógica-sombra (~150 linhas, abaixo). |
| Infraestrutura (EventLogRecord +151, EventLogFile +53, EventLog +22, leitor e CLI +96, flush no quit ~30) | ~370 | Essencial |
| Chamadas e estado de log no Engine e no dispatcher | ~245 | Misto: a chamada tem que estar em `process`, porque só ali existem `before`, `state`, `effects` e `index`. O estado de deduplicação e os ~38 trechos espalhados pelo método poderiam morar num único colaborador. |
| Core expondo razões (`Eligibility` +65, textos de invariantes +38, `windowsSeen` +22, `isResumable` +8, ...) | 141 | Essencial e no padrão certo: o reducer e o log usam a mesma consulta |
| Injeção nos adaptadores e no app shell | 105 (com −86) | Essencial pelas regras do projeto: SW-16 proíbe `static let shared` fora da raiz, e o dono descartou o sink global (D8) por isso |

Testes: +3.067 linhas (1,76 por linha de código). e2e: +197 linhas.

**Essencial.** Há código de log nos adaptadores, nos carregamentos de arquivo, no quit e no trust porque a informação nasce nesses lugares. A injeção por inicializador é exigência de SW-16 e SW-28.

**Acidental.** É acidental onde o código está e como foi organizado:
- o estado de log dentro do Engine;
- a reconstrução das decisões do core;
- fixtures e2e que só existem porque as linhas novas dividem a categoria `events` com o oracle;
- pequenas incoerências: três formatos de retorno entre os montadores (`String`, `EventChangeLines.Line`, `(level, text)`), e `EventLogLine.unmanaged` (`EventLogLine.swift:168-192`) devolve `EventChangeLines.Line`.

## 4. Custos verificados hoje

| # | Custo | Evidência |
|---|---|---|
| C1 | **`Engine.process` misturado.** Cerca de 38 das 139 linhas do método (446-584) são de log, em 7 pontos: 467-488, 532-533, 536, 538, 565, 568-577 e 581. Há 5 campos só de log (`observationTransitions`, `stacking`, `openViolations`, `reportedUnmanaged`, `windowsReportedAtParkPoint`, em 187-195 e 216) e 66 linhas de helpers (586-651). `Engine.swift` foi de 584 para 721 linhas, e o ADR-0002 chama o Engine de "a second, smaller test seam". A ordem das linhas (antes do `persist`, antes do `dispatch`, depois do re-handle do renumber) é implícita no método. | `Engine.swift` |
| C2 | **Lógica-sombra.** `DragLines.drop` repete o guard da regra de drop "in its order" (`DragLines.swift:65-72` contra `WorkspaceState+Pointer.swift:86-91`). Copia `owner(of:)` (`DragLines.swift:111-114` contra `WorkspaceState+Membership.swift:144-146`) e `isHidden` (`DragLines.swift:72` contra `WorkspaceState+DisplayAssignment.swift:104-106`), porque no core eles são `internal`. Também roda o reducer uma segunda vez numa cópia (`DragLines.swift:36-37`). `Transitions` refaz as condições do core para ignorar ou adiar uma observação (`EventChangeLines.swift:492-504` contra `WorkspaceState+Observed.swift:58`, `:142`, `:375`). O próprio doc diz "The reasons are the core's own tests". Atenuante: `DragLinesTests` roda o reducer real, então uma mudança num caminho testado aparece. Um ramo novo no core não aparece. | arquivos citados |
| C3 | **Imposto por formato de linha.** O texto exato fica fixado no montador, no literal do teste Swift, na cópia em `e2e/src/fixtures/events.ts` (que `fixtures.test.ts:18-20` obriga a bater com o teste) e no bullet da spec. A seção "Event log" de `docs/spec/persistence-and-recovery.md` tem cerca de 22 KB. Exemplo: o commit 41c9dbec mexeu em 11 arquivos para um tipo de linha. Mudar uma palavra custa 4 edições. | `git show --stat 41c9dbec` |
| C4 | **Fixtures e2e que só provam que o oracle ignora a linha.** `changed`, `dragged`, `stacked` e `quitTimeout` são importados apenas por `events.test.ts:4`, para afirmar `type: "other"`. Isso só é necessário porque as linhas novas usam a categoria `events`, a mesma que o oracle lê. | `e2e/src/oracles/events.test.ts` |
| C5 | **Peso dos testes.** `EngineDispatchTests` foi de 30 para 57 testes e de 1.053 para 1.843 linhas, com cerca de 23 testes de log. Não existe `EventLog` em memória, então um teste cria arquivo temporário, chama `finish()` e lê de volta (`EngineDispatchTests.swift:91-96`). Alguns montam um Engine inteiro para conferir uma linha, por exemplo `state.json missing` (`:918-925`). | arquivo citado |
| C6 | **Linha duplicada no quit (lido no código, não executado).** Quando o quit salva o arranjo, saem duas linhas: `logArrangementSavedAtQuit` (`Engine+Termination.swift:42-46`, categoria `termination`, de antes desses commits) e `EventChangeLines.arrangementLines` (`EventChangeLines.swift:71`, `events`, Issue 27). As duas disparam com a mesma condição. Nenhum teste cobre a primeira. Mostra linhas acrescentadas Issue a Issue sem um dono único. | arquivos citados |
| C7 | **Log no caminho do laço serial.** `await logStacking` lê a lista de janelas do window server dentro do passo (`Engine.swift:577`), e o próximo evento espera por isso. `invariantViolations()` roda a cada evento que não é `pointer` (`Engine.swift:601`). Verifiquei que essas chamadas estão nesse caminho. O custo em ms não foi medido. | `Engine.swift` |

## 5. Riscos e custos futuros

| Fonte | O que acrescenta | Tipo |
|---|---|---|
| Issue 11 | A linha `switch` é construída "from the state before and after", e `switch refused: <reason>` tem "one reason per guard of the core": é lógica-sombra nova. A metade do front-window já usa uma consulta compartilhada "so the reason cannot drift". A Issue segue o padrão bom numa metade e o ruim na outra. | verificado no texto da Issue |
| Issue 15 | Primeiro código de log na camada Accessibility: `EventLog` injetado em `LiveWindowSystem`, `AccessibilityWorker` e `AccessibilityWatcher`, mais estado por pid. É essencial, porque a falha acontece lá, e é o custo de SW-16. | verificado no texto |
| Issue 18 | `DragLines.drop` ganha campos (zona destacada, layout antes e depois). São fatos lidos do estado, não decisões, então pouca sombra nova. | verificado no texto |
| Issue 29 | Mais um closure de log em `Engine.swift:289`. Pequeno. | verificado no texto |
| Issue 30 | A forma preferida é uma consulta pura compartilhada com `fillPlaces`, o padrão bom. | verificado no texto |
| Parâmetros padrão | 9 parâmetros `= EventLog(.x)` em 7 tipos (`LiveSettingsFile.swift:21,27`, `LiveMouseTap.swift:30`, `LiveHUD.swift:26`, `CarbonHotkeyRegistry.swift:40`, `LiveCommandSocketServer.swift:47`, `PointerService.swift:78`, `Engine.swift:237,239`). Se a raiz esquecer de passar o argumento, a categoria some do arquivo do dia sem erro de compilação. Não encontrei caso real; os dois que existem (CLI, `flushLog`) são de propósito. | risco inferido |
| Mudança de regra no core | Se o drop ou os portões de observação mudarem, a linha pode mentir em silêncio. É exatamente o que o log deveria evitar ao depurar depois. | risco inferido |
| Mudanças de comportamento em `process` | Quem mexer no passo precisa contornar o log e manter uma ordem que não está escrita em lugar nenhum. | risco inferido |

## 6. Opções

| Opção | O que muda e tamanho | O que quebra ou obriga a mudar | O que compra | O que custa |
|---|---|---|---|---|
| **O0. Não mudar nada** | 0 | nada | zero risco e zero tempo; as Issues abertas seguem como estão | C1-C7 ficam; a Issue 11 acrescenta lógica-sombra; o Engine continua crescendo a cada linha por passo |
| **O1. Mudar só quando uma feature ou bug pedir** | caso a caso: corrigir uma linha quando ela mentir; reorganizar `process` quando uma mudança de comportamento ali ficar difícil | só o que o caso tocar | não gasta nada antes da necessidade | a dívida só aparece quando já custou: uma linha errada lida durante uma depuração |
| **O2. O1 + uma regra escrita + corrigir a Issue 11** | ~5-10 linhas de doc (uma frase em SW-28 ou junto das convenções da auditoria): "um porquê vem de uma consulta `package` do core que o próprio reducer usa; uma linha por passo vai para o montador, não para o corpo de `process`". Editar a Issue 11 para que `switch refused` use uma consulta compartilhada, como o front-window. | nada no código agora; a Issue 11 passa a mexer um pouco mais no core (~30-50 linhas + testes do core) e menos no Engine | impede o crescimento da lógica-sombra pela única Issue aberta que a aumenta; deixa por escrito o padrão que já deu certo (`Eligibility.decision`, `isResumable`) | regra sem lint depende de disciplina; a superfície `package` do core cresce |
| **O3. Extrair um registrador do passo** | arquivo novo em `Engine/` (~150-200 linhas) com o `eventLog`, os 5 estados de deduplicação e os helpers; `Engine.swift` perde ~110-130 linhas; `process` passa a ter 3-4 ganchos (depois do handle, antes do dispatch, depois do dispatch, async) | nenhum texto muda, então e2e e spec ficam intactos; os testes de `EngineDispatchTests` passam pelo Engine e pelo arquivo e continuam valendo, e os que comparam listas ordenadas pegam uma troca de ordem | `process` volta a ser lido como comportamento; o estado de log fica num lugar só; Issues futuras com linha por passo caem nesse tipo | mais um tipo e indireção; os ganchos não somem, porque a ordem depende de `persist` e `dispatch`; é refatoração sem bug que a peça |
| **O4. Trocar a lógica-sombra atual por consultas do core** | o drop do core passa a devolver seu ramo (enum) ou vira plano + aplicação (`WorkspaceState+Pointer.swift`, ~20-40 linhas); um `observationGate` usado por `observeFilling`, `decide` e `handle` (~20-30 linhas); `DragLines` perde ~50-60 linhas e `Transitions` ~15. Parcial barato: tornar `owner(of:)` e `isHidden` `package` (~4 linhas) e apagar as cópias. | mexe no reducer por um motivo de log, protegido pelos testes do core (SW-23); `DragLinesTests` segue igual se o texto não mudar | as duas linhas deixam de poder mentir | risco de mudar comportamento do drop e da observação; trabalho sem bug que o peça |
| **O5. `DecisionNotes` (camada 3 da auditoria)** | canal transitório em `WorkspaceState`; as regras anotam onde recusam ou escolhem; o Engine drena. Chega a ~100 pontos de regra com o tempo. | muda o contrato do reducer (campo fora de `==`); já foi descartado (D6) | todo porquê vem de quem decide; acaba com a lógica-sombra | o maior custo; mexe no núcleo do ADR-0002 por log |
| **O6. Sink global (D8)** | remove ~30 linhas de parâmetros e a fiação da Issue 15 | viola SW-16 e SW-21 (testes sem globais mutáveis); exige emendar as regras | menos fiação | um global compartilhado pelos testes; o dono já recusou |
| **O7. Categoria própria para as linhas de mudança, drag e stacking** | ~6 pontos de chamada; −~120 linhas de fixtures e testes TS | `koko log --category events` deixa de mostrá-las; spec, SKILL e ~20 filtros `.events` nos testes; arquivos antigos ficam com a convenção anterior | o oracle não as vê mais, e a regra de "sem `#`" deixa de valer para elas | convenção mista no histórico; ganho pequeno |

## 7. Veredito e confiança

- **A arquitetura não está ruim, e "espalhado" não descreve bem o problema.** O sink é único, injetado como as regras do projeto mandam, e o volume novo está concentrado em funções puras e testáveis. A amplitude quase não mudou (20 → 21 arquivos). Confiança alta: os números foram medidos.
- **Os problemas reais são três, nesta ordem de importância.**
  1. **A lógica-sombra (C2).** É a única que piora sozinha e pode fazer o log mentir.
  2. **O emaranhado em `Engine.process` (C1).** É o que dá a sensação de "espalhado".
  3. **O imposto por formato de linha (C3, C4).** Parte dele vem do estilo do projeto (spec e testes exatos); parte é acidental (as fixtures e2e).

  Confiança média-alta.
- **Recomendação: O2 agora, O1 para o resto.**
  - Escrever a regra e corrigir a Issue 11 antes que alguém a construa. É barato e corta a única fonte nova de lógica-sombra entre as Issues abertas.
  - Fazer O3 só se a próxima mudança em `process` (de log ou de comportamento) esbarrar no emaranhado. Feito sozinho, ele é refatoração sem defeito que a justifique.
  - Do O4, fazer só a parte barata (`owner(of:)`/`isHidden` como `package`) quando a Issue 18 abrir `DragLines.drop`. O resto só se uma linha de drop ou de observação for vista mentindo.
  - Não fazer O5, O6 nem O7.

  Confiança média nesta escolha: é um juízo de custo e benefício, e "não mudar nada" (O0) também é defensável para um projeto de um usuário só sem release.

## 8. O que não foi verificado

- Nada foi compilado nem rodado. As contagens de chamadas e de asserções vêm de regex e são aproximadas.
- O custo em tempo de C7 (leitura do window list, invariantes e diff a cada evento) não foi medido.
- A duplicata do quit (C6) foi lida no código, não reproduzida.
- Não reproduzi nenhuma divergência real entre `DragLines.drop`/`Transitions` e o core. Por leitura, existem casos que a cópia não modela: o guard `own` do drop do core (`WorkspaceState+Pointer.swift:88`) não tem par em `DragLines`, e "deferred: mouse down" resume um caminho em que o core ainda aplica os movimentos de comeback (`WorkspaceState+Observed.swift:368-375`). São inferências.
- Não li inteiros `LiveCommandSocketServer.swift`, `CommandLogLine.swift`, `LiveHUD.swift` nem o leitor em `KokoCommand.swift`.
- A lista de consumidores e2e e a classificação das asserções de teste vêm dos arquivos de fatos; conferi só alguns pontos (`events.ts:120`, `events.test.ts:4`, `fixtures.test.ts:18-20`, `EngineDispatchTests.swift:73-135, 915-960`).
- Não abri o worktree da Issue 15.
- Os tamanhos das opções são estimativas minhas, sem protótipo.

## 9. Errata da auditoria de 2026-12-03

Os itens acima ficam como foram escritos. A auditoria do plano conferiu esta avaliação contra o código e achou o que segue. Linhas citadas valem para `b1b32487`, salvo onde o texto diz outra coisa.

| Item da avaliação | O que a auditoria achou | Evidência |
|---|---|---|
| §3 e §4: números "em `HEAD`" | Todas as medidas e números de linha foram tirados em `41c9dbec`, o fim do intervalo do título, e não no `HEAD` de hoje. Em `41c9dbec` o `process` privado está em `Engine.swift:446`; em `b1b32487` está em `:452`. O diff de `Sources/` contra `79f713de~1` era +1.740/−282 e hoje é +2.512/−471. | `git diff --numstat 79f713de~1 41c9dbec -- Sources`, o mesmo contra `HEAD`, e `grep -n 'func process' Engine.swift` nos dois commits |
| §2, linha Fiação: "9 derivações `with(...)`" | Em `41c9dbec` há 7 chamadas `.with(` em `KokoSpacesApp.swift` (`:34, :50, :56, :59, :60, :90, :113`) e mais uma em `AppDelegate.swift:20`. Hoje são 8 em `KokoSpacesApp.swift` (entrou `.observing`, `:44`), mais a do `AppDelegate`. O 9 não bate em nenhuma contagem. | `git grep -n '\.with(' 41c9dbec -- Sources` e o mesmo em `HEAD` |
| §2, caminho de uma linha: "O core não loga (ADR-0002, lint do ADR-0006)" | A regra existe, mas a base é outra. O ADR-0002 diz que o reducer é puro (sem I/O de arquivo) e SW-14 limita o `KokoCore` a Foundation e CoreGraphics. O ADR-0006 não trata de log, e o lint só proíbe AppKit, SwiftUI, Cocoa, Carbon, ApplicationServices e ServiceManagement, não `os`. Hoje nada em `KokoCore` importa `os`, mas nada o impede. | `docs/adr/0002-workspace-state-pure-reducer.md:11`, `docs/swift.md:42` (SW-14), `scripts/lint.sh:13`, `grep -rln 'import os\|OSLog\|Logger(' Sources/KokoCore` sem resultado |
| §3, largura: "~61 → ~78" pontos de chamada e "antes desses 15 commits" | O intervalo `79f713de~1..41c9dbec` tem 18 commits, 14 deles `feat`/`fix` de Issue; os outros são 3 de docs e 1 de ci. A contagem de arquivos (20 → 21) se reproduz com regex. A de pontos não: refeita, dá 54 → 78 (56 → 80 com outro filtro), então o "~61" é alto. O "19 → 5" de `Logger(subsystem:)` se mantém. | `git rev-list --count 79f713de~1..41c9dbec`, `git log --format=%s` no intervalo, `git grep -E` com a regex de chamada de log nos três commits |
| C3: "o commit 41c9dbec mexeu em 11 arquivos para um tipo de linha" | O commit tem duas linhas novas (a do `unmanaged` e a do id do CoreGraphics trocado, Issue 13) e uma mudança no core (`Eligibility.swift` +82, `EligibilityTests` +73). Dos 15 arquivos, 4 são de `.scratch`; os 11 restantes não são todos peso de formato de linha. O resto de C3 se mantém: a seção "Event log" tinha 22.344 bytes em `41c9dbec` e hoje tem cerca de 27.700. | `git show --stat 41c9dbec`; `docs/spec/persistence-and-recovery.md`, seção `### Event log` |
| §8: "custo em tempo de C7 (leitura do window list, invariantes e diff a cada evento)" | Só os invariantes rodam a cada evento que não é `pointer`. A leitura do window list em `logStacking` é limitada por `state.isLaunched && stacking.shouldRead(after:)`, e roda só em observações que passam esse teste. C7 (§4) diz isso certo; a frase de §8 exagera. | `Engine.swift:581` e `:604-606`; `StackingLines.swift:58` |

O que mudou desde que a avaliação foi escrita. As Issues 13 e 28 da auditoria de log (`41c9dbec`, `7406ae25`) já estavam no intervalo medido. Depois dele entraram a Issue 15 (`e02d61f0`, log de falha de move e foco na camada Accessibility), a Issue 29 (`80cca3ff`, pequenos ajustes de log), a Issue 11 (`f069ca3b`, linhas de `switch` e de recusa de `send`/zona) e a Issue 18 (`b1b32487`, campos novos em `DragLines.drop`, o tap e os hotkeys). Em `Sources/` isso é +788/−205 linhas sobre `41c9dbec`. Os inicializadores que recebem `EventLog` passaram de 8 para 10 (`AccessibilityWorker`, `LiveWindowSystem`) e os parâmetros `= EventLog(.x)` de 9 em 7 tipos para 11 em 9. A Issue 11 foi construída pela metade do jeito que a avaliação recomendou: as recusas vêm de consultas do core (`WorkspaceState+SwitchCheck.swift`, `WorkspaceState+FrontWindowCheck.swift`), mas o desfecho do `switch` ("switched", "re-assert", "focus only", "via preferred") ainda é deduzido dos estados antes e depois em `ActionLines.swift:31-58`. A regra D1 do plano não diz se isso vale; o dono precisa decidir.

Onde o plano arquivado passa da recomendação da avaliação. O §7 pedia O2 agora, O3 só quando a próxima mudança em `process` esbarrasse no emaranhado, e do O4 só a parte barata (`owner(of:)` e `isHidden` como `package`). O plano arquiva o O4 inteiro, nas Issues 02 e 03 (o drop e o portão de observação passam a dizer o ramo que o core tomou), e o O3 na Issue 04, tudo por decisão D1 do dono, que aplica a regra também ao código que já existe. A parte barata do O4 foi descartada nas notas da Issue 02 (opção D), porque a linha continuaria a testar o guard de novo e a faltar o caso `own`. A Issue 01 também tira a linha duplicada do quit (C6), que a avaliação listou como custo mas não pôs em nenhuma recomendação. A auditoria acrescentou a Issue 05, para a regra escrita que a avaliação recomendava em primeiro lugar (O2) e que nenhuma das Issues 01 a 04 entrega.
