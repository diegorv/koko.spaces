# Issue 09 discovery

- `WorkspaceState+VariantDefinitions.swift:10` serializes current-configuration variant definitions by workspace number. At line 55, settings adoption can discard omitted variants and rebuild renamed variants. Layout or seat differences at line 95 can affect every known display configuration.
- `Engine+Variants.swift:11` advances the in-memory settings value before the asynchronous field save. Equality on the next event suppresses a retry after a failed write. `Engine+Launch.swift:32` currently supplies the decoded settings directly to relaunch.
- The proposal in `proposal.md` specifies comparison evidence, conflict/legacy rules, recovery copies, workspace-number changes, disconnected configurations, retry opportunities and the quit bound. Move the approved rule to `docs/spec/persistence-and-recovery.md` and reference it in Issue 12.
- Owner approval of the conflict and legacy rules is a separate criterion. This draft records the choices for that approval. The implementation seams and controls belong to Issue 12.
