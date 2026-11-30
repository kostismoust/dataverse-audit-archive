# Security

- No secrets are stored in this repository. Linked services reference **Azure Key Vault**.
- SQL server uses **Microsoft Entra-only authentication**; ADF connects with **managed identity**.
- The virtual table connection should use a dedicated identity with `SELECT` only on `dbo.DataverseAudit`.
- Grant the Dataverse application user only `prvReadAuditSummary` (plus minimum read privileges).
- Enable GitHub secret scanning and push protection.
- If a secret is ever exposed, rotate it immediately in Entra ID.
