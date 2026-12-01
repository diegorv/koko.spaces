# Auditoria do modelo e dos identificadores

Em `8a893529`, nenhuma falha P0/P1 adicional foi demonstrada em operações normais. Testei a persistência durante as sequências e acrescentei chamadas periódicas para salvar e aplicar arranjos.

## Sequências executadas

O executável `invariants/check` executou 100 sementes, com 300 eventos gerados por semente e conferência dos 13 invariantes a cada passo. Acrescentou 4.300 chamadas de salvar arranjo e 2.700 de aplicar arranjo. Terminou com código 0 e nenhum registro em `invariants/results.txt`. Os eventos gerados incluem relançamento, reinicialização, troca de monitor, perda e recuperação de janelas, troca de workspace e renumeração. As asserções avaliam consistência interna. Um resultado correto sobre posição, foco ou intenção do usuário precisa de um oráculo separado.

## P2. Um contador obsoleto pode substituir a associação de outra janela

**Pré-condição:** arquivo de runtime danificado ou editado. O redutor normalmente incrementa o contador a cada alocação e a escrita atômica mantém membros e contadores no mesmo arquivo. Não foi identificado um fluxo normal que gere esse descompasso.

**Reprodução isolada:** a partir de um workspace válido com uma janela, altere apenas o contador de próximo membro para o ID já usado. Faça encode/decode do arquivo, relance com a mesma janela e observe uma janela recém-aberta do mesmo app. Antes dessa observação o verificador relata zero violações. Depois dela existem 2 janelas rastreadas e 1 membro. A primeira janela ficou sem workspace. No controle com os bytes originais ficam 2 janelas e 2 membros. A execução de `invariants/validation/check` encerrou com status 1 ao verificar essa perda.

**Causa:** `WorkspaceState.swift:243` aceita os contadores com a mesma validação de tipos dos registros válidos. `IDCounters.swift:17` entrega o valor carregado e o incrementa. `WorkspaceState+Membership.swift:66` cria o novo membro e a atribuição na linha 67 substitui o registro que já possuía aquele ID. `RuntimeStateCodec.swift:94` devolve os registros sem conferir a relação entre os contadores e os IDs.

**Correção sugerida:** ao ler o runtime, validar ou reparar os contadores antes da primeira alocação, considerando membros atuais, waiting places e IDs ainda referenciados pelos arranjos salvos. Cobrir o caso acima com a janela antiga e a nova mantendo identidade, dono e placement e garantir que um estado válido continue idêntico. O ticket 04 da auditoria de 30/11 trata de números de workspace duplicados, que são distintos dos IDs de membros. Esta descoberta não alcança a gravidade pedida para novos tickets.

**Limites:** os testes usam o módulo KokoCore local no build Debug e dados de fixture. Nenhuma ação foi aplicada a uma sessão macOS real. O caso de overflow de um contador obtido de arquivo danificado também depende de dados que o uso normal não produz em escala realista, portanto não originou um ticket.
