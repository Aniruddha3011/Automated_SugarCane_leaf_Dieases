import React from 'react';
import { Leaf, Activity } from 'lucide-react';

export default function Navbar({ activeModel = 'ResNet50', isOnline = true }) {
  return (
    <header className="navbar">
      <div className="container nav-content">
        <a href="#" className="nav-brand">
          <div className="brand-leaf-icon">
            <Leaf size={22} strokeWidth={2.4} />
          </div>
          <div>
            <div className="brand-title">
              CaneVision <span>AI</span>
            </div>
          </div>
        </a>

        <nav className="nav-links">
          <a href="#dashboard" className="nav-link">Dashboard</a>
          <a href="#model-info" className="nav-link">Model Architecture</a>
          <a href="#history" className="nav-link">History</a>
        </nav>

        <div className="status-indicator">
          <span className="pulse-dot"></span>
          <span>{isOnline ? 'AI Model Online' : 'Connecting...'}</span>
        </div>
      </div>
    </header>
  );
}
