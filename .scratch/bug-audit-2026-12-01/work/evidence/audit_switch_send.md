# Auditoria de troca, envio, exclusão, foco e Mostrar tudo

Base examinada: `8a893529923ce3ef7d343f73a1893a4cae272249`.

## P1 — Sair deixa uma janela fora da tela mesmo depois de o Koko detectar que ela continua estacionada

**Impacto.** Um aplicativo pode voltar a responder normalmente depois de ignorar uma única restauração. Ainda assim, a saída normal do Koko deixa a janela no ponto de estacionamento e marca o encerramento como limpo. Mostrar tudo também não recupera essa janela. O documento de comportamento registra a limitação em `docs/spec/parking-and-rescue.md:133`. A história 80, em `.scratch/archived/mvp-01-one-display/spec.md:147`, pede que sair traga todas as janelas de volta mesmo se o usuário nunca iniciar o Koko novamente. A issue de hardening 03 implementou o diagnóstico no log. Não localizei ticket aberto para reparar a saída nesse caso.

**Sequência reproduzida.** Começar com uma janela mostrada no workspace 1. Criar um segundo workspace e confirmar a posição onde a janela estacionou. Voltar ao workspace 1 e simular que o aplicativo ignorou a posição solicitada. Entregar uma observação posterior com o frame ainda no ponto de estacionamento e sem movimentação em curso. O detector `windowsLeftAtParkPoint` identifica precisamente essa janela. Pedir para sair.

**Resultado do teste.** Um programa local compilado com o objeto de produção `.build/debug/KokoCore.o` e os fixtures do repositório imprimiu `confirmed window still at park point; quit emitted restores: 0 cleanShutdown: true` e retornou 1. A condição de sucesso exigia uma restauração para o frame inicial. O simulador não moveu janelas reais. Código e binário em `tmp/audit-2026-12-01/switch_repro`. O teste Swift Testing equivalente está em `tmp/audit-2026-12-01/AuditShownAtParkOnQuitTests.swift`.

**Causa.** A troca marca a janela como mostrada antes de o efeito terminar (`Sources/KokoCore/Workspace/WorkspaceState+Switch.swift`, método `assertDesk`). O detector de posição observada existe em `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:777`, mas o Engine só produz um log em `Sources/KokoPlatform/Engine/Engine.swift:216` e `:509`. A saída seta `cleanShutdown` em `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:274` e delega à mesma rotina de Mostrar tudo. Em `Sources/KokoCore/Workspace/WorkspaceState+ShowAll.swift:38`, ela exige visibilidade lógica `.parked` e, por isso, ignora a janela cuja falha já foi vista.

**Correção e aceite.** Reter o último diagnóstico confirmado de posição por janela e vínculo. Ao receber uma solicitação explícita de recuperação ou saída, tentar restaurar também os membros que ainda constarem desse conjunto. Limpar o registro após uma observação válida no destino e quando a janela ou seu vínculo mudar. O encerramento não deve declarar uma recuperação limpa se ainda souber de falhas. Cobrir a falha temporária seguida de recuperação, a restauração que já está em andamento e a restauração que já chegou. Para verificação no Mac consultar `docs/manual-checks.md` (encerramento e logout).

## Achado já rastreado

Quando o CLI troca para um workspace vazio, o Chrome pode reter o teclado numa janela que o Koko estacionou. A issue `.scratch/koko-activation/issues/01-activate-koko-does-not-take-the-keyboard.md` contém a observação do usuário e as duas reproduções pelo CLI. A implementação atual continua chamando `NSApp.activate()` em `Sources/KokoPlatform/WindowSystem/LiveWindowSystem.swift:101`. Não registrei duplicata.

## Cobertura

Lidos os caminhos do redutor de troca, troca de monitores, envio por tecla e por chave, exclusão, destino das janelas excluídas, cancelamento, Mostrar tudo, chegada da ativação e interação com drag e perda de monitor. Cruzei os contratos dos ADRs 0010 e 0014, o glossário, as garantias de estacionamento no encerramento e as issues anteriores. A issue 09 da auditoria anterior já rastreou e implementou a recuperação de cancelamento quando um monitor assume o workspace anterior. Neste escopo, não encontrei reproduções de P0 nem outro P1 inédito.
