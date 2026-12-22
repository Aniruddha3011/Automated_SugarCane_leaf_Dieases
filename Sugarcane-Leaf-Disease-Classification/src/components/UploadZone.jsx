import React, { useState, useRef } from 'react';
import { UploadCloud, Image as ImageIcon, X, Sparkles, Loader2 } from 'lucide-react';

export default function UploadZone({ onAnalyze, isLoading }) {
  const [dragActive, setDragActive] = useState(false);
  const [selectedFile, setSelectedFile] = useState(null);
  const [previewUrl, setPreviewUrl] = useState(null);
  const [errorMsg, setErrorMsg] = useState(null);
  const fileInputRef = useRef(null);

  const handleFile = (file) => {
    if (!file) return;

    if (!file.type.startsWith('image/')) {
      setErrorMsg('Please select a valid image file (JPG, PNG, WebP).');
      return;
    }

    // Clear previous error
    setErrorMsg(null);
    setSelectedFile(file);

    const reader = new FileReader();
    reader.onload = (e) => {
      setPreviewUrl(e.target.result);
    };
    reader.readAsDataURL(file);
  };

  const handleDrag = (e) => {
    e.preventDefault();
    e.stopPropagation();
    if (e.type === 'dragenter' || e.type === 'dragover') {
      setDragActive(true);
    } else if (e.type === 'dragleave') {
      setDragActive(false);
    }
  };

  const handleDrop = (e) => {
    e.preventDefault();
    e.stopPropagation();
    setDragActive(false);
    if (e.dataTransfer.files && e.dataTransfer.files[0]) {
      handleFile(e.dataTransfer.files[0]);
    }
  };

  const handleClear = (e) => {
    e.stopPropagation();
    setSelectedFile(null);
    setPreviewUrl(null);
    setErrorMsg(null);
    if (fileInputRef.current) {
      fileInputRef.current.value = '';
    }
  };

  const handleSubmit = () => {
    if (selectedFile && !isLoading) {
      onAnalyze(selectedFile, previewUrl);
    }
  };

  return (
    <div className="card-panel" id="dashboard">
      <div className="card-title-row">
        <div className="card-title-group">
          <div className="card-icon-wrap">
            <UploadCloud size={20} />
          </div>
          <div>
            <h2 className="card-h2">Upload Leaf Specimen</h2>
            <p className="card-subtext">Provide a clear sugarcane leaf photo for neural diagnosis</p>
          </div>
        </div>
      </div>

      {errorMsg && (
        <div className="toast-banner">
          <span>{errorMsg}</span>
          <button onClick={() => setErrorMsg(null)} style={{ background: 'none', border: 'none', cursor: 'pointer' }}>✕</button>
        </div>
      )}

      <div
        className={`drop-container ${dragActive ? 'active-drag' : ''}`}
        onDragEnter={handleDrag}
        onDragLeave={handleDrag}
        onDragOver={handleDrag}
        onDrop={handleDrop}
        onClick={() => !previewUrl && fileInputRef.current?.click()}
      >
        <input
          ref={fileInputRef}
          type="file"
          accept="image/jpeg,image/png,image/webp,image/jpg"
          className="drop-input"
          onChange={(e) => e.target.files && handleFile(e.target.files[0])}
        />

        {previewUrl ? (
          <div className="preview-wrap" onClick={(e) => e.stopPropagation()}>
            <img src={previewUrl} alt="Leaf Preview" className="preview-img" />
            <button
              type="button"
              className="btn-remove-preview"
              onClick={handleClear}
              title="Remove image"
            >
              <X size={16} />
            </button>
          </div>
        ) : (
          <div>
            <div className="upload-icon-circle">
              <ImageIcon size={28} />
            </div>
            <p className="upload-lead">Drop your sugarcane leaf image here</p>
            <p className="upload-sub">
              or <span className="browse-text">browse from your computer</span>
            </p>
            <span className="upload-hint">Supports JPEG, PNG, WebP • Auto-normalized to 224×224</span>
          </div>
        )}
      </div>

      <div className="upload-controls">
        <button
          type="button"
          className="btn-cta"
          disabled={!selectedFile || isLoading}
          onClick={handleSubmit}
        >
          {isLoading ? (
            <>
              <Loader2 size={20} className="spinner-icon" />
              <span>Analyzing Specimen...</span>
            </>
          ) : (
            <>
              <Sparkles size={18} />
              <span>Analyze Leaf</span>
            </>
          )}
        </button>
      </div>
    </div>
  );
}
