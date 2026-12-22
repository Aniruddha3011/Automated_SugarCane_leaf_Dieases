// Frontend Interactive Controller for Sugarcane Leaf Disease AI

document.addEventListener('DOMContentLoaded', () => {
    // DOM Elements
    const dropZone = document.getElementById('drop-zone');
    const fileInput = document.getElementById('file-input');
    const dropPrompt = document.getElementById('drop-zone-prompt');
    const previewContainer = document.getElementById('preview-container');
    const imagePreview = document.getElementById('image-preview');
    const btnClear = document.getElementById('btn-clear');
    const btnPredict = document.getElementById('btn-predict');
    const toggleGradcam = document.getElementById('toggle-gradcam');
    const predictSpinner = document.getElementById('predict-spinner');
    const btnText = btnPredict.querySelector('.btn-text');

    const resultsEmpty = document.getElementById('results-empty');
    const resultsContent = document.getElementById('results-content');
    const diagnosisName = document.getElementById('diagnosis-name');
    const confVal = document.getElementById('conf-val');
    const probBarsContainer = document.getElementById('prob-bars');
    const gradcamSection = document.getElementById('gradcam-section');
    const camOrigImg = document.getElementById('cam-orig-img');
    const camOverlayImg = document.getElementById('cam-overlay-img');

    const activeModelBadge = document.getElementById('active-model-badge');
    const historyTableBody = document.getElementById('history-table-body');
    const btnRefreshHistory = document.getElementById('btn-refresh-history');

    let selectedFile = null;

    // Color mappings for classes
    const classColors = {
        'Healthy': '#10b981',
        'Mosaic': '#a855f7',
        'Red Rot': '#ef4444',
        'Rust': '#f97316',
        'Yellow Disease': '#eab308'
    };

    // 1. Check System Health & Active Model
    async function checkHealth() {
        try {
            const res = await fetch('/health');
            if (res.ok) {
                const data = await res.json();
                activeModelBadge.textContent = `Model: ${data.active_model}`;
            } else {
                activeModelBadge.textContent = 'Model: CustomCNN';
            }
        } catch (e) {
            activeModelBadge.textContent = 'Model: Active';
        }
    }

    // 2. File Upload & Drag-and-Drop Handlers
    ['dragenter', 'dragover'].forEach(eventName => {
        dropZone.addEventListener(eventName, (e) => {
            e.preventDefault();
            e.stopPropagation();
            dropZone.classList.add('dragover');
        });
    });

    ['dragleave', 'drop'].forEach(eventName => {
        dropZone.addEventListener(eventName, (e) => {
            e.preventDefault();
            e.stopPropagation();
            dropZone.classList.remove('dragover');
        });
    });

    dropZone.addEventListener('drop', (e) => {
        const files = e.dataTransfer.files;
        if (files.length > 0) {
            handleFileSelection(files[0]);
        }
    });

    fileInput.addEventListener('change', (e) => {
        if (e.target.files.length > 0) {
            handleFileSelection(e.target.files[0]);
        }
    });

    function handleFileSelection(file) {
        if (!file.type.startsWith('image/')) {
            alert('Please upload a valid image file (JPG, PNG, WebP).');
            return;
        }

        selectedFile = file;
        const reader = new FileReader();
        reader.onload = (e) => {
            imagePreview.src = e.target.result;
            dropPrompt.classList.add('hidden');
            previewContainer.classList.remove('hidden');
            btnPredict.disabled = false;
        };
        reader.readAsDataURL(file);
    }

    btnClear.addEventListener('click', (e) => {
        e.stopPropagation();
        selectedFile = null;
        fileInput.value = '';
        imagePreview.src = '';
        dropPrompt.classList.remove('hidden');
        previewContainer.classList.add('hidden');
        btnPredict.disabled = true;
    });

    // 3. Prediction Submission
    btnPredict.addEventListener('click', async () => {
        if (!selectedFile) return;

        btnPredict.disabled = true;
        predictSpinner.classList.remove('hidden');
        btnText.textContent = 'Analyzing Specimen...';

        const formData = new FormData();
        formData.append('file', selectedFile);
        const explain = toggleGradcam.checked;

        try {
            const url = `/predict?explain=${explain}`;
            const res = await fetch(url, {
                method: 'POST',
                body: formData
            });

            if (!res.ok) {
                const errData = await res.json();
                throw new Error(errData.detail || 'Prediction failed.');
            }

            const data = await res.json();
            renderResults(data);
            fetchHistory();
        } catch (error) {
            alert(`Error: ${error.message}`);
        } finally {
            btnPredict.disabled = false;
            predictSpinner.classList.add('hidden');
            btnText.textContent = 'Run Disease Diagnosis';
        }
    });

    // 4. Render Results
    function renderResults(data) {
        resultsEmpty.classList.add('hidden');
        resultsContent.classList.remove('hidden');

        diagnosisName.textContent = data.predicted_class;
        const color = classColors[data.predicted_class] || '#10b981';
        diagnosisName.style.color = color;

        const confPct = Math.round(data.confidence * 100);
        confVal.textContent = `${confPct}%`;

        // Render Probability Bars
        probBarsContainer.innerHTML = '';
        if (data.probabilities) {
            Object.entries(data.probabilities).forEach(([cls, prob]) => {
                const pct = Math.round(prob * 100);
                const barColor = classColors[cls] || '#3b82f6';

                const item = document.createElement('div');
                item.className = 'prob-item';
                item.innerHTML = `
                    <div class="prob-header">
                        <span>${cls}</span>
                        <span>${pct}%</span>
                    </div>
                    <div class="prob-bar-track">
                        <div class="prob-bar-fill" style="width: ${pct}%; background-color: ${barColor};"></div>
                    </div>
                `;
                probBarsContainer.appendChild(item);
            });
        }

        // Render Grad-CAM
        if (data.gradcam_base64) {
            gradcamSection.classList.remove('hidden');
            camOrigImg.src = imagePreview.src;
            camOverlayImg.src = data.gradcam_base64;
        } else {
            gradcamSection.classList.add('hidden');
        }
    }

    // 5. Fetch Prediction History
    async function fetchHistory() {
        try {
            const res = await fetch('/predictions?limit=15');
            if (!res.ok) return;

            const records = await res.json();
            if (records.length === 0) {
                historyTableBody.innerHTML = `
                    <tr><td colspan="6" class="text-center" style="color: var(--text-muted);">No predictions recorded yet.</td></tr>
                `;
                return;
            }

            historyTableBody.innerHTML = records.map(r => {
                const clsKey = r.predicted_class.toLowerCase().replace(' ', '_');
                const badgeClass = `badge-${clsKey}`;
                const dateStr = new Date(r.created_at).toLocaleString();

                return `
                    <tr>
                        <td><strong>#${r.id}</strong></td>
                        <td title="${r.image_name}">${r.image_name.length > 22 ? r.image_name.substring(0, 22) + '...' : r.image_name}</td>
                        <td><span class="history-badge ${badgeClass}">${r.predicted_class}</span></td>
                        <td>${Math.round(r.confidence * 100)}%</td>
                        <td><span style="font-size: 0.8rem; color: var(--text-muted);">${r.model_name}</span></td>
                        <td style="color: var(--text-muted); font-size: 0.8rem;">${dateStr}</td>
                    </tr>
                `;
            }).join('');
        } catch (e) {
            console.error('Failed to fetch history:', e);
        }
    }

    btnRefreshHistory.addEventListener('click', fetchHistory);

    // Initial Load
    checkHealth();
    fetchHistory();
});
