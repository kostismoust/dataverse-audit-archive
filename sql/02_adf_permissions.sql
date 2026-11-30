/* Grant the Data Factory managed identity access. Replace <ADF_NAME>. Run in the target DB. */
IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'<ADF_NAME>')
    CREATE USER [<ADF_NAME>] FROM EXTERNAL PROVIDER;
GO
ALTER ROLE db_datareader ADD MEMBER [<ADF_NAME>];
ALTER ROLE db_datawriter ADD MEMBER [<ADF_NAME>];
GRANT EXECUTE ON dbo.usp_GetAuditWatermark   TO [<ADF_NAME>];
GRANT EXECUTE ON dbo.usp_MergeDataverseAudit TO [<ADF_NAME>];
GRANT ALTER   ON dbo.DataverseAudit_Stage    TO [<ADF_NAME>];
GO

/* Read-only identity for the virtual table connection. Replace <VT_IDENTITY>. */
-- CREATE USER [<VT_IDENTITY>] FROM EXTERNAL PROVIDER;
-- GRANT SELECT ON dbo.DataverseAudit TO [<VT_IDENTITY>];
-- DENY INSERT, UPDATE, DELETE ON dbo.DataverseAudit TO [<VT_IDENTITY>];
