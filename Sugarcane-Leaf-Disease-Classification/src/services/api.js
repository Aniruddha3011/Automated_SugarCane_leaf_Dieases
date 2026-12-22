/**
 * CaneVision AI — Centralized API Client
 * Connects directly to the FastAPI backend endpoints.
 */

const API_BASE_URL = import.meta.env.VITE_API_URL || 'http://127.0.0.1:8000';

/**
 * Checks backend health and active model state.
 */
export async function getHealth() {
  try {
    const res = await fetch(`${API_BASE_URL}/health`);
    if (!res.ok) throw new Error(`Health check failed (${res.status})`);
    return await res.json();
  } catch (error) {
    console.error('API Error [getHealth]:', error);
    throw error;
  }
}

/**
 * Sends a sugarcane leaf image for classification & Grad-CAM visual explanation.
 * @param {File} file - Leaf image file (JPG, PNG, WebP)
 * @param {boolean} explain - Whether to compute Grad-CAM heatmap
 */
export async function predictLeaf(file, explain = true) {
  try {
    const formData = new FormData();
    formData.append('file', file);

    const res = await fetch(`${API_BASE_URL}/predict?explain=${explain}`, {
      method: 'POST',
      body: formData,
    });

    if (!res.ok) {
      const errData = await res.json().catch(() => ({}));
      throw new Error(errData.detail || `Prediction failed with status ${res.status}`);
    }

    return await res.json();
  } catch (error) {
    console.error('API Error [predictLeaf]:', error);
    throw error;
  }
}

/**
 * Retrieves recent prediction telemetry from PostgreSQL database.
 * @param {number} limit - Maximum number of recent records
 */
export async function getPredictionHistory(limit = 15) {
  try {
    const res = await fetch(`${API_BASE_URL}/predictions?limit=${limit}`);
    if (!res.ok) throw new Error(`Failed to load history (${res.status})`);
    return await res.json();
  } catch (error) {
    console.error('API Error [getPredictionHistory]:', error);
    throw error;
  }
}
