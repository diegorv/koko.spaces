# Persistência de Settings e espelho de variantes

Commit 8a893529923ce3ef7d343f73a1893a4cae272249. Auditei a leitura e a migração de preferências, a seleção dos campos para gravação, o encadeamento de gravações, os comandos de templates, o startup e o encerramento do Engine, a conciliação entre arquivos, os ajustes de aparência e a precedência das edições manuais. Os dois testes de regressão exercitam código de produção, com objetos reais do build, e só usam diretórios temporários.

## P1. A troca de números de dois workspaces pode aplicar uma edição de variante ao workspace errado e apagar o layout de um monitor desconectado

1. Manter dois workspaces com as mesmas definições de variantes na configuração de monitores em uso. O padrão de dois workspaces novos basta. O segundo tinha também uma disposição específica para quando o monitor externo estava conectado.
2. Renomear a variante de #1 para “Temporary”. A gravação do espelho em settings.json falha e state.json recebe a alteração. Dar ao workspace 2 o número 1 enquanto a gravação está pendente. A nova tentativa também falha. No workspace que mudou para #2, devolver à variante o nome “Variant 1”. As definições voltam a coincidir com o arquivo antigo, mas os donos dos números foram trocados.
3. Encerrar o Engine normalmente, **só então** editar o nome da variante #1 em settings.json e reiniciar. Foram injetadas duas falhas na gravação das preferências antes do encerramento. A tabela de definições em settings.json nunca foi substituída. A edição do número cuja identidade ficou ambígua entrou no segundo workspace. Seu layout da configuração com monitor externo desapareceu de state.json. Há cópias de recuperação. O usuário precisa recuperá-las manualmente.

Saída do teste isolado MirrorPendingOwnerIsolation.swift:

    settings mirror attempts failed: 2

    original owner (now #2): Variant 1, other owner (now #1): Layout for original workspace
    unplugged monitor layout in state.json before restart: present, after restart: absent

O processo terminou com código 1. O caso segue a recomendação de editar o JSON com o app encerrado e a regra de ambiguidade de identidade após falha de escrita. Usou o Engine com arquivos e codecs de produção, os dublês de janela/display/scheduler dos testes do repositório e quit normal. Não usa Accessibility real.

Causa: Sources/KokoPlatform/Engine/Engine+RuntimeState.swift:85-91 atualiza a base do espelho comparando apenas definitions. Se os donos por número trocaram com definições iguais, marca o novo mapeamento como já confirmado sem ter provado isso em settings.json. Em Sources/KokoCore/RuntimeState/VariantMirror.swift:35, a conciliação interpreta os donos como coincidentes. Sources/KokoCore/Workspace/WorkspaceState+VariantDefinitions.swift:73-88 reconstrói a variante renomeada no workspace errado só para a configuração de telas atual. Em comparação, Tests/KokoPlatformTests/VariantMirrorRecoveryTests.swift:184 usa definições diferentes e falha injetada. O comportamento esperado no conflito de identidade está em docs/spec/persistence-and-recovery.md, seção “Recovering a variant mirror after an interrupted write”.

Correção e aceite: considere owners na confirmação do espelho. Preserve o mapeamento original até haver prova dos números gravados. Uma edição ambígua já existente em settings.json não deve ser sobrescrita por uma publicação que leve apenas a nova identidade. Ao reiniciar, sinalize a ambiguidade e preserve os layouts dos dois workspaces em todas as configurações, com uma cópia da edição para conciliação. Verifique ainda que renumerar sem edição e aplicar uma edição sem renumerar mantêm os comportamentos usuais.

E2E: quick, koko-01

## P1. Uma gravação de aparência apaga todos os perfis válidos quando uma regra de outro perfil tem um erro de tipo

1. Criar dois perfis, Studio e Home, com regras e preferência de display, e manter Studio ativo.
2. Com o programa aberto, editar o JSON de Home, digitando uuids de uma regra como string em vez de array. A sintaxe do arquivo segue válida e o objeto de Studio permanece íntegro.
3. Alterar só a largura da borda em Settings. O resultado no disco é uma lista vazia de perfis, a chave activeProfile desaparece, e não há cópia .bad. O workspace ao vivo ainda usa o modelo que leu no lançamento, podendo disfarçar a perda até reiniciar. Os registros de saved arrangements em state.json não foram demonstrados perdidos.

Saída reproduzida usando LiveSettingsFile.load, LiveSettingsFile.save e SettingsCodec reais em SettingsFieldIsolation.swift:

    profiles before: 2, after border change: 0; active profile: absent; backup: false

O processo terminou com código 1. Sources/KokoCore/Settings/UserSettings+Codable.swift:45-50 dá uma lista vazia ao modelo e limpa o perfil ativo quando uma regra invalida a decodificação do array. Sources/KokoPlatform/Settings/LiveSettingsFile.swift:99-113 carrega esse modelo parcial para gravar outro campo e reserializa tudo. UserSettings+Codable.swift:125-126 grava a lista vazia e exclui a chave da seleção. O contrato em docs/spec/persistence-and-recovery.md:161 preserva mudanças manuais em campos alheios à gravação. Usar um valor temporário no modelo para exibir o app quando o campo é inválido não requer apagar a configuração original dos demais perfis.

Correção e aceite: ao gravar aparência/templates, conservar a representação original dos campos profiles/activeProfile que não foram editados, incluindo o perfil válido, a seleção e o valor que o usuário ainda precisa corrigir. Uma gravação explícita dos perfis deve continuar funcionando. Verificar que corrigir a única regra e relançar restaura os dois perfis sem precisar de backup.

## Escopo e deduplicação

A auditoria anterior de 30/11 já tratava o perfil ativo apagado no startup, o conflito de combinação e a recuperação de números duplicados. O caso dos dois donos com espelhos iguais difere de audit-hardening-12 e de seus testes de falha de escrita, que usam definições diferentes entre os números. O caso das preferências usa o gravador do aplicativo e independe do problema de symlink do harness E2E. Não há P0 comprovado. Trate a substituição de um arquivo inteiro indecodificável, a queda de chaves desconhecidas e o fallback de hotkeys conforme a documentação explícita atual, fora desses achados. A auditoria não executou E2E no desktop.

Para recompilar as reproduções após um build debug do pacote com o backend Xcode nesta máquina, a partir da raiz em zsh:

    out=.build/out/Products/Debug
    map=.build/out/Intermediates.noindex/GeneratedModuleMaps/CKokoPrivate.modulemap
    report=tmp/audit-2026-12-01
    flags=(-swift-version 6 -enable-upcoming-feature NonisolatedNonsendingByDefault -parse-as-library -package-name koko_spaces_github -target arm64-apple-macosx26.0 -I "$out" -Xcc "-fmodule-map-file=$map")
    swiftc "${flags[@]}" "$report/SettingsFieldIsolation.swift" "$out"/{KokoCore,KokoPlatform,CKokoPrivate}.o -o "$report/settings-field-isolation"
    "$report/settings-field-isolation"
    swiftc "${flags[@]}" "$report/MirrorOwnerIsolation.swift" Tests/KokoPlatformTests/Support/{FakeDisplayProvider,FakeWindowSystem,FakeHUD,FakeScheduler,FakeTrustSource,FakeNativeTilingDetector,OwnerDisplays}.swift "$out"/{KokoCore,KokoPlatform,CKokoPrivate}.o -o "$report/mirror-owner-isolation"
    "$report/mirror-owner-isolation"
    swiftc "${flags[@]}" "$report/MirrorPendingOwnerIsolation.swift" Tests/KokoPlatformTests/Support/{FakeDisplayProvider,FakeWindowSystem,FakeHUD,FakeScheduler,FakeTrustSource,FakeNativeTilingDetector,OwnerDisplays}.swift "$out"/{KokoCore,KokoPlatform,CKokoPrivate}.o -o "$report/mirror-pending-owner-isolation"
    "$report/mirror-pending-owner-isolation"
