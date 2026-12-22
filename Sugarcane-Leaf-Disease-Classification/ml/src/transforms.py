"""
Image Transformation and Preprocessing Pipelines for Sugarcane Leaf Disease Classification.
Provides separate training augmentation and deterministic validation/test preprocessing.
"""

from typing import List, Tuple, Optional
from torchvision import transforms

from .config import (
    IMAGE_HEIGHT,
    IMAGE_WIDTH,
    IMAGENET_MEAN,
    IMAGENET_STD,
    AUGMENTATION_CONFIG,
    load_yaml_config,
)


def ensure_rgb(image):
    """Ensures input PIL image is converted to 3-channel RGB."""
    if image.mode != "RGB":
        return image.convert("RGB")
    return image


def get_train_transforms(
    image_size: int | Tuple[int, int] = (IMAGE_HEIGHT, IMAGE_WIDTH),
    mean: List[float] = IMAGENET_MEAN,
    std: List[float] = IMAGENET_STD,
    config: Optional[dict] = None
) -> transforms.Compose:
    """
    Constructs the training data transformation and realistic augmentation pipeline.
    
    Augmentations applied:
      - RGB conversion
      - RandomResizedCrop(224, scale=(0.8, 1.0))
      - RandomHorizontalFlip(p=0.5)
      - RandomRotation(degrees=15)
      - ColorJitter(brightness=0.2, contrast=0.2, saturation=0.2, hue=0.05)
      - ToTensor()
      - Normalize(ImageNet mean & std)
    """
    target_size = (image_size, image_size) if isinstance(image_size, int) else image_size
    aug_cfg = config or AUGMENTATION_CONFIG

    crop_scale = aug_cfg.get("random_resized_crop_scale", (0.8, 1.0))
    if isinstance(crop_scale, list):
        crop_scale = tuple(crop_scale)

    return transforms.Compose([
        transforms.Lambda(ensure_rgb),
        transforms.RandomResizedCrop(target_size, scale=crop_scale),
        transforms.RandomHorizontalFlip(p=aug_cfg.get("horizontal_flip_p", 0.5)),
        transforms.RandomRotation(degrees=aug_cfg.get("rotation_degrees", 15)),
        transforms.ColorJitter(
            brightness=aug_cfg.get("brightness", 0.2),
            contrast=aug_cfg.get("contrast", 0.2),
            saturation=aug_cfg.get("saturation", 0.2),
            hue=aug_cfg.get("hue", 0.05)
        ),
        transforms.ToTensor(),
        transforms.Normalize(mean=mean, std=std)
    ])


def get_val_transforms(
    image_size: int | Tuple[int, int] = (IMAGE_HEIGHT, IMAGE_WIDTH),
    mean: List[float] = IMAGENET_MEAN,
    std: List[float] = IMAGENET_STD
) -> transforms.Compose:
    """
    Constructs the deterministic validation preprocessing pipeline.
    Zero random augmentations to ensure unbiased validation metric evaluation.
    
    Preprocessing applied:
      - RGB conversion
      - Resize(256)
      - CenterCrop(224)
      - ToTensor()
      - Normalize(ImageNet mean & std)
    """
    target_size = (image_size, image_size) if isinstance(image_size, int) else image_size
    crop_h, crop_w = target_size
    # Standard evaluation resize scale (256 for 224 crop)
    resize_dim = int(max(crop_h, crop_w) * (256 / 224))

    return transforms.Compose([
        transforms.Lambda(ensure_rgb),
        transforms.Resize(resize_dim),
        transforms.CenterCrop(target_size),
        transforms.ToTensor(),
        transforms.Normalize(mean=mean, std=std)
    ])


def get_test_transforms(
    image_size: int | Tuple[int, int] = (IMAGE_HEIGHT, IMAGE_WIDTH),
    mean: List[float] = IMAGENET_MEAN,
    std: List[float] = IMAGENET_STD
) -> transforms.Compose:
    """
    Constructs the deterministic test preprocessing pipeline.
    Identical to validation transforms. Zero random augmentations.
    """
    return get_val_transforms(image_size=image_size, mean=mean, std=std)
