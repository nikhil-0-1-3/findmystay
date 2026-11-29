import React from 'react';
import { api } from '../api';
import { Badge, Err, Table, useLoad, date } from '../ui.jsx';

const PATH = { property: 'properties', post: 'posts' };

export default function Reports() {
  const { data, error, reload } = useLoad(() => api.get('/reports'));
  const run = (fn) => async () => { try { await fn(); reload(); } catch (e) { alert(e.message); } };
  const removeTarget = (r) => {
    if (!confirm(`Remove this reported ${r.type}?`)) return;
    return run(async () => {
      if (r.type === 'user') await api.post(`/users/${r.targetId}/disable`, { disabled: true });
      else await api.del(`/${PATH[r.type]}/${r.targetId}`);
      await api.patch(`/reports/${r.id}`, { status: 'resolved' });
    })();
  };
  return (
    <>
      <h1>Reports</h1>
      <p className="muted">Users flag listings, roommate posts and people from the app. “Remove” deletes the listing/post or disables the user.</p>
      <Err msg={error} />
      <Table rows={data} cols={[
        { h: 'When', r: (r) => date(r.at) },
        { h: 'Type', r: (r) => r.type },
        { h: 'Target ID', r: (r) => <code>{r.targetId}</code> },
        { h: 'Reason', r: (r) => r.reason },
        { h: 'Status', r: (r) => <Badge on={r.status === 'resolved'} yes="Resolved" no="Open" /> },
        { h: '', r: (r) => (
          <div className="actions">
            <button onClick={run(() => api.patch(`/reports/${r.id}`, { status: r.status === 'resolved' ? 'open' : 'resolved' }))}>{r.status === 'resolved' ? 'Reopen' : 'Resolve'}</button>
            <button className="danger" onClick={() => removeTarget(r)}>{r.type === 'user' ? 'Disable user' : 'Remove'}</button>
          </div>) },
      ]} />
    </>
  );
}
