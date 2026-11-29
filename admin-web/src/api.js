import { auth } from './firebase';

const BASE = import.meta.env.VITE_API_URL || 'http://localhost:8080';

async function req(path, { method = 'GET', body } = {}) {
  const token = await auth.currentUser.getIdToken();
  const isForm = body instanceof FormData;
  const res = await fetch(`${BASE}/api${path}`, {
    method,
    headers: { Authorization: `Bearer ${token}`, ...(body && !isForm ? { 'Content-Type': 'application/json' } : {}) },
    body: body ? (isForm ? body : JSON.stringify(body)) : undefined,
  });
  const json = await res.json().catch(() => ({}));
  if (!res.ok) throw new Error(json.error || res.statusText);
  return json;
}

export const api = {
  get: (p) => req(p),
  post: (p, body) => req(p, { method: 'POST', body }),
  put: (p, body) => req(p, { method: 'PUT', body }),
  patch: (p, body) => req(p, { method: 'PATCH', body }),
  del: (p) => req(p, { method: 'DELETE' }),
  upload: (file) => { const f = new FormData(); f.append('file', file); return req('/upload', { method: 'POST', body: f }); },
};

export const CITIES = ['Delhi NCR', 'Mumbai', 'Bengaluru', 'Pune', 'Hyderabad', 'Chennai', 'Kolkata', 'Jaipur'];
export const TYPES = ['PG', 'Hostel', 'Flat', 'Room'];
