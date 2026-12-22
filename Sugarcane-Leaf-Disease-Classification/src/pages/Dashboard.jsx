import React, { useState, useEffect } from 'react';
import { Sparkles, ShieldCheck, Layers, Cpu, AlertCircle } from 'lucide-react';
import UploadZone from '../components/UploadZone';
import PredictionCard from '../components/PredictionCard';
import ProbabilityBars from '../components/ProbabilityBars';
import GradCAMViewer from '../components/GradCAMViewer';
import PredictionHistory from '../components/PredictionHistory';
import ModelStats from '../components/ModelStats';
import DiseaseClasses from '../components/DiseaseClasses';
import { predictLeaf, getPredictionHistory, getHealth } from '../services/api';

export default function Dashboard({ onStatusUpdate }) {
  const [prediction, setPrediction] = useState(null);
  const [originalPreview, setOriginalPreview] = useState(null);
  const [history, setHistory] = useState([]);
  const [isLoading, setIsLoading] = useState(false);
  const [isHistoryLoading, setIsHistoryLoading] = useState(false);
  const [errorMsg, setErrorMsg] = useState(null);

  const fetchHistory = async () => {
    setIsHistoryLoading(true);
    try {
      const records = await getPredictionHistory(15);
      setHistory(records);
    } catch (err) {
      console.warn('Could not load prediction history:', err);
    } finally {
      setIsHistoryLoading(false);
    }
  };

  useEffect(() => {
    // Initial health check & history load
    getHealth()
      .then((data) => {
        if (onStatusUpdate) onStatusUpdate(data.active_model || 'ResNet50', true);
      })
      .catch(() => {
        if (onStatusUpdate) onStatusUpdate('ResNet50', false);
      });

    fetchHistory();
  }, []);

  const handleAnalyze = async (file, previewUrl) => {
    setIsLoading(true);
    setErrorMsg(null);
    setOriginalPreview(previewUrl);

    try {
      const result = await predictLeaf(file, true);
      setPrediction(result);
      // Refresh history immediately to show the new PostgreSQL record
      fetchHistory();
    } catch (err) {
      setErrorMsg('Unable to analyze this specimen. Please check that the server is online and try another image.');
    } finally {
      setIsLoading(false);
    }
  };

  return (
    <main className="container" style={{ paddingBottom: '48px' }}>
      {/* Hero Section */}
      <section className="hero-section">
        <div className="hero-pill">
          <Sparkles size={14} />
          <span>Sugarcane Disease Intelligence Platform</span>
        </div>
        <h1 className="hero-title">
          Detect Sugarcane Leaf Diseases with <span className="highlight">AI</span>
        </h1>
        <p className="hero-subtitle">
          Upload a sugarcane leaf image and let our deep learning model identify pathological conditions with spatial explainability.
        </p>

        <div className="hero-badges">
          <div className="metric-pill">
            <span className="dot-badge"></span>
            <span>92.80% Test Accuracy</span>
          </div>
          <div className="metric-pill">
            <Layers size={14} color="var(--primary-600)" />
            <span>5 Disease Classes</span>
          </div>
          <div className="metric-pill">
            <ShieldCheck size={14} color="var(--primary-600)" />
            <span>Explainable AI (Grad-CAM)</span>
          </div>
        </div>
      </section>

      {errorMsg && (
        <div className="toast-banner" style={{ maxWidth: '800px', margin: '0 auto 24px' }}>
          <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
            <AlertCircle size={18} />
            <span>{errorMsg}</span>
          </div>
          <button onClick={() => setErrorMsg(null)} style={{ background: 'none', border: 'none', cursor: 'pointer', fontWeight: 'bold' }}>✕</button>
        </div>
      )}

      {/* Main Diagnostic Grid */}
      <section className="dashboard-grid">
        {/* Left Column: Upload */}
        <UploadZone onAnalyze={handleAnalyze} isLoading={isLoading} />

        {/* Right Column: Diagnostic Results */}
        <div className="card-panel">
          <div className="card-title-row">
            <div className="card-title-group">
              <div className="card-icon-wrap">
                <Cpu size={20} />
              </div>
              <div>
                <h2 className="card-h2">Diagnostic Report</h2>
                <p className="card-subtext">Automated neural classification & visual localization</p>
              </div>
            </div>
          </div>

          <PredictionCard prediction={prediction} />
          <ProbabilityBars probabilities={prediction?.probabilities} />
          <GradCAMViewer
            originalImage={originalPreview}
            gradcamBase64={prediction?.gradcam_base64}
          />
        </div>
      </section>

      {/* Model Benchmark Architecture */}
      <ModelStats />

      {/* Agronomic Taxonomy Knowledge Cards */}
      <DiseaseClasses />

      {/* PostgreSQL Prediction History */}
      <PredictionHistory
        history={history}
        onRefresh={fetchHistory}
        isLoading={isHistoryLoading}
      />
    </main>
  );
}
