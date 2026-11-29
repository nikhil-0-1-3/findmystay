import React, { useEffect, useState } from 'react';
import { onAuthStateChanged, signInWithEmailAndPassword, signOut } from 'firebase/auth';
import { auth } from './firebase';
import Dashboard from './pages/Dashboard.jsx';
import Properties from './pages/Properties.jsx';
import ImportCsv from './pages/ImportCsv.jsx';
import Verifications from './pages/Verifications.jsx';
import Posts from './pages/Posts.jsx';
import Users from './pages/Users.jsx';
import Enquiries from './pages/Enquiries.jsx';
import Reports from './pages/Reports.jsx';
import Visits from './pages/Visits.jsx';

const PAGES = [
  ['dashboard', '📊 Dashboard', Dashboard],
  ['properties', '🏠 Properties', Properties],
  ['import', '📥 Bulk import (CSV)', ImportCsv],
  ['enquiries', '📞 Enquiries', Enquiries],
  ['verifications', '✅ Verifications', Verifications],
  ['posts', '👥 Roommate posts', Posts],
  ['users', '🙍 Users', Users],
  ['reports', '🚩 Reports', Reports],
  ['visits', '📅 Visits', Visits],
];

function Login({ denied }) {
  const [email, setEmail] = useState('');
  const [pass, setPass] = useState('');
  const [err, setErr] = useState('');
  const submit = async (e) => {
    e.preventDefault();
    setErr('');
    try { await signInWithEmailAndPassword(auth, email, pass); } catch (ex) { setErr('Wrong email or password.'); }
  };
  return (
    <div className="login">
      <form onSubmit={submit} className="card">
        <h2>FindMyStay Admin</h2>
        {denied && <div className="error">This account is not an admin. Run backend/scripts/grant-admin.js for it.</div>}
        {err && <div className="error">{err}</div>}
        <input placeholder="Email" type="email" value={email} onChange={(e) => setEmail(e.target.value)} required />
        <input placeholder="Password" type="password" value={pass} onChange={(e) => setPass(e.target.value)} required />
        <button className="primary" type="submit">Sign in</button>
        {denied && <button type="button" className="ghost" onClick={() => signOut(auth)}>Use another account</button>}
      </form>
    </div>
  );
}

export default function App() {
  const [state, setState] = useState({ loading: true, user: null, admin: false });
  const [page, setPage] = useState(() => window.location.hash.slice(1) || 'dashboard');

  useEffect(() => onAuthStateChanged(auth, async (user) => {
    if (!user) return setState({ loading: false, user: null, admin: false });
    const t = await user.getIdTokenResult(true);
    setState({ loading: false, user, admin: t.claims.admin === true });
  }), []);
  useEffect(() => { window.location.hash = page; }, [page]);

  if (state.loading) return <p className="muted center">Loading…</p>;
  if (!state.user || !state.admin) return <Login denied={!!state.user && !state.admin} />;

  const Current = (PAGES.find((p) => p[0] === page) || PAGES[0])[2];
  return (
    <div className="layout">
      <aside>
        <div className="brand">FindMyStay<span>Admin</span></div>
        {PAGES.map(([id, label]) => (
          <button key={id} className={`nav ${page === id ? 'active' : ''}`} onClick={() => setPage(id)}>{label}</button>
        ))}
        <div className="spacer" />
        <div className="muted small">{state.user.email}</div>
        <button className="ghost" onClick={() => signOut(auth)}>Sign out</button>
      </aside>
      <main><Current go={setPage} /></main>
    </div>
  );
}
