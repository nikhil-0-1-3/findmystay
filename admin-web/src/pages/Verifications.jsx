import React from 'react';
import { api } from '../api';
import { Err, Table, useLoad, date } from '../ui.jsx';

export default function Verifications() {
  const { data, error, reload } = useLoad(() => api.get('/verifications'));
  const decide = async (id, approve) => { try { await api.post(`/verifications/${id}`, { approve }); reload(); } catch (e) { alert(e.message); } };
  return (
    <>
      <h1>Verification requests</h1>
      <p className="muted">Flat / room owners ask for the Verified badge from the app. Check the listing in Properties first.</p>
      <Err msg={error} />
      <Table rows={data} empty="No pending requests." cols={[
        { h: 'Listing', r: (r) => <b>{r.title}</b> },
        { h: 'Property ID', r: (r) => <code>{r.id}</code> },
        { h: 'Requested', r: (r) => date(r.at) },
        { h: '', r: (r) => <div className="actions"><button className="primary" onClick={() => decide(r.id, true)}>Approve</button><button className="danger" onClick={() => decide(r.id, false)}>Reject</button></div> },
      ]} />
    </>
  );
}
