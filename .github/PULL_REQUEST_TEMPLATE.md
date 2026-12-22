## Type

Mark one:

- [ ] `fix`
- [ ] `feat`
- [ ] `refactor`
- [ ] `chore`
- [ ] `docs`
- [ ] `test`
- [ ] `ci`
- [ ] `contract`

## Summary



- 

## Related issue



Closes #

## Scope

What this PR touches:

- [ ] QGIS plugin (Python / UI)
- [ ] dbmodel (SQL / patches)
- [ ] i18n
- [ ] CI / workflows
- [ ] docs
- [ ] contracts (JSON schemas / client-facing surfaces)

## Release lines

- [ ] Labelled `backport release/X.Y` for each line that needs it, or `no-backport`
- [ ] SQL is in the pending patch folder of each of those lines

## Test plan

- [ ] Manual check in QGIS (describe steps if non-obvious)
- [ ] pgTAP / DB tests updated or green (if dbmodel touched)
- [ ] Lint / CI green on this PR
- [ ] Screenshots attached (if UI changed)



## Breaking / contract

- [ ] N/A
- [ ] Client-facing surface changes (function/view/column shape)

If not N/A, follow the [contract-change issue template](./ISSUE_TEMPLATE/4-contract-change.md) and [dbmodel/MAINTENANCE.md](../dbmodel/MAINTENANCE.md):

- [ ] Linked contract / epic issue
- [ ] Expand/migrate steps documented or done
- [ ] Downgrade / deprecation handled if required