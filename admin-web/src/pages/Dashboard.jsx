import React from 'react';
import { api } from '../api';
import { Err, useLoad } from '../ui.jsx';

export default function Dashboard({ go }) {
  const { data: s, error } = useLoad(() => api.get('/stats'));
  const cards = s && [
    ['Users', s.users, 'users'], ['All listings', s.props, 'properties'], ['PG', s.pg, 'properties'], ['Hostels', s.hostel, 'properties'],
    ['Flats', s.flat, 'properties'], ['Rooms', s.room, 'properties'], ['Verified listings', s.verified, 'properties'],
    ['Roommate posts', s.posts, 'posts'], ['New enquiries', s.newEnq, 'enquiries'], ['Pending verifications', s.pendingVer, 'verifications'],
    ['Open reports', s.openReports, 'reports'], ['Visits', s.visits, 'visits'],
  ];
  return (
    <>
      <h1>Dashboard</h1>
      <Err msg={error} />
      {!s && !error && <p className="muted">Loading…</p>}
      <div className="grid">
        {cards?.map(([l, v, to]) => (
          <button key={l} className="stat" onClick={() => go(to)}><div className="num">{v}</div><div>{l}</div></button>
        ))}
      </div>
    </>
  );
}
