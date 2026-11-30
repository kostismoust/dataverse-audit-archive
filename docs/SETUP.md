# Setup guide

## 1. Azure SQL Database
- Create a logical server + database (a small tier is enough for incremental loads).
- **Microsoft Entra ID → Set admin**. Entra-only authentication is recommended.
- **Networking**: enable *Allow Azure services and resources to access this server*; add your client IP.
- Connect with SSMS using *Microsoft Entra MFA* and **set Database Name explicitly** (otherwise you land in `master`).
- Run `sql/01_schema.sql`.

## 2. Azure Data Factory
- Create ADF V2 (system-assigned managed identity on).
- Run `sql/02_adf_permissions.sql` with the ADF name.

## 3. Dataverse access
- Register an Entra app; create a client secret and store it in Key Vault.
- In Power Platform admin center: **Application users → New app user** with the app ID and a security role containing `prvReadAuditSummary`. Repeat per environment.

## 4. Linked services, datasets, pipeline
- Import `adf/linkedService`, then `adf/dataset`, then `adf/pipeline`, then `adf/trigger`.
- In ADF Studio the JSON editor does not allow renaming: create the object with the final name first, then paste the JSON.
- Debug, then **Publish all**.

## 5. Verify
- `sql/03_verify.sql` and `scripts/console/audit_count.js` must return the same count.
- Re-run the pipeline: row count must not change except for new audit rows; duplicates must be 0.

## 6. Virtual table
- make.powerapps.com → Solution → **New → Table → Virtual table** → SQL Server connector.
- With an Entra-only server use **Microsoft Entra ID Integrated** authentication.
- Primary key is detected from the SQL PK (`auditid`); choose `displayname` as primary field.
- Add a view sorted by `createdon` desc, a model-driven app and a Read-only security role.
- Use a dedicated identity with `SELECT` only for the connection in production.

## 7. Initial backfill on large environments
- Measure volume with `scripts/console/audit_size_by_month.js`.
- Split the backfill into time windows and consider temporarily scaling up the SQL tier.
- Delete old audit logs from Dataverse only after counts and max `createdon` match, and with approval.
