import React from 'react';
import { History, RefreshCw, Database } from 'lucide-react';

const TAG_CLASSES = {
  'Healthy': 'tag-healthy',
  'Mosaic': 'tag-mosaic',
  'Red Rot': 'tag-redrot',
  'Rust': 'tag-rust',
  'Yellow Disease': 'tag-yellow',
};

export default function PredictionHistory({ history = [], onRefresh, isLoading }) {
  return (
    <div className="card-panel history-panel" id="history">
      <div className="card-title-row">
        <div className="card-title-group">
          <div className="card-icon-wrap">
            <Database size={20} />
          </div>
          <div>
            <h2 className="card-h2">PostgreSQL Telemetry & History</h2>
            <p className="card-subtext">Recent diagnosis records stored persistently in the database</p>
          </div>
        </div>

        <button
          type="button"
          onClick={onRefresh}
          disabled={isLoading}
          style={{
            display: 'inline-flex',
            alignItems: 'center',
            gap: '6px',
            background: 'var(--slate-100)',
            border: '1px solid var(--slate-200)',
            padding: '8px 14px',
            borderRadius: '8px',
            fontSize: '0.82rem',
            fontWeight: 600,
            cursor: 'pointer',
            color: 'var(--slate-700)',
            transition: 'background 0.2s',
          }}
        >
          <RefreshCw size={14} className={isLoading ? 'spinner-icon' : ''} />
          <span>Refresh</span>
        </button>
      </div>

      <div className="table-container">
        <table className="data-table">
          <thead>
            <tr>
              <th>Record ID</th>
              <th>Specimen</th>
              <th>Diagnosis</th>
              <th>Confidence</th>
              <th>Architecture</th>
              <th>Timestamp</th>
            </tr>
          </thead>
          <tbody>
            {history.length === 0 ? (
              <tr>
                <td colSpan="6" style={{ textAlign: 'center', padding: '36px', color: 'var(--slate-400)' }}>
                  No predictions recorded yet
                </td>
              </tr>
            ) : (
              history.map((record) => {
                const tagClass = TAG_CLASSES[record.predicted_class] || 'tag-healthy';
                const dateStr = new Date(record.created_at).toLocaleString();

                return (
                  <tr key={record.id}>
                    <td>
                      <strong>#{record.id}</strong>
                    </td>
                    <td title={record.image_name} style={{ maxWidth: '180px', overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap' }}>
                      {record.image_name}
                    </td>
                    <td>
                      <span className={`disease-tag ${tagClass}`}>
                        {record.predicted_class}
                      </span>
                    </td>
                    <td>
                      <strong>{(record.confidence * 100).toFixed(1)}%</strong>
                    </td>
                    <td style={{ fontSize: '0.82rem', color: 'var(--slate-500)' }}>
                      {record.model_name}
                    </td>
                    <td style={{ fontSize: '0.8rem', color: 'var(--slate-400)' }}>
                      {dateStr}
                    </td>
                  </tr>
                );
              })
            )}
          </tbody>
        </table>
      </div>
    </div>
  );
}
