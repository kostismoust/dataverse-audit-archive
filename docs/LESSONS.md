# Lessons learned

| Symptom | Cause | Fix |
|---|---|---|
| `Login failed` (18456) from SSMS | Account was not Entra admin / not a DB user | Set Entra admin or `CREATE USER ... FROM EXTERNAL PROVIDER` |
| `INSERT permission denied ... database 'master'` | SSMS connected with Database Name `<default>` | Connect to the target DB explicitly; `USE` does not work in Azure SQL |
| ADF test: `Client with IP address ... is not allowed` | SQL firewall | Enable *Allow Azure services and resources* |
| ADF JSON editor: `Rename is not allowed` | JSON `name` differs from object name | Rename in Properties first, then paste |
| Sink: `cannot be converted to type uniqueidentifier` | ADF sends GUIDs as strings | Text columns in staging, `TRY_CAST` in the procedure |
| `Prefer: odata.maxpagesize=5000` ignored on `audits` | Endpoint returns 500 rows/page | Rely on `@odata.nextLink` paging |
| Virtual table `$count` returns `-1` | Not supported | Count in SQL |
| Secret pasted in chat/email | Human error | Rotate immediately, use Key Vault only |
