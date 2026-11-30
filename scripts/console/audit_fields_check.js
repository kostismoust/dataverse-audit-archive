/* Audit fields check - READ ONLY. Run in the browser console of the Dataverse environment (F12). */
(async () => {
  const TAG = "[AUDIT FIELDS CHECK]";
  const H = { "Accept": "application/json", "OData-MaxVersion": "4.0", "OData-Version": "4.0" };
  const get = async (rel) => {
    const r = await fetch(location.origin + "/api/data/v9.2/" + rel, { headers: H, credentials: "same-origin" });
    const t = await r.text(); let j = null; try { j = JSON.parse(t); } catch (e) {}
    return { ok: r.ok, status: r.status, json: j, text: t };
  };
  try {
    const a = await get("audits?$top=1");
    if (!a.ok) { console.log(TAG, "FAIL", a.status, a.text.slice(0, 300)); return; }
    const row = (a.json.value || [])[0];
    if (!row) { console.log(TAG, "No audit rows."); return; }
    const wanted = ["auditid","createdon","operation","action","objecttypecode","_objectid_value",
      "_userid_value","_callinguserid_value","transactionid","attributemask","changedata","useradditionalinfo"];
    console.table(wanted.map(f => ({ field: f, exists: f in row })));
    const sel = await get("audits?$top=1&$select=" + wanted.join(","));
    console.log(TAG, "$select status:", sel.status);
    const o = await get("audits?$top=1&$select=createdon&$orderby=createdon asc");
    const n = await get("audits?$top=1&$select=createdon&$orderby=createdon desc");
    console.log(TAG, "range:", o.json?.value?.[0]?.createdon, "→", n.json?.value?.[0]?.createdon);
    const pg = await get("audits?$select=auditid&$orderby=createdon asc");
    console.log(TAG, "first page rows:", (pg.json?.value || []).length, "| nextLink:", !!pg.json?.["@odata.nextLink"]);
  } catch (e) { console.log(TAG, "FAILED:", e); }
})();
