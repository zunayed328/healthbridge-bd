'use client';

import { useCallback, useEffect, useState } from 'react';
import { CheckCircle2, LogOut, RefreshCw, ShieldCheck, XCircle } from 'lucide-react';

const API_BASE = 'http://localhost:8000/api/v1';

const initialStats = {
  total_suspicious_reports: 0,
  confirmed_counterfeits: 0,
  pending_review: 0,
  medicine_catalog_count: 0,
  verified_pharmacies: 0,
  total_pharmacies: 0,
  final_fedavg_accuracy: null,
  final_fedavg_macro_f1: null,
  rounds: null,
  simulated_nodes: 0,
  source: '',
};

const cardStyle = {
  background: '#fff',
  borderRadius: 12,
  padding: 20,
  boxShadow: '0 2px 8px rgba(15, 23, 42, 0.06)',
};

export default function AdminDashboard() {
  const [token, setToken] = useState(null);
  const [authLoading, setAuthLoading] = useState(true);
  const [loginError, setLoginError] = useState('');

  useEffect(() => {
    setToken(sessionStorage.getItem('healthbridge_admin_token'));
    setAuthLoading(false);
  }, []);

  if (authLoading) return <main style={shellStyle}>Loading...</main>;
  if (!token) {
    return <LoginForm onLogin={setToken} error={loginError} setError={setLoginError} />;
  }

  return (
    <Dashboard
      token={token}
      onUnauthorized={() => {
        sessionStorage.removeItem('healthbridge_admin_token');
        setToken(null);
      }}
    />
  );
}

function LoginForm({ onLogin, error, setError }) {
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [loading, setLoading] = useState(false);

  async function login(event) {
    event.preventDefault();
    setLoading(true);
    setError('');
    try {
      const response = await fetch(`${API_BASE}/auth/login`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ email, password }),
      });
      if (!response.ok) throw new Error('Invalid email or password.');
      const data = await response.json();
      // Production should use httpOnly cookies instead of browser storage.
      sessionStorage.setItem('healthbridge_admin_token', data.access_token);
      onLogin(data.access_token);
    } catch (loginError) {
      setError(loginError.message || 'Login failed.');
    } finally {
      setLoading(false);
    }
  }

  return (
    <main style={shellStyle}>
      <form onSubmit={login} style={{ ...cardStyle, maxWidth: 420, margin: '80px auto' }}>
        <h1 style={{ marginTop: 0 }}>HealthBridge BD Admin</h1>
        <p style={{ color: '#64748b' }}>Sign in with an administrator account.</p>
        {error && <div style={errorStyle}>{error}</div>}
        <label style={labelStyle}>Email<input required type="email" value={email} onChange={(event) => setEmail(event.target.value)} style={inputStyle} /></label>
        <label style={labelStyle}>Password<input required type="password" value={password} onChange={(event) => setPassword(event.target.value)} style={inputStyle} /></label>
        <button type="submit" disabled={loading} style={buttonStyle}>{loading ? 'Signing in...' : 'Sign in'}</button>
      </form>
    </main>
  );
}

function Dashboard({ token, onUnauthorized }) {
  const [stats, setStats] = useState(initialStats);
  const [reports, setReports] = useState([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');
  const [actionMessage, setActionMessage] = useState('');

  const authorizedFetch = useCallback(async (path, options = {}) => {
    const response = await fetch(`${API_BASE}${path}`, {
      ...options,
      headers: { ...options.headers, Authorization: `Bearer ${token}` },
    });
    if (response.status === 401) {
      onUnauthorized();
      throw new Error('Your session has expired. Please sign in again.');
    }
    if (response.status === 403) throw new Error('This account is not an admin.');
    if (!response.ok) throw new Error('The admin API returned an error.');
    return response;
  }, [onUnauthorized, token]);

  const fetchData = useCallback(async () => {
    setLoading(true);
    setError('');
    try {
      const [statsResponse, reportsResponse] = await Promise.all([
        authorizedFetch('/admin/stats'),
        authorizedFetch('/admin/suspicious-reports'),
      ]);
      setStats(await statsResponse.json());
      setReports(await reportsResponse.json());
    } catch (fetchError) {
      setError(fetchError.message || 'Backend unavailable.');
    } finally {
      setLoading(false);
    }
  }, [authorizedFetch]);

  useEffect(() => { fetchData(); }, [fetchData]);

  async function updateReport(reportId, action) {
    try {
      await authorizedFetch(`/admin/reports/${reportId}/${action}`, { method: 'POST' });
      setActionMessage(action === 'confirm' ? 'Report confirmed.' : 'Report dismissed.');
      await fetchData();
    } catch (actionError) {
      setError(actionError.message || 'Could not update the report.');
    }
  }

  function logout() {
    sessionStorage.removeItem('healthbridge_admin_token');
    onUnauthorized();
  }

  return (
    <main style={shellStyle}>
      <header style={{ ...cardStyle, display: 'flex', justifyContent: 'space-between', gap: 16, flexWrap: 'wrap', marginBottom: 24 }}>
        <div><h1 style={{ margin: 0, fontSize: 24 }}>🏥 HealthBridge BD</h1><p style={{ color: '#64748b', margin: '6px 0 0' }}>Trust Intelligence Dashboard · Research prototype</p><span style={{ display: 'inline-block', marginTop: 8, padding: '4px 8px', borderRadius: 999, color: '#92400e', background: '#fef3c7', fontSize: 12, fontWeight: 700 }}>Sample data</span></div>
        <div style={{ display: 'flex', gap: 8 }}>
          <button onClick={fetchData} disabled={loading} style={buttonStyle}><RefreshCw size={16} /> Refresh</button>
          <button onClick={logout} style={secondaryButtonStyle}><LogOut size={16} /> Logout</button>
        </div>
      </header>
      {error && <div style={errorStyle}>{error}</div>}
      {actionMessage && <div style={successStyle}>{actionMessage}</div>}

      <section style={gridStyle}>
        <Metric label="Suspicious Reports · Sample data" value={stats.total_suspicious_reports} color="#dc2626" />
        <Metric label="Confirmed Counterfeits · Sample data" value={stats.confirmed_counterfeits} color="#b91c1c" />
        <Metric label="Pending Review · Sample data" value={stats.pending_review} color="#d97706" />
        <Metric label="Medicine Catalog · Sample data" value={stats.medicine_catalog_count} color="#2563eb" />
        <Metric label="Pharmacy status (demo) · Sample data" value={`${stats.verified_pharmacies}/${stats.total_pharmacies}`} color="#059669" />
      </section>

      <section style={{ ...cardStyle, marginBottom: 24 }}>
        <h2 style={{ marginTop: 0 }}>Federated Learning Monitor</h2>
        <p style={{ color: '#64748b' }}>Sample data — Synthetic demo (DS-1, 100 synthetic examples). Not real clinical data. Metrics are NOT real-world model accuracy.</p>
        <div style={{ display: 'flex', gap: 18, flexWrap: 'wrap', alignItems: 'center' }}>
          <ShieldCheck color="#7c3aed" />
          <strong>Sample data · Accuracy: {formatPercent(stats.final_fedavg_accuracy)}</strong>
          <strong>Sample data · Macro F1: {formatPercent(stats.final_fedavg_macro_f1)}</strong>
          <span>Sample data · {stats.rounds ?? '—'} rounds · {stats.simulated_nodes} simulated nodes</span>
        </div>
      </section>

      <section style={cardStyle}>
        <h2 style={{ marginTop: 0 }}>🚨 Suspicious Medicine Reports</h2>
        {reports.length === 0 ? <p style={{ color: '#64748b' }}>{loading ? 'Loading reports...' : 'No reports recorded.'}</p> : (
          <div style={{ overflowX: 'auto' }}><table style={{ width: '100%', borderCollapse: 'collapse' }}>
            <thead><tr>{['Barcode', 'Medicine', 'Reason', 'Location', 'Status', 'Action'].map((heading) => <th key={heading} style={tableHeaderStyle}>{heading}</th>)}</tr></thead>
            <tbody>{reports.map((report) => <tr key={report.id}>
              <td style={tableCellStyle}>{report.barcode}</td><td style={tableCellStyle}>{report.medicine_name || 'Unknown'}</td><td style={tableCellStyle}>{report.report_reason}</td><td style={tableCellStyle}>{report.location_area || 'Not provided'}</td>
              <td style={tableCellStyle}>{report.is_confirmed_suspicious ? 'Confirmed' : report.is_reviewed ? 'Dismissed' : 'Pending'}</td>
              <td style={tableCellStyle}>{!report.is_reviewed && <><button onClick={() => updateReport(report.id, 'confirm')} style={smallButtonStyle}><CheckCircle2 size={14} /> Confirm</button><button onClick={() => updateReport(report.id, 'dismiss')} style={dismissButtonStyle}><XCircle size={14} /> Dismiss</button></>}</td>
            </tr>)}</tbody>
          </table></div>
        )}
      </section>
      <footer style={{ textAlign: 'center', color: '#64748b', padding: 24 }}>Research prototype. Sample data.</footer>
    </main>
  );
}

function Metric({ label, value, color }) {
  return <div style={{ ...cardStyle, borderLeft: `4px solid ${color}` }}><div style={{ color: '#64748b', fontSize: 12, fontWeight: 700 }}>{label}</div><div style={{ color, fontSize: 30, fontWeight: 700, marginTop: 8 }}>{value}</div></div>;
}

function formatPercent(value) { return value == null ? 'Unavailable' : `${Math.round(value * 100)}%`; }

const shellStyle = { maxWidth: 1200, margin: '0 auto', padding: 24 };
const gridStyle = { display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(190px, 1fr))', gap: 16, marginBottom: 24 };
const buttonStyle = { display: 'inline-flex', alignItems: 'center', gap: 8, border: 0, borderRadius: 8, padding: '10px 14px', color: '#fff', background: '#2563eb', cursor: 'pointer', fontWeight: 700 };
const secondaryButtonStyle = { ...buttonStyle, background: '#475569' };
const smallButtonStyle = { ...buttonStyle, padding: '7px 10px', fontSize: 12 };
const dismissButtonStyle = { ...smallButtonStyle, background: '#64748b', marginLeft: 6 };
const inputStyle = { display: 'block', width: '100%', boxSizing: 'border-box', marginTop: 6, padding: 10, border: '1px solid #cbd5e1', borderRadius: 6 };
const labelStyle = { display: 'block', margin: '14px 0', fontWeight: 600 };
const tableHeaderStyle = { textAlign: 'left', padding: '10px 8px', color: '#64748b', fontSize: 12, borderBottom: '1px solid #e2e8f0' };
const tableCellStyle = { padding: '12px 8px', borderBottom: '1px solid #f1f5f9', fontSize: 13 };
const errorStyle = { padding: 12, marginBottom: 16, borderRadius: 8, color: '#991b1b', background: '#fee2e2' };
const successStyle = { padding: 12, marginBottom: 16, borderRadius: 8, color: '#166534', background: '#dcfce7' };
