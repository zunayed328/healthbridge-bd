'use client';

import { useCallback, useEffect, useState } from 'react';
import { AlertTriangle, CheckCircle2, RefreshCw, ShieldCheck } from 'lucide-react';

const API_BASE = 'http://localhost:8000/api/v1';

const initialStats = {
  total_scans_estimated: 0,
  total_suspicious_reports: 0,
  confirmed_counterfeits: 0,
  verified_pharmacies: 0,
  federated_nodes_online: 0,
  global_model_accuracy: 0,
};

const cardStyle = {
  background: '#fff',
  borderRadius: 12,
  padding: 20,
  boxShadow: '0 2px 8px rgba(15, 23, 42, 0.06)',
};

export default function AdminDashboard() {
  const [stats, setStats] = useState(initialStats);
  const [reports, setReports] = useState([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');
  const [actionMessage, setActionMessage] = useState('');

  const fetchData = useCallback(async () => {
    setLoading(true);
    setError('');
    try {
      const [statsResponse, reportsResponse] = await Promise.all([
        fetch(`${API_BASE}/admin/stats`),
        fetch(`${API_BASE}/admin/suspicious-reports`),
      ]);
      if (!statsResponse.ok || !reportsResponse.ok) {
        throw new Error('The admin API returned an error.');
      }
      setStats(await statsResponse.json());
      setReports(await reportsResponse.json());
    } catch (fetchError) {
      setError(fetchError.message || 'Backend unavailable.');
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    fetchData();
  }, [fetchData]);

  async function confirmReport(reportId) {
    try {
      const response = await fetch(`${API_BASE}/admin/reports/${reportId}/confirm`, {
        method: 'POST',
      });
      if (!response.ok) throw new Error('Could not confirm the report.');
      setActionMessage('Report confirmed as suspicious.');
      await fetchData();
    } catch (actionError) {
      setError(actionError.message || 'Could not update the report.');
    }
  }

  return (
    <main style={{ maxWidth: 1200, margin: '0 auto', padding: 24 }}>
      <header style={{ ...cardStyle, display: 'flex', justifyContent: 'space-between', gap: 16, flexWrap: 'wrap', marginBottom: 24 }}>
        <div>
          <h1 style={{ margin: 0, fontSize: 24 }}>🏥 HealthBridge BD</h1>
          <p style={{ color: '#64748b', margin: '6px 0 0' }}>
            Trust Intelligence Dashboard · Admin / DGDA sandbox prototype
          </p>
        </div>
        <button onClick={fetchData} disabled={loading} style={buttonStyle}>
          <RefreshCw size={16} /> {loading ? 'Refreshing...' : 'Refresh Data'}
        </button>
      </header>

      {error && <div style={errorStyle}>{error}</div>}
      {actionMessage && <div style={successStyle}>{actionMessage}</div>}

      <section style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(190px, 1fr))', gap: 16, marginBottom: 24 }}>
        <Metric label="Total Medicine Scans" value={stats.total_scans_estimated} color="#2563eb" />
        <Metric label="Risk Alerts" value={stats.total_suspicious_reports} color="#dc2626" />
        <Metric label="Verified Pharmacies" value={stats.verified_pharmacies} color="#059669" />
        <Metric label="Federated Nodes" value={`${stats.federated_nodes_online}/3`} color="#7c3aed" />
      </section>

      <section style={{ ...cardStyle, marginBottom: 24 }}>
        <h2 style={{ marginTop: 0 }}>Federated Learning Monitor</h2>
        <div style={{ display: 'flex', gap: 16, flexWrap: 'wrap', alignItems: 'center' }}>
          <ShieldCheck color="#7c3aed" />
          <strong>{Math.round(stats.global_model_accuracy * 100)}% FedAvg accuracy</strong>
          <span style={{ color: '#64748b' }}>3 simulated institutional nodes online</span>
        </div>
      </section>

      <section style={cardStyle}>
        <h2 style={{ marginTop: 0 }}>🚨 Suspicious Medicine Reports</h2>
        {reports.length === 0 ? (
          <p style={{ color: '#64748b' }}>{loading ? 'Loading reports...' : 'No reports recorded.'}</p>
        ) : (
          <div style={{ overflowX: 'auto' }}>
            <table style={{ width: '100%', borderCollapse: 'collapse' }}>
              <thead>
                <tr>
                  {['Barcode', 'Medicine', 'Reason', 'Location', 'Status', 'Action'].map((heading) => (
                    <th key={heading} style={tableHeaderStyle}>{heading}</th>
                  ))}
                </tr>
              </thead>
              <tbody>
                {reports.map((report) => (
                  <tr key={report.id}>
                    <td style={tableCellStyle}>{report.barcode}</td>
                    <td style={tableCellStyle}>{report.medicine_name || 'Unknown'}</td>
                    <td style={tableCellStyle}>{report.report_reason}</td>
                    <td style={tableCellStyle}>{report.location_area || 'Not provided'}</td>
                    <td style={tableCellStyle}>
                      {report.is_confirmed_suspicious ? 'Confirmed' : report.is_reviewed ? 'Reviewed' : 'Pending'}
                    </td>
                    <td style={tableCellStyle}>
                      {!report.is_confirmed_suspicious && (
                        <button onClick={() => confirmReport(report.id)} style={smallButtonStyle}>
                          <CheckCircle2 size={14} /> Confirm
                        </button>
                      )}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </section>
    </main>
  );
}

function Metric({ label, value, color }) {
  return (
    <div style={{ ...cardStyle, borderLeft: `4px solid ${color}` }}>
      <div style={{ color: '#64748b', fontSize: 12, fontWeight: 700 }}>{label}</div>
      <div style={{ color, fontSize: 30, fontWeight: 700, marginTop: 8 }}>{value}</div>
    </div>
  );
}

const buttonStyle = {
  display: 'inline-flex',
  alignItems: 'center',
  gap: 8,
  border: 0,
  borderRadius: 8,
  padding: '10px 14px',
  color: '#fff',
  background: '#2563eb',
  cursor: 'pointer',
  fontWeight: 700,
};

const smallButtonStyle = { ...buttonStyle, padding: '7px 10px', fontSize: 12 };
const tableHeaderStyle = { textAlign: 'left', padding: '10px 8px', color: '#64748b', fontSize: 12, borderBottom: '1px solid #e2e8f0' };
const tableCellStyle = { padding: '12px 8px', borderBottom: '1px solid #f1f5f9', fontSize: 13 };
const errorStyle = { padding: 12, marginBottom: 16, borderRadius: 8, color: '#991b1b', background: '#fee2e2' };
const successStyle = { padding: 12, marginBottom: 16, borderRadius: 8, color: '#166534', background: '#dcfce7' };
