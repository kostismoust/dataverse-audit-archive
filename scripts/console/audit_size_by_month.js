/* Audit volume by month (FetchXML aggregate, splits ranges on limit errors) - READ ONLY. */
(async () => {
  const TAG = "[AUDIT SIZE]";
  const API = location.origin + "/api/data/v9.2/";
  const H = { "Accept": "application/json", "OData-MaxVersion": "4.0", "OData-Version": "4.0" };
  const MAX_Q = 300; let q = 0;
  const get = async (p) => {
    const r = await fetch(API + p, { headers: H, credentials: "same-origin" });
    const t = await r.text(); let j = null; try { j = JSON.parse(t); } catch (e) {}
    return { ok: r.ok, status: r.status, json: j, text: t };
  };
  const err = (r) => (r.json && r.json.error && r.json.error.message) || r.text.slice(0, 300);
  const iso = (d) => d.toISOString().replace(/\.\d{3}Z$/, "Z");
  try {
    const o = await get("audits?$top=1&$select=createdon&$orderby=createdon asc");
    const n = await get("audits?$top=1&$select=createdon&$orderby=createdon desc");
    if (!o.ok || !n.ok) { console.log(TAG, "range FAIL", err(o)); return; }
    const minD = new Date(o.json.value[0].createdon), maxD = new Date(n.json.value[0].createdon);
    const fx = (a, b) => `<fetch aggregate="true"><entity name="audit"><attribute name="auditid" alias="c" aggregate="count" /><filter><condition attribute="createdon" operator="ge" value="${iso(a)}" /><condition attribute="createdon" operator="lt" value="${iso(b)}" /></filter></entity></fetch>`;
    const count = async (a, b) => {
      if (q >= MAX_Q) return { n: 0, partial: true };
      q++;
      const r = await get("audits?fetchXml=" + encodeURIComponent(fx(a, b)));
      if (r.ok) { const v = r.json.value && r.json.value[0]; return { n: v ? Number(v.c) : 0 }; }
      const m = err(r);
      if (/limit|50,?000|maximum/i.test(m) && (b - a) > 3600000) {
        const mid = new Date((a.getTime() + b.getTime()) / 2);
        const x = await count(a, mid), y = await count(mid, b);
        return { n: x.n + y.n, partial: x.partial || y.partial };
      }
      return { error: m };
    };
    const out = []; let total = 0;
    let cur = new Date(Date.UTC(minD.getUTCFullYear(), minD.getUTCMonth(), 1));
    const end = new Date(Date.UTC(maxD.getUTCFullYear(), maxD.getUTCMonth() + 1, 1));
    while (cur < end) {
      const nxt = new Date(Date.UTC(cur.getUTCFullYear(), cur.getUTCMonth() + 1, 1));
      const r = await count(cur, nxt);
      if (r.error) { console.log(TAG, "aggregate FAIL:", r.error); break; }
      out.push({ month: cur.toISOString().slice(0, 7), rows: r.n }); total += r.n; cur = nxt;
    }
    console.table(out);
    console.log(TAG, "TOTAL:", total, "| queries:", q);
  } catch (e) { console.log(TAG, "FAILED:", e); }
})();
