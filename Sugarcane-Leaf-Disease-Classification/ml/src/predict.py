"""
Unified Inference & Prediction Module for Sugarcane Leaf Disease Classification.
Dynamically loads the selected final model (CustomCNN or ResNet50) from models/final_model.json.
Provides single-image inference returning top predicted class, confidence, and full probability distribution.
"""

import json
from pathlib import Path
from typing import Dict, Any, Union
import io
from PIL import Image
import torch

from .config import BASE_DIR, NUM_CLASSES, CLASS_NAMES, CHECKPOINTS_DIR, get_device
from .transforms import get_val_transforms, ensure_rgb
from .models.custom_cnn import CustomCNN
from .models.resnet50_model import ResNet50Classifier
from .utils import setup_logger

logger = setup_logger("Predictor")


class SugarcanePredictor:
    """
    Singleton Predictor that holds the active final model in memory for low-latency inference.
    """
    _instance = None

    def __init__(self, model_metadata_path: Path = None):
        if model_metadata_path is None:
            model_metadata_path = BASE_DIR / "models" / "final_model.json"
        self.metadata_path = Path(model_metadata_path)

        self.device = get_device()
        self.transform = get_val_transforms()
        self.model = None
        self.model_name = "Unknown"
        self.checkpoint_name = ""

        self._load_model()

    @classmethod
    def get_instance(cls):
        if cls._instance is None:
            cls._instance = cls()
        return cls._instance

    def _load_model(self):
        """Loads model architecture and checkpoint weights."""
        if not self.metadata_path.exists():
            # Fallback to CustomCNN best if metadata not yet created
            default_ckpt = CHECKPOINTS_DIR / "custom_cnn_best.pth"
            if not default_ckpt.exists():
                raise FileNotFoundError(f"Neither {self.metadata_path} nor default checkpoint {default_ckpt} exists.")
            self.model_name = "CustomCNN"
            self.checkpoint_name = default_ckpt.name
            ckpt_path = default_ckpt
        else:
            with open(self.metadata_path, "r", encoding="utf-8") as f:
                meta = json.load(f)
            self.model_name = meta.get("model_name", "CustomCNN")
            self.checkpoint_name = meta.get("checkpoint", "custom_cnn_best.pth")
            ckpt_path = CHECKPOINTS_DIR / self.checkpoint_name

        logger.info(f"Loading {self.model_name} from checkpoint: {ckpt_path}")

        if "ResNet50" in self.model_name:
            self.model = ResNet50Classifier(num_classes=NUM_CLASSES, pretrained=False)
        else:
            self.model = CustomCNN(num_classes=NUM_CLASSES)

        checkpoint = torch.load(ckpt_path, map_location=self.device)
        self.model.load_state_dict(checkpoint["model_state_dict"])
        self.model.to(self.device)
        self.model.eval()
        logger.info(f"Model {self.model_name} successfully loaded on {self.device} for inference.")

    def predict(self, image_input: Union[str, Path, bytes, Image.Image]) -> Dict[str, Any]:
        """
        Runs deterministic inference on input image.
        Returns:
          - predicted_class: str
          - confidence: float (0.0 to 1.0)
          - probabilities: Dict[str, float]
          - model_name: str
        """
        if isinstance(image_input, (str, Path)):
            img = Image.open(image_input)
        elif isinstance(image_input, bytes):
            img = Image.open(io.BytesIO(image_input))
        elif isinstance(image_input, Image.Image):
            img = image_input
        else:
            raise TypeError(f"Unsupported image input type: {type(image_input)}")

        img = ensure_rgb(img)
        tensor = self.transform(img).unsqueeze(0).to(self.device)

        with torch.no_grad():
            logits = self.model(tensor)
            probs = torch.softmax(logits, dim=1).squeeze(0).cpu().numpy()

        top_idx = int(probs.argmax())
        top_class = CLASS_NAMES[top_idx]
        top_conf = float(probs[top_idx])

        probabilities_dict = {
            CLASS_NAMES[i]: round(float(probs[i]), 4)
            for i in range(NUM_CLASSES)
        }

        return {
            "predicted_class": top_class,
            "confidence": round(top_conf, 4),
            "probabilities": probabilities_dict,
            "model_name": self.model_name,
            "top_label_idx": top_idx
        }


def predict_image(image_path_or_bytes: Union[str, Path, bytes, Image.Image]) -> Dict[str, Any]:
    """Convenience functional interface for predictions."""
    predictor = SugarcanePredictor.get_instance()
    return predictor.predict(image_path_or_bytes)


if __name__ == "__main__":
    import sys
    test_img = BASE_DIR / "dataset" / "test" / "red_rot"
    if test_img.exists():
        first_img = next(test_img.glob("*.*"))
        print(f"Testing prediction on: {first_img}")
        res = predict_image(first_img)
        print(json.dumps(res, indent=2))
