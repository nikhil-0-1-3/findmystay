import React, { useEffect, useState } from 'react';

/** Loads data from an async function and exposes reload(). */
export function useLoad(fn, deps = []) {
  const [data, setData] = useState(null);
  const [error, setError] = useState('');
  const load = () => { setError(''); fn().then(setData).catch((e) => setError(e.message)); };
  useEffect(load, deps); // eslint-disable-line
  return { data, error, reload: load };
}

export function Table({ cols, rows, empty = 'Nothing here yet.' }) {
  if (!rows) return <p className="muted">Loading…</p>;
  if (!rows.length) return <p className="muted">{empty}</p>;
  return (
    <div className="table-wrap">
      <table>
        <thead><tr>{cols.map((c) => <th key={c.h}>{c.h}</th>)}</tr></thead>
        <tbody>{rows.map((r, i) => <tr key={r.id || r.uid || i}>{cols.map((c) => <td key={c.h}>{c.r(r)}</td>)}</tr>)}</tbody>
      </table>
    </div>
  );
}

export const Badge = ({ on, yes, no }) => <span className={`badge ${on ? 'ok' : 'off'}`}>{on ? yes : no}</span>;
export const Thumb = ({ src }) => src ? <img className="thumb" src={src} alt="" /> : <div className="thumb empty" />;
export const Err = ({ msg }) => msg ? <div className="error">{msg}</div> : null;

export function Modal({ title, onClose, children }) {
  return (
    <div className="overlay" onClick={onClose}>
      <div className="modal" onClick={(e) => e.stopPropagation()}>
        <div className="modal-head"><h3>{title}</h3><button className="ghost" onClick={onClose}>✕</button></div>
        {children}
      </div>
    </div>
  );
}

export const date = (v) => (v ? new Date(v).toLocaleString() : '—');
