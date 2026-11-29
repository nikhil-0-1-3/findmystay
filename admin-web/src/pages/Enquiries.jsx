import React from 'react';
import { api } from '../api';
import { Err, Table, useLoad, date } from '../ui.jsx';

export default function Enquiries() {
  const { data, error, reload } = useLoad(() => api.get('/enquiries'));
  const set = async (id, status) => { try { await api.patch(`/enquiries/${id}`, { status }); reload(); } catch (e) { alert(e.message); } };
  return (
    <>
      <h1>Enquiries</h1>
      <p className="muted">Leads on PG / hostel listings managed by FindMyStay. Call the person and update the status.</p>
      <Err msg={error} />
      <Table rows={data} cols={[
        { h: 'When', r: (e) => date(e.at) },
        { h: 'Listing', r: (e) => <b>{e.propertyTitle}</b> },
        { h: 'Person', r: (e) => <>{e.userName}<div><a href={`tel:${e.phone}`}>{e.phone}</a></div></> },
        { h: 'Message', r: (e) => e.message },
        { h: 'Status', r: (e) => (
          <select value={e.status} onChange={(ev) => set(e.id, ev.target.value)}>
            {['new', 'contacted', 'closed'].map((s) => <option key={s}>{s}</option>)}
          </select>) },
      ]} />
    </>
  );
}
