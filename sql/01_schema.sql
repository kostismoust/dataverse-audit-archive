/* Dataverse Audit Archive - schema
   Run in the TARGET database (not master). Idempotent. */
SET NOCOUNT ON;
GO

IF OBJECT_ID('dbo.DataverseAudit', 'U') IS NULL
CREATE TABLE dbo.DataverseAudit
(
    auditid            UNIQUEIDENTIFIER NOT NULL CONSTRAINT PK_DataverseAudit PRIMARY KEY CLUSTERED,
    createdon          DATETIME2(3)     NOT NULL,
    operation          INT              NULL,
    operationname      NVARCHAR(50)     NULL,
    action             INT              NULL,
    objectid           UNIQUEIDENTIFIER NULL,
    objecttypecode     NVARCHAR(100)    NULL,
    userid             UNIQUEIDENTIFIER NULL,
    callinguserid      UNIQUEIDENTIFIER NULL,
    transactionid      UNIQUEIDENTIFIER NULL,
    attributemask      NVARCHAR(MAX)    NULL,
    changedata         NVARCHAR(MAX)    NULL,
    useradditionalinfo NVARCHAR(MAX)    NULL,
    displayname        NVARCHAR(400)    NOT NULL,
    insertedon         DATETIME2(3)     NOT NULL CONSTRAINT DF_DataverseAudit_insertedon DEFAULT (SYSUTCDATETIME()),
    updatedon          DATETIME2(3)     NULL
);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_DataverseAudit_createdon' AND object_id=OBJECT_ID('dbo.DataverseAudit'))
    CREATE NONCLUSTERED INDEX IX_DataverseAudit_createdon ON dbo.DataverseAudit (createdon DESC);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_DataverseAudit_object' AND object_id=OBJECT_ID('dbo.DataverseAudit'))
    CREATE NONCLUSTERED INDEX IX_DataverseAudit_object ON dbo.DataverseAudit (objectid, objecttypecode, createdon DESC);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_DataverseAudit_user' AND object_id=OBJECT_ID('dbo.DataverseAudit'))
    CREATE NONCLUSTERED INDEX IX_DataverseAudit_user ON dbo.DataverseAudit (userid, createdon DESC);
GO

/* Staging: GUIDs and createdon as text; conversion happens in the upsert procedure */
IF OBJECT_ID('dbo.DataverseAudit_Stage', 'U') IS NULL
CREATE TABLE dbo.DataverseAudit_Stage
(
    auditid            NVARCHAR(36)  NOT NULL,
    createdon          NVARCHAR(40)  NOT NULL,
    operation          INT           NULL,
    action             INT           NULL,
    objectid           NVARCHAR(36)  NULL,
    objecttypecode     NVARCHAR(100) NULL,
    userid             NVARCHAR(36)  NULL,
    callinguserid      NVARCHAR(36)  NULL,
    transactionid      NVARCHAR(36)  NULL,
    attributemask      NVARCHAR(MAX) NULL,
    changedata         NVARCHAR(MAX) NULL,
    useradditionalinfo NVARCHAR(MAX) NULL
);
GO

IF OBJECT_ID('dbo.AuditSyncWatermark', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.AuditSyncWatermark
    (
        SyncName       NVARCHAR(100) NOT NULL CONSTRAINT PK_AuditSyncWatermark PRIMARY KEY,
        LastCreatedOn  DATETIME2(3)  NOT NULL,
        LastRunOn      DATETIME2(3)  NULL,
        LastRowsMerged INT           NULL
    );
    INSERT INTO dbo.AuditSyncWatermark (SyncName, LastCreatedOn) VALUES (N'DataverseAudit', '2000-01-01');
END
GO

IF OBJECT_ID('dbo.AuditOperationLookup', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.AuditOperationLookup
    (
        operation     INT          NOT NULL CONSTRAINT PK_AuditOperationLookup PRIMARY KEY,
        operationname NVARCHAR(50) NOT NULL
    );
    INSERT INTO dbo.AuditOperationLookup VALUES (1,N'Create'),(2,N'Update'),(3,N'Delete'),(4,N'Access'),(5,N'Upsert');
END
GO

CREATE OR ALTER PROCEDURE dbo.usp_GetAuditWatermark
AS
BEGIN
    SET NOCOUNT ON;
    SELECT DATEADD(MINUTE, -5, LastCreatedOn) AS WatermarkFrom
    FROM dbo.AuditSyncWatermark WHERE SyncName = N'DataverseAudit';
END
GO

CREATE OR ALTER PROCEDURE dbo.usp_MergeDataverseAudit
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @ins INT = 0, @upd INT = 0, @rows INT = 0, @maxCreated DATETIME2(3);

    IF OBJECT_ID('tempdb..#src') IS NOT NULL DROP TABLE #src;
    CREATE TABLE #src
    (
        auditid UNIQUEIDENTIFIER NOT NULL PRIMARY KEY, createdon DATETIME2(3) NOT NULL,
        operation INT NULL, operationname NVARCHAR(50) NULL, action INT NULL,
        objectid UNIQUEIDENTIFIER NULL, objecttypecode NVARCHAR(100) NULL,
        userid UNIQUEIDENTIFIER NULL, callinguserid UNIQUEIDENTIFIER NULL, transactionid UNIQUEIDENTIFIER NULL,
        attributemask NVARCHAR(MAX) NULL, changedata NVARCHAR(MAX) NULL, useradditionalinfo NVARCHAR(MAX) NULL,
        displayname NVARCHAR(400) NOT NULL
    );

    INSERT INTO #src
    SELECT x.auditid, x.createdon, x.operation,
           ISNULL(l.operationname, CONCAT(N'Operation ', x.operation)),
           x.action, x.objectid, x.objecttypecode, x.userid, x.callinguserid, x.transactionid,
           x.attributemask, x.changedata, x.useradditionalinfo,
           LEFT(CONCAT(ISNULL(l.operationname, CONCAT(N'Operation ', x.operation)),
                       N' - ', ISNULL(x.objecttypecode, N'unknown'),
                       N' - ', CONVERT(NVARCHAR(19), x.createdon, 120)), 400)
    FROM
    (
        SELECT TRY_CAST(s.auditid AS UNIQUEIDENTIFIER) AS auditid,
               CAST(TRY_CAST(s.createdon AS DATETIMEOFFSET(3)) AS DATETIME2(3)) AS createdon,
               s.operation, s.action,
               TRY_CAST(s.objectid AS UNIQUEIDENTIFIER) AS objectid, s.objecttypecode,
               TRY_CAST(s.userid AS UNIQUEIDENTIFIER) AS userid,
               TRY_CAST(s.callinguserid AS UNIQUEIDENTIFIER) AS callinguserid,
               TRY_CAST(s.transactionid AS UNIQUEIDENTIFIER) AS transactionid,
               s.attributemask, s.changedata, s.useradditionalinfo,
               ROW_NUMBER() OVER (PARTITION BY TRY_CAST(s.auditid AS UNIQUEIDENTIFIER) ORDER BY s.createdon DESC) AS rn
        FROM dbo.DataverseAudit_Stage s
    ) x
    LEFT JOIN dbo.AuditOperationLookup l ON l.operation = x.operation
    WHERE x.rn = 1 AND x.auditid IS NOT NULL AND x.createdon IS NOT NULL;

    SELECT @maxCreated = MAX(createdon) FROM #src;

    BEGIN TRAN;

    UPDATE t SET
        t.createdon = s.createdon, t.operation = s.operation, t.operationname = s.operationname,
        t.action = s.action, t.objectid = s.objectid, t.objecttypecode = s.objecttypecode,
        t.userid = s.userid, t.callinguserid = s.callinguserid, t.transactionid = s.transactionid,
        t.attributemask = s.attributemask, t.changedata = s.changedata,
        t.useradditionalinfo = s.useradditionalinfo, t.displayname = s.displayname,
        t.updatedon = SYSUTCDATETIME()
    FROM dbo.DataverseAudit t
    JOIN #src s ON s.auditid = t.auditid
    WHERE ISNULL(t.changedata, N'') <> ISNULL(s.changedata, N'')
       OR ISNULL(t.attributemask, N'') <> ISNULL(s.attributemask, N'')
       OR ISNULL(t.useradditionalinfo, N'') <> ISNULL(s.useradditionalinfo, N'')
       OR ISNULL(t.operation, -1) <> ISNULL(s.operation, -1)
       OR ISNULL(t.action, -1) <> ISNULL(s.action, -1);
    SET @upd = @@ROWCOUNT;

    INSERT INTO dbo.DataverseAudit
        (auditid, createdon, operation, operationname, action, objectid, objecttypecode,
         userid, callinguserid, transactionid, attributemask, changedata, useradditionalinfo, displayname)
    SELECT s.auditid, s.createdon, s.operation, s.operationname, s.action, s.objectid, s.objecttypecode,
           s.userid, s.callinguserid, s.transactionid, s.attributemask, s.changedata, s.useradditionalinfo, s.displayname
    FROM #src s
    WHERE NOT EXISTS (SELECT 1 FROM dbo.DataverseAudit t WHERE t.auditid = s.auditid);
    SET @ins = @@ROWCOUNT;

    SET @rows = @ins + @upd;

    IF @maxCreated IS NOT NULL
        UPDATE dbo.AuditSyncWatermark
           SET LastCreatedOn = CASE WHEN @maxCreated > LastCreatedOn THEN @maxCreated ELSE LastCreatedOn END,
               LastRunOn = SYSUTCDATETIME(), LastRowsMerged = @rows
         WHERE SyncName = N'DataverseAudit';

    TRUNCATE TABLE dbo.DataverseAudit_Stage;
    COMMIT;

    DROP TABLE #src;
    SELECT @rows AS RowsMerged, @ins AS RowsInserted, @upd AS RowsUpdated, @maxCreated AS MaxCreatedOn;
END
GO
