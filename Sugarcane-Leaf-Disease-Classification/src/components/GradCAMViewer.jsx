import React from 'react';
import { Eye, HelpCircle } from 'lucide-react';

export default function GradCAMViewer({ originalImage, gradcamBase64 }) {
  if (!gradcamBase64) return null;

  return (
    <div className="gradcam-container">
      <div className="gradcam-header">
        <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
          <Eye size={18} color="var(--primary-700)" />
          <h4 style={{ fontSize: '0.95rem', fontWeight: 700, color: 'var(--slate-800)' }}>
            Grad-CAM Visual Saliency
          </h4>
        </div>
        <span
          style={{
            background: 'var(--primary-50)',
            color: 'var(--primary-800)',
            border: '1px solid var(--primary-100)',
            padding: '2px 10px',
            borderRadius: '20px',
            fontSize: '0.72rem',
            fontWeight: 700,
            textTransform: 'uppercase',
          }}
        >
          Model Explainability
        </span>
      </div>

      <div className="gradcam-grid">
        <div className="gradcam-card">
          <span>Input Specimen</span>
          <img src={originalImage} alt="Original Specimen" />
        </div>
        <div className="gradcam-card">
          <span>AI Attention Heatmap</span>
          <img src={gradcamBase64} alt="Grad-CAM Saliency Overlay" />
        </div>
      </div>

      <p className="gradcam-disclaimer">
        Highlighted regions indicate spatial leaf areas that contributed most strongly to the model's prediction.
      </p>
    </div>
  );
}
