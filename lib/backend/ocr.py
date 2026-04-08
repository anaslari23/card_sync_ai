import os
import pytesseract
from PIL import Image
import logging

logger = logging.getLogger(__name__)

def extract_ocr_data(image_path: str):
    """
    Extracts words and bounding boxes from an image using Tesseract OCR.
    Returns: { "words": [...], "bboxes": [...] }
    Bboxes are normalized to 0-1000 for LayoutLMv3 compatibility.
    """
    try:
        # Open image and get dimensions
        image = Image.open(image_path).convert("RGB")
        width, height = image.size
        
        # Use Tesseract to get detailed data including bounding boxes
        # 'image_to_data' returns a dictionary of words and their coordinates
        data = pytesseract.image_to_data(image, output_type=pytesseract.Output.DICT)
        
        words = []
        bboxes = []
        
        for i in range(len(data['text'])):
            text = data['text'][i].strip()
            
            # Filter out empty strings or artifacts
            if text:
                # Get the coordinates in original image space
                l, t, w, h = data['left'][i], data['top'][i], data['width'][i], data['height'][i]
                
                # Normalize coordinates to 0-1000 scale for LayoutLMv3
                x1 = int(l * 1000 / width)
                y1 = int(t * 1000 / height)
                x2 = int((l + w) * 1000 / width)
                y2 = int((t + h) * 1000 / height)
                
                # Double-check constraints
                x1 = max(0, min(x1, 1000))
                y1 = max(0, min(y1, 1000))
                x2 = max(0, min(x2, 1000))
                y2 = max(0, min(y2, 1000))
                
                words.append(text)
                bboxes.append([x1, y1, x2, y2])
        
        if not words:
            logger.warning(f"No text detected in {image_path} using Tesseract.")
            
        return {
            "words": words,
            "bboxes": bboxes
        }
    except Exception as e:
        logger.error(f"Error in Tesseract OCR extraction: {e}")
        # Fallback to mock data if OCR fails completely, so pipeline doesn't crash
        return {
            "words": ["OCR", "FAILED"],
            "bboxes": [[0,0,0,0], [0,0,0,0]]
        }
