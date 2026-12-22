"""
Grad-CAM Explainability Module for Sugarcane Leaf Disease Classification.
Generates class activation heatmaps overlaying input sugarcane leaves to explain model decisions.
Works dynamically with both CustomCNN and ResNet50.
"""

import json
from pathlib import Path
from typing import Tuple, List, Optional
import numpy as np
from PIL import Image
import matplotlib.pyplot as plt
import matplotlib.cm as cm
import torch
import torch.nn as nn

from .config import BASE_DIR, NUM_CLASSES, CLASS_NAMES, CHECKPOINTS_DIR, get_device
from .transforms import get_val_transforms, ensure_rgb
from .models.custom_cnn import CustomCNN
from .models.resnet50_model import ResNet50Classifier
from .utils import setup_logger, ensure_directory

logger = setup_logger("GradCAM")


class GradCAM:
    """
    Hooks into target convolutional layer to extract forward activations and backward gradients.
    """

    def __init__(self, model: nn.Module, target_layer: nn.Module):
        self.model = model
        self.target_layer = target_layer
        self.gradients = None
        self.activations = None
        self.hook_handles = []

        self._register_hooks()

    def _register_hooks(self):
        def forward_hook(module, input, output):
            self.activations = output.detach()

        def backward_hook(module, grad_in, grad_out):
            self.gradients = grad_out[0].detach()

        h1 = self.target_layer.register_forward_hook(forward_hook)
        h2 = self.target_layer.register_full_backward_hook(backward_hook)
        self.hook_handles.extend([h1, h2])

    def generate_heatmap(self, input_tensor: torch.Tensor, target_class: Optional[int] = None) -> np.ndarray:
        """
        Generates normalized 2D Grad-CAM heatmap for input_tensor.
        """
        self.model.eval()
        self.model.zero_grad()

        # Forward pass
        output = self.model(input_tensor)
        if target_class is None:
            target_class = output.argmax(dim=1).item()

        # Backward pass for target class score
        score = output[0, target_class]
        score.backward(retain_graph=True)

        # Global average pooling of gradients
        weights = torch.mean(self.gradients, dim=(2, 3), keepdim=True)  # [1, C, 1, 1]
        cam = torch.sum(weights * self.activations, dim=1, keepdim=True)  # [1, 1, H, W]
        cam = torch.relu(cam)  # ReLU to focus on positive contributions

        cam = cam.squeeze().cpu().numpy()
        # Normalize between 0 and 1
        if cam.max() > cam.min():
            cam = (cam - cam.min()) / (cam.max() - cam.min())
        else:
            cam = np.zeros_like(cam)
        return cam

    def remove_hooks(self):
        for h in self.hook_handles:
            h.remove()


def overlay_heatmap_on_image(
    img: Image.Image,
    heatmap: np.ndarray,
    alpha: float = 0.45,
    colormap_name: str = "jet"
) -> Image.Image:
    """Resizes heatmap to image dimensions and overlays with transparency."""
    img_rgb = ensure_rgb(img).resize((224, 224))
    img_np = np.array(img_rgb) / 255.0

    # Resize heatmap to 224x224
    heatmap_img = Image.fromarray(np.uint8(255 * heatmap)).resize((224, 224), Image.Resampling.BICUBIC)
    heatmap_resized = np.array(heatmap_img) / 255.0

    # Apply colormap
    cmap = plt.get_cmap(colormap_name)
    colored_heatmap = cmap(heatmap_resized)[:, :, :3]

    # Weighted blend
    overlay = (1 - alpha) * img_np + alpha * colored_heatmap
    overlay = np.clip(overlay, 0, 1)
    overlay_uint8 = np.uint8(255 * overlay)
    return Image.fromarray(overlay_uint8)


def get_target_layer_for_model(model: nn.Module) -> nn.Module:
    """Selects the optimal final convolutional layer for Grad-CAM."""
    if isinstance(model, ResNet50Classifier):
        return model.model.layer4[-1]
    elif isinstance(model, CustomCNN):
        return model.block4[2]  # Conv2d layer in Block 4
    else:
        # Generic heuristic: find last Conv2d layer
        for module in reversed(list(model.modules())):
            if isinstance(module, nn.Conv2d):
                return module
        raise ValueError("No Conv2d layer found for Grad-CAM target.")


def generate_gradcam_for_image(
    image_path: Path,
    model: nn.Module,
    device: torch.device
) -> Tuple[Image.Image, Image.Image, str, float]:
    """Generates original, overlay, predicted class, and confidence for a single image."""
    img = Image.open(image_path)
    transform = get_val_transforms()
    tensor = transform(ensure_rgb(img)).unsqueeze(0).to(device)

    target_layer = get_target_layer_for_model(model)
    grad_cam = GradCAM(model, target_layer)

    model.eval()
    with torch.enable_grad():
        output = model(tensor)
        probs = torch.softmax(output, dim=1).squeeze(0)
        pred_idx = int(probs.argmax().item())
        confidence = float(probs[pred_idx].item())
        heatmap = grad_cam.generate_heatmap(tensor, target_class=pred_idx)

    grad_cam.remove_hooks()
    overlay = overlay_heatmap_on_image(img, heatmap)
    return img.resize((224, 224)), overlay, CLASS_NAMES[pred_idx], confidence


def generate_gradcam_gallery(output_image_path: Path = None) -> Path:
    """
    Generates representative Grad-CAM explainability grid across all 5 sugarcane leaf disease classes.
    """
    device = get_device()
    explain_dir = BASE_DIR / "reports" / "explainability"
    ensure_directory(explain_dir)

    if output_image_path is None:
        output_image_path = explain_dir / "gradcam_examples.png"
    output_image_path = Path(output_image_path)

    # 1. Load Model from final_model.json or fallback to custom_cnn_best.pth
    meta_path = BASE_DIR / "models" / "final_model.json"
    if meta_path.exists():
        with open(meta_path, "r", encoding="utf-8") as f:
            meta = json.load(f)
        model_name = meta.get("model_name", "CustomCNN")
        ckpt_name = meta.get("checkpoint", "custom_cnn_best.pth")
    else:
        model_name = "CustomCNN"
        ckpt_name = "custom_cnn_best.pth"

    ckpt_path = CHECKPOINTS_DIR / ckpt_name
    if "ResNet50" in model_name:
        model = ResNet50Classifier(num_classes=NUM_CLASSES, pretrained=False)
    else:
        model = CustomCNN(num_classes=NUM_CLASSES)

    checkpoint = torch.load(ckpt_path, map_location=device)
    model.load_state_dict(checkpoint["model_state_dict"])
    model.to(device)
    model.eval()

    logger.info(f"Loaded {model_name} for Grad-CAM gallery generation.")

    # 2. Pick 1 representative test image from each of the 5 classes
    test_dir = BASE_DIR / "dataset" / "test"
    class_folders = ["healthy", "mosaic", "red_rot", "rust", "yellow"]

    fig, axes = plt.subplots(len(class_folders), 2, figsize=(8, 3.5 * len(class_folders)))

    for idx, folder_name in enumerate(class_folders):
        folder_path = test_dir / folder_name
        img_files = list(folder_path.glob("*.*"))
        if not img_files:
            continue
        sample_img_path = img_files[0]
        true_cls = CLASS_NAMES[idx]

        orig_img, overlay_img, pred_cls, conf = generate_gradcam_for_image(sample_img_path, model, device)

        # Plot original
        axes[idx, 0].imshow(orig_img)
        axes[idx, 0].set_title(f"Original: {true_cls}", fontsize=11, fontweight="bold")
        axes[idx, 0].axis("off")

        # Plot Grad-CAM overlay
        axes[idx, 1].imshow(overlay_img)
        color = "darkgreen" if pred_cls == true_cls else "darkred"
        axes[idx, 1].set_title(f"Grad-CAM: {pred_cls} ({conf*100:.1f}%)", fontsize=11, fontweight="bold", color=color)
        axes[idx, 1].axis("off")

    plt.suptitle(f"Grad-CAM Visual Explanations — {model_name}", fontsize=14, fontweight="bold", y=1.00)
    plt.tight_layout()
    plt.savefig(output_image_path, dpi=300, bbox_inches="tight")
    plt.close(fig)

    logger.info(f"Saved Grad-CAM gallery to: {output_image_path}")
    return output_image_path


if __name__ == "__main__":
    generate_gradcam_gallery()
