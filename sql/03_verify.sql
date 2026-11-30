SELECT DB_NAME() AS CurrentDb;

SELECT COUNT_BIG(*) AS TotalRows, MIN(createdon) AS MinCreated, MAX(createdon) AS MaxCreated
FROM dbo.DataverseAudit;

SELECT FORMAT(createdon, 'yyyy-MM') AS [Month], COUNT_BIG(*) AS Cnt
FROM dbo.DataverseAudit GROUP BY FORMAT(createdon, 'yyyy-MM') ORDER BY [Month];

SELECT * FROM dbo.AuditSyncWatermark;

SELECT COUNT_BIG(*) AS StageRows FROM dbo.DataverseAudit_Stage;   -- expected 0

SELECT COUNT_BIG(*) AS DuplicateAuditIds
FROM (SELECT auditid FROM dbo.DataverseAudit GROUP BY auditid HAVING COUNT(*) > 1) d;  -- expected 0
