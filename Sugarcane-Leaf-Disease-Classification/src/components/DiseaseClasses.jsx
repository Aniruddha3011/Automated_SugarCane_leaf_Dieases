import React from 'react';
import { BookOpen } from 'lucide-react';

const DISEASES = [
  {
    name: 'Healthy',
    color: 'var(--disease-healthy)',
    desc: 'Vigorous sugarcane foliage free of chlorotic streaks, necrotic lesions, or pustules.',
  },
  {
    name: 'Mosaic',
    color: 'var(--disease-mosaic)',
    desc: 'Viral infection causing distinct chlorotic mottling and contrasting dark/light green patterns.',
  },
  {
    name: 'Red Rot',
    color: 'var(--disease-redrot)',
    desc: 'Fungal disease (Colletotrichum falcatum) causing red midrib lesions with white center spots.',
  },
  {
    name: 'Rust',
    color: 'var(--disease-rust)',
    desc: 'Fungal pathogen producing elongated reddish-brown pustules predominantly on leaf surfaces.',
  },
  {
    name: 'Yellow Disease',
    color: 'var(--disease-yellow)',
    desc: 'Severe midrib and laminar yellowing resulting from phytoplasma or luteovirus transmission.',
  },
];

export default function DiseaseClasses() {
  return (
    <div className="card-panel" style={{ marginTop: '32px' }}>
      <div className="card-title-row">
        <div className="card-title-group">
          <div className="card-icon-wrap">
            <BookOpen size={20} />
          </div>
          <div>
            <h2 className="card-h2">Target Disease Classes</h2>
            <p className="card-subtext">5 distinct agronomic categories recognized by the classification engine</p>
          </div>
        </div>
      </div>

      <div className="disease-cards-grid">
        {DISEASES.map((d) => (
          <div key={d.name} className="disease-info-card">
            <h4>
              <span className="card-badge-dot" style={{ backgroundColor: d.color }} />
              {d.name}
            </h4>
            <p>{d.desc}</p>
          </div>
        ))}
      </div>
    </div>
  );
}
