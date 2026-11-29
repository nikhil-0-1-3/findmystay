import React, { useState } from 'react';
import { api } from '../api';
import { Badge, Err, Table, useLoad, date } from '../ui.jsx';

export default function Users() {
  const [q, setQ] = useState('');
  const { data, error, reload } = useLoad(() => api.get(`/users?q=${encodeURIComponent(q)}`), [q]);
  const run = (fn) => async () => { try { await fn(); reload(); } catch (e) { alert(e.message); } };
  return (
    <>
      <h1>Users</h1>
      <input className="search" placeholder="Search name or email" value={q} onChange={(e) => setQ(e.target.value)} />
      <Err msg={error} />
      <Table rows={data} cols={[
        { h: 'Name', r: (u) => <><b>{u.name || '—'}</b><div className="muted small">{u.email}</div></> },
        { h: 'Role', r: (u) => u.role || '—' },
        { h: 'City', r: (u) => u.city || '—' },
        { h: 'Joined', r: (u) => date(u.createdAt) },
        { h: 'Status', r: (u) => <><Badge on={u.verified} yes="Verified" no="Unverified" /> {u.disabled && <span className="badge off">Disabled</span>} {u.admin && <span className="badge ok">Admin</span>}</> },
        { h: '', r: (u) => (
          <div className="actions">
            <button onClick={run(() => api.post(`/users/${u.uid}/verify`, { verified: !u.verified }))}>{u.verified ? 'Unverify' : 'Verify'}</button>
            <button onClick={run(() => api.post(`/users/${u.uid}/disable`, { disabled: !u.disabled }))}>{u.disabled ? 'Enable' : 'Disable'}</button>
            <button onClick={() => confirm(`${u.admin ? 'Remove' : 'Grant'} admin rights for ${u.email}?`) && run(() => api.post(`/users/${u.uid}/admin`, { admin: !u.admin }))()}>{u.admin ? 'Remove admin' : 'Make admin'}</button>
            <button className="danger" onClick={() => confirm(`Delete ${u.email} and everything they posted?`) && run(() => api.del(`/users/${u.uid}`))()}>Delete</button>
          </div>) },
      ]} />
    </>
  );
}
