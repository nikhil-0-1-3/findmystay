import React from 'react';
import { api } from '../api';
import { Badge, Err, Table, Thumb, useLoad, date } from '../ui.jsx';

export default function Posts() {
  const { data, error, reload } = useLoad(() => api.get('/posts'));
  const run = (fn) => async () => { try { await fn(); reload(); } catch (e) { alert(e.message); } };
  return (
    <>
      <h1>Roommate posts</h1>
      <Err msg={error} />
      <Table rows={data} cols={[
        { h: '', r: (p) => <Thumb src={[...(p.roomPhotos || []), ...(p.selfPhotos || [])][0]} /> },
        { h: 'Post', r: (p) => <><b>{p.title}</b><div className="muted small">{p.locality}, {p.city}</div></> },
        { h: 'Kind', r: (p) => (p.kind === 'have_room' ? 'Has a room' : 'Needs a room') },
        { h: 'Rent / budget', r: (p) => `₹${p.rent}` },
        { h: 'By', r: (p) => p.ownerName },
        { h: 'Posted', r: (p) => date(p.createdAt) },
        { h: 'Status', r: (p) => <Badge on={p.active} yes="Live" no="Hidden" /> },
        { h: '', r: (p) => (
          <div className="actions">
            <button onClick={run(() => api.patch(`/posts/${p.id}`, { active: !p.active }))}>{p.active ? 'Hide' : 'Show'}</button>
            <button className="danger" onClick={() => confirm('Delete this post?') && run(() => api.del(`/posts/${p.id}`))()}>Delete</button>
          </div>) },
      ]} />
    </>
  );
}
