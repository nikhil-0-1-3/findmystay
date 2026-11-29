import React, { useState } from 'react';
import { api } from '../api';
import { Err } from '../ui.jsx';

const TEMPLATE = `title,type,city,locality,address,rent,deposit,gender,furnishing,amenities,description,contactPhone,lat,lng,photoUrls,single,double,triple
Green Nest PG,PG,Delhi NCR,Mukherjee Nagar,"12 Kingsway Camp",9000,9000,Boys,Furnished,WiFi;AC;Meals,"Clean PG near DU",9876543210,28.7041,77.2025,,12000,9000,7000
City Hostel,Hostel,Bengaluru,Koramangala,"5th Block",7000,5000,Girls,Furnished,WiFi;Laundry,"Safe hostel for working women",9876500000,,,,,7000,5500
`;

export default function ImportCsv() {
  const [csv, setCsv] = useState('');
  const [geocode, setGeocode] = useState(false);
  const [busy, setBusy] = useState(false);
  const [res, setRes] = useState(null);
  const [err, setErr] = useState('');

  const download = () => {
    const a = document.createElement('a');
    a.href = URL.createObjectURL(new Blob([TEMPLATE], { type: 'text/csv' }));
    a.download = 'findmystay-template.csv';
    a.click();
  };
  const run = async () => {
    setBusy(true); setErr(''); setRes(null);
    try { setRes(await api.post(`/properties/import?geocode=${geocode}`, { csv })); } catch (e) { setErr(e.message); }
    setBusy(false);
  };

  return (
    <>
      <h1>Bulk import PG &amp; hostel data</h1>
      <p className="muted">Upload a CSV (max 500 rows). Rows are created as <b>managed</b>, <b>verified</b> and <b>live</b> by default. Amenities and photo URLs are separated with <code>;</code>. Required columns: title, type, city, rent.</p>
      <div className="row">
        <button onClick={download}>⬇ Download template</button>
        <input type="file" accept=".csv,text/csv" onChange={async (e) => e.target.files[0] && setCsv(await e.target.files[0].text())} />
      </div>
      <textarea rows="10" placeholder="…or paste CSV here" value={csv} onChange={(e) => setCsv(e.target.value)} />
      <label className="check"><input type="checkbox" checked={geocode} onChange={(e) => setGeocode(e.target.checked)} />Find coordinates from the address for rows without lat/lng (slow: ~1 second per row)</label>
      <button className="primary" disabled={!csv || busy} onClick={run}>{busy ? 'Importing…' : 'Import'}</button>
      <Err msg={err} />
      {res && (
        <div className="card">
          <b>✅ {res.created} listings created.</b>
          {res.failed.length > 0 && <><p>⚠️ {res.failed.length} rows skipped:</p><ul>{res.failed.map((f) => <li key={f.row}>Row {f.row}: {f.error}</li>)}</ul></>}
        </div>
      )}
    </>
  );
}
