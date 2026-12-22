import React from 'react';
import { Microscope, CheckCircle2, ShieldAlert, Cpu } from 'lucide-react';

const DISEASE_THEMES = {
  'Healthy': 'theme-healthy',
  'Mosaic': 'theme-mosaic',
  'Red Rot': 'theme-redrot',
  'Rust': 'theme-rust',
  'Yellow Disease': 'theme-yellow',
};

export default function PredictionCard({ prediction }) {
  if (!prediction) {
    return (
      <div className="empty-diagnostic-card">
        <div className="empty-icon-bubble">
          <Microscope size={28} />
        </div>
        <h3>No Specimen Analyzed Yet</h3>
        <p>Upload a sugarcane leaf image and click "Analyze Leaf" to view the deep learning diagnosis.</p>
      </div>
    );
  }

  const { predicted_class, confidence, model_name } = prediction;
  const confPct = Math.round(confidence * 100);
  const themeClass = DISEASE_THEMES[predicted_class] || 'theme-healthy';

  return (
    <div>
      <div className={`diagnosis-hero ${themeClass}`}>
        <div>
          <span className="diag-title-label">Primary Diagnosis</span>
          <h3 className="diag-name">{predicted_class}</h3>
          <div style={{ display: 'flex', alignItems: 'center', gap: '6px', marginTop: '6px', fontSize: '0.82rem', color: 'var(--slate-600)' }}>
            <Cpu size={14} />
            <span>Model: {model_name || 'ResNet50 Transfer Learning'}</span>
          </div>
        </div>

        <div className="confidence-score-block">
          <span className="conf-number">{confPct}%</span>
          <span className="conf-label">Confidence</span>
        </div>
      </div>
    </div>
  );
}
