/* Count all audit rows via paging - READ ONLY. Compare with dbo.DataverseAudit. */
(async () => {
  const TAG = "[AUDIT COUNT]";
  const H = { "Accept": "application/json", "OData-MaxVersion": "4.0", "OData-Version": "4.0" };
  try {
    let url = location.origin + "/api/data/v9.2/audits?$select=auditid,createdon&$orderby=createdon asc";
    let total = 0, min = null, max = null, pages = 0; const ids = new Set();
    while (url) {
      const r = await fetch(url, { headers: H, credentials: "same-origin" });
      if (!r.ok) { console.log(TAG, "FAIL", r.status, (await r.text()).slice(0, 300)); return; }
      const j = await r.json(); const v = j.value || [];
      pages++; total += v.length; v.forEach(x => ids.add(x.auditid));
      if (v.length) { if (!min) min = v[0].createdon; max = v[v.length - 1].createdon; }
      url = j["@odata.nextLink"] || null;
    }
    console.log(TAG, { total, uniqueIds: ids.size, min, max, pages });
  } catch (e) { console.log(TAG, "FAILED:", e); }
})();
