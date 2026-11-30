-- Latest 100 audit rows
SELECT TOP 100 createdon, operationname, objecttypecode, objectid, userid, displayname
FROM dbo.DataverseAudit ORDER BY createdon DESC;

-- Full history of one record
DECLARE @id UNIQUEIDENTIFIER = '<RECORD_GUID>';
SELECT createdon, operationname, userid, changedata
FROM dbo.DataverseAudit WHERE objectid = @id ORDER BY createdon DESC;

-- Activity by table and operation
SELECT objecttypecode, operationname, COUNT_BIG(*) AS Cnt
FROM dbo.DataverseAudit GROUP BY objecttypecode, operationname ORDER BY Cnt DESC;
