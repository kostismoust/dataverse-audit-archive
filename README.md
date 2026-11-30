# Dataverse Audit Archive → Azure SQL → Virtual Table

Archive Microsoft Dataverse / Dynamics 365 **audit logs** to **Azure SQL Database** with **Azure Data Factory**, and surface them back inside the CRM through a read-only **Dataverse virtual table**.

> Sanitized reference implementation. All tenant IDs, app IDs, server names, environment URLs and data have been replaced with placeholders.

## Why

- Audit logs consume Dataverse **log capacity** and grow with usage.
- The `audit` table is **not exposed through the TDS (SQL) endpoint**, so reporting on audit history is limited.
- Azure Synapse Link exports the audit table only through Delta Lake profiles (deprecated for new customers), so a custom, supported path was needed.

## Architecture

```
Dataverse Web API (/audits)
        │  REST + service principal (OAuth), paging via @odata.nextLink
        ▼
Azure Data Factory  ── Lookup watermark ─► Copy to staging ─► Stored procedure (upsert)
        │  managed identity
        ▼
Azure SQL Database  (dbo.DataverseAudit, Entra-only authentication)
        │  SQL Server virtual connector provider
        ▼
Dataverse virtual table (read-only) + view + model-driven app + Read-only security role
```

## Key design decisions

| Decision | Reason |
|---|---|
| REST connector on the Web API | Audit is not available via TDS; REST + `@odata.nextLink` paging is reliable |
| Watermark on `createdon` with 5-min overlap | Incremental loads; overlap is safe because the upsert is idempotent |
| Staging columns as text, conversion in SQL | ADF sink could not convert string GUIDs/ISO dates to `uniqueidentifier`/`datetime2` |
| Temp table + UPDATE/INSERT instead of `MERGE` | Simpler and easier to troubleshoot |
| Entra-only SQL server, ADF managed identity | No SQL passwords anywhere |
| `displayname` computed column in SQL | Meaningful primary name for the virtual table |

## Repository layout

```
sql/                 Database objects (run in order)
adf/                 Data Factory JSON (linked services, datasets, pipeline, trigger)
scripts/console/     Browser-console checks against the Dataverse Web API (read-only unless APPLY=true)
docs/                Setup guide and lessons learned
```

## Quick start

1. Create Azure SQL DB (Entra admin set, *Allow Azure services* enabled).
2. Run `sql/01_schema.sql`, then `sql/02_adf_permissions.sql` (replace `<ADF_NAME>`).
3. Register an Entra app; create an **Application user** in Dataverse with a role containing `prvReadAuditSummary`.
4. Store the client secret in **Azure Key Vault**.
5. Import the `adf/` JSON in this order: linked services → datasets → pipeline → trigger. Replace placeholders.
6. Debug the pipeline, verify with `sql/03_verify.sql` and `scripts/console/audit_count.js`.
7. Create the virtual table (SQL Server connector, Entra authentication) over `dbo.DataverseAudit`.

Full walkthrough: [docs/SETUP.md](docs/SETUP.md) · Lessons learned: [docs/LESSONS.md](docs/LESSONS.md)

## Results (test environment)

- Source vs archive row count matched exactly; 0 duplicates after re-runs.
- Incremental hourly runs complete in under a minute.

## Limitations

- Virtual table does not support `$count` (grid shows `5000+`).
- Native *Audit History* tab does not show archived data; use a view/subgrid filtered on `objectid`.
- Large initial backfills should be split into time windows (see roadmap).
- Old/new values per attribute (`RetrieveAuditDetails`) are not exported; `changedata` is.

## Roadmap

- Parameterized `from/to` backfill pipeline with ForEach over monthly windows.
- Optional Azure Function for `RetrieveAuditDetails`.
- Subgrid per record filtered on `objectid`.

## Security

Never commit secrets. See [SECURITY.md](SECURITY.md).

## License

MIT
