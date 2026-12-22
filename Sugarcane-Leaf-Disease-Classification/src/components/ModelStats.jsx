import React from 'react';
import { Award, Zap, GitCompare, ShieldCheck } from 'lucide-react';

export default function ModelStats() {
  return (
    <div className="card-panel" id="model-info" style={{ marginTop: '32px' }}>
      <div className="card-title-row">
        <div className="card-title-group">
          <div className="card-icon-wrap">
            <Award size={20} />
          </div>
          <div>
            <h2 className="card-h2">Model Architecture & Benchmark Metrics</h2>
            <p className="card-subtext">ResNet50 was selected after comparison against the custom CNN baseline</p>
          </div>
        </div>
      </div>

      <div className="stats-grid">
        <div className="stat-box">
          <span className="stat-value">92.80%</span>
          <span className="stat-label">Test Accuracy</span>
        </div>
        <div className="stat-box">
          <span className="stat-value">92.85%</span>
          <span className="stat-label">Weighted F1-Score</span>
        </div>
        <div className="stat-box">
          <span className="stat-value">92.63%</span>
          <span className="stat-label">Macro F1-Score</span>
        </div>
        <div className="stat-box">
          <span className="stat-value">5</span>
          <span className="stat-label">Disease Classes</span>
        </div>
      </div>

      <div className="comparison-banner">
        <div>
          <span className="comp-badge">Benchmark Selection</span>
          <h3 style={{ fontFamily: 'var(--font-heading)', fontSize: '1.25rem', fontWeight: 700 }}>
            Two-Stage Transfer Learning Outperforms Baseline
          </h3>
          <p style={{ fontSize: '0.85rem', color: 'var(--slate-300)', marginTop: '4px', maxWidth: '520px' }}>
            Fine-tuning ResNet50 deep layers resulted in strong performance across all 5 classes, substantially improving subtle lesion detection.
          </p>
        </div>

        <div className="comp-bars">
          <div className="comp-item">
            <span className="num">87.90%</span>
            <span className="name">Custom CNN</span>
          </div>
          <span style={{ fontSize: '1.2rem', color: 'var(--slate-400)' }}>→</span>
          <div className="comp-item">
            <span className="num" style={{ color: 'var(--primary-400)' }}>92.80%</span>
            <span className="name">ResNet50</span>
          </div>
          <div className="comp-delta">
            +4.90% Gain
          </div>
        </div>
      </div>
    </div>
  );
}
