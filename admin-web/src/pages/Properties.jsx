import React, { useState } from 'react';
import { api, CITIES, TYPES } from '../api';
import { Badge, Err, Modal, Table, Thumb, useLoad } from '../ui.jsx';

const AMENITIES = ['WiFi', 'AC', 'Meals', 'Laundry', 'Parking', 'Power Backup'];
const blank = { title: '', type: 'PG', city: 'Delhi NCR', locality: '', address: '', description: '', rent: '', deposit: '', gender: 'Any', furnishing: 'Furnished', amenities: [], photos: [], single: '', double: '', triple: '', contactPhone: '', lat: '', lng: '', managed: true, verified: true, active: true, ownerId: '' };

function Form({ initial, onClose, onSaved }) {
  const [f, setF] = useState(initial ? { ...blank, ...initial, single: initial.rooms?.['Single Sharing'] ?? '', double: initial.rooms?.['Double Sharing'] ?? '', triple: initial.rooms?.['Triple Sharing'] ?? '', ownerId: initial.ownerId === 'managed' ? '' : initial.ownerId } : blank);
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState('');
  const set = (k) => (e) => setF({ ...f, [k]: e.target.type === 'checkbox' ? e.target.checked : e.target.value });

  const addPhotos = async (files) => {
    setBusy(true); setErr('');
    try {
      const urls = [];
      for (const file of files) urls.push((await api.upload(file)).url);
      setF((x) => ({ ...x, photos: [...x.photos, ...urls] }));
    } catch (e) { setErr(e.message); }
    setBusy(false);
  };
  const geocode = async () => {
    setErr('');
    try { const r = await api.get(`/geocode?q=${encodeURIComponent(`${f.address}, ${f.locality}, ${f.city}`)}`); setF({ ...f, lat: r.lat, lng: r.lng }); }
    catch (e) { setErr(e.message); }
  };
  const save = async (e) => {
    e.preventDefault(); setBusy(true); setErr('');
    try {
      const body = { ...f, ownerId: f.ownerId || undefined };
      if (initial) await api.put(`/properties/${initial.id}`, body); else await api.post('/properties', body);
      onSaved();
    } catch (ex) { setErr(ex.message); }
    setBusy(false);
  };

  return (
    <Modal title={initial ? 'Edit property' : 'Add property'} onClose={onClose}>
      <form onSubmit={save} className="form">
        <Err msg={err} />
        <div className="row">
          <label>Type<select value={f.type} onChange={set('type')}>{TYPES.map((t) => <option key={t}>{t}</option>)}</select></label>
          <label>City<select value={f.city} onChange={set('city')}>{CITIES.map((c) => <option key={c}>{c}</option>)}</select></label>
        </div>
        <label>Title<input value={f.title} onChange={set('title')} required /></label>
        <div className="row">
          <label>Locality<input value={f.locality} onChange={set('locality')} /></label>
          <label>Contact phone<input value={f.contactPhone} onChange={set('contactPhone')} placeholder="10-digit" /></label>
        </div>
        <label>Address<input value={f.address} onChange={set('address')} /></label>
        <div className="row">
          <label>Latitude<input value={f.lat} onChange={set('lat')} /></label>
          <label>Longitude<input value={f.lng} onChange={set('lng')} /></label>
          <button type="button" className="ghost" onClick={geocode}>📍 Find from address</button>
        </div>
        <div className="row">
          <label>Rent / month (₹)<input type="number" value={f.rent} onChange={set('rent')} required /></label>
          <label>Deposit (₹)<input type="number" value={f.deposit} onChange={set('deposit')} /></label>
        </div>
        <div className="row">
          <label>Single sharing ₹<input type="number" value={f.single} onChange={set('single')} /></label>
          <label>Double sharing ₹<input type="number" value={f.double} onChange={set('double')} /></label>
          <label>Triple sharing ₹<input type="number" value={f.triple} onChange={set('triple')} /></label>
        </div>
        <div className="row">
          <label>For<select value={f.gender} onChange={set('gender')}>{['Any', 'Boys', 'Girls'].map((t) => <option key={t}>{t}</option>)}</select></label>
          <label>Furnishing<select value={f.furnishing} onChange={set('furnishing')}>{['Furnished', 'Semi', 'Unfurnished'].map((t) => <option key={t}>{t}</option>)}</select></label>
        </div>
        <div className="checks">
          {AMENITIES.map((a) => (
            <label key={a} className="check"><input type="checkbox" checked={f.amenities.includes(a)} onChange={(e) => setF({ ...f, amenities: e.target.checked ? [...f.amenities, a] : f.amenities.filter((x) => x !== a) })} />{a}</label>
          ))}
        </div>
        <label>Description<textarea rows="3" value={f.description} onChange={set('description')} /></label>
        <div>
          <div className="photos">
            {f.photos.map((u, i) => (
              <div key={u} className="photo"><img src={u} alt="" /><button type="button" onClick={() => setF({ ...f, photos: f.photos.filter((_, j) => j !== i) })}>✕</button></div>
            ))}
          </div>
          <input type="file" accept="image/*" multiple disabled={busy} onChange={(e) => addPhotos([...e.target.files])} />
        </div>
        <label>Assign to a registered owner (user UID, optional — enables in-app chat &amp; visits)<input value={f.ownerId} onChange={set('ownerId')} /></label>
        <div className="checks">
          <label className="check"><input type="checkbox" checked={f.managed} onChange={set('managed')} />Managed by FindMyStay (users call / send enquiries)</label>
          <label className="check"><input type="checkbox" checked={f.verified} onChange={set('verified')} />Verified</label>
          <label className="check"><input type="checkbox" checked={f.active} onChange={set('active')} />Live in the app</label>
        </div>
        <button className="primary" disabled={busy}>{busy ? 'Working…' : 'Save'}</button>
      </form>
    </Modal>
  );
}

export default function Properties() {
  const [filters, setFilters] = useState({ type: '', city: '', q: '' });
  const qs = new URLSearchParams(Object.entries(filters).filter(([, v]) => v)).toString();
  const { data, error, reload } = useLoad(() => api.get(`/properties?${qs}`), [qs]);
  const [editing, setEditing] = useState(null); // null | 'new' | property
  const run = (fn) => async () => { try { await fn(); reload(); } catch (e) { alert(e.message); } };

  return (
    <>
      <div className="head"><h1>Properties</h1><button className="primary" onClick={() => setEditing('new')}>+ Add property</button></div>
      <div className="filters">
        <select value={filters.type} onChange={(e) => setFilters({ ...filters, type: e.target.value })}><option value="">All types</option>{TYPES.map((t) => <option key={t}>{t}</option>)}</select>
        <select value={filters.city} onChange={(e) => setFilters({ ...filters, city: e.target.value })}><option value="">All cities</option>{CITIES.map((c) => <option key={c}>{c}</option>)}</select>
        <input placeholder="Search title / locality" value={filters.q} onChange={(e) => setFilters({ ...filters, q: e.target.value })} />
      </div>
      <Err msg={error} />
      <Table rows={data} cols={[
        { h: '', r: (p) => <Thumb src={p.photos?.[0]} /> },
        { h: 'Title', r: (p) => <><b>{p.title}</b><div className="muted small">{p.locality}</div></> },
        { h: 'Type', r: (p) => p.type },
        { h: 'City', r: (p) => p.city },
        { h: 'Rent', r: (p) => `₹${p.rent}` },
        { h: 'Source', r: (p) => <><Badge on={p.managed} yes="Managed" no="User" /> <Badge on={p.verified} yes="Verified" no="Unverified" /> <Badge on={p.active} yes="Live" no="Hidden" /></> },
        { h: '', r: (p) => (
          <div className="actions">
            <button onClick={() => setEditing(p)}>Edit</button>
            <button onClick={run(() => api.patch(`/properties/${p.id}`, { active: !p.active }))}>{p.active ? 'Hide' : 'Show'}</button>
            <button onClick={run(() => api.patch(`/properties/${p.id}`, { verified: !p.verified }))}>{p.verified ? 'Unverify' : 'Verify'}</button>
            <button className="danger" onClick={() => confirm(`Delete "${p.title}"?`) && run(() => api.del(`/properties/${p.id}`))()}>Delete</button>
          </div>) },
      ]} />
      {editing && <Form initial={editing === 'new' ? null : editing} onClose={() => setEditing(null)} onSaved={() => { setEditing(null); reload(); }} />}
    </>
  );
}
