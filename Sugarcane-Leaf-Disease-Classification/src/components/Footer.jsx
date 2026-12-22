import React from 'react';
import { Leaf } from 'lucide-react';

export default function Footer() {
  return (
    <footer className="app-footer">
      <div className="container footer-content">
        <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
          <Leaf size={16} color="var(--primary-600)" />
          <span style={{ fontWeight: 700, color: 'var(--slate-800)' }}>CaneVision AI</span>
          <span>• Sugarcane Disease Intelligence Platform</span>
        </div>
        <div>
          <span>Powered by ResNet50 • Explainable AI • PostgreSQL Telemetry</span>
        </div>
      </div>
    </footer>
  );
}
