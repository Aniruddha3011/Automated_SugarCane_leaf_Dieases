import React from 'react';
import { BarChart3 } from 'lucide-react';

const CLASS_COLORS = {
  'Healthy': 'var(--disease-healthy)',
  'Mosaic': 'var(--disease-mosaic)',
  'Red Rot': 'var(--disease-redrot)',
  'Rust': 'var(--disease-rust)',
  'Yellow Disease': 'var(--disease-yellow)',
};

export default function ProbabilityBars({ probabilities }) {
  if (!probabilities || Object.keys(probabilities).length === 0) {
    return null;
  }

  return (
    <div style={{ marginTop: '24px' }}>
      <div style={{ display: 'flex', alignItems: 'center', gap: '8px', marginBottom: '14px' }}>
        <BarChart3 size={18} color="var(--primary-700)" />
        <h4 style={{ fontSize: '0.95rem', fontWeight: 700, color: 'var(--slate-800)' }}>
          Class Probability Distribution
        </h4>
      </div>

      <div className="prob-list">
        {Object.entries(probabilities).map(([clsName, probValue]) => {
          const pct = Math.round(probValue * 100);
          const color = CLASS_COLORS[clsName] || 'var(--primary-500)';

          return (
            <div key={clsName} className="prob-row">
              <div className="prob-meta">
                <span>{clsName}</span>
                <span>{(probValue * 100).toFixed(2)}%</span>
              </div>
              <div className="prob-track">
                <div
                  className="prob-bar"
                  style={{
                    width: `${Math.max(pct, 1)}%`,
                    backgroundColor: color,
                  }}
                />
              </div>
            </div>
          );
        })}
      </div>
    </div>
  );
}
