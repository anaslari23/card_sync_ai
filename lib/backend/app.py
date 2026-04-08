import os
import re
import json
import logging
import shutil
from typing import List, Tuple, Dict, Any
from fastapi import FastAPI, UploadFile, File, HTTPException
from PIL import Image
import torch
from transformers import LayoutLMv3Processor, LayoutLMv3ForTokenClassification
from ocr import extract_ocr_data

# Configure Logging
logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

app = FastAPI(title="CardSyncAI Backend (Local Only Mode)")

# --- 1. LOAD TRAINED MODEL ---
MODEL_PATH = "model/"
labels = ["O", "NAME", "COMPANY", "PHONE", "EMAIL", "DESIGNATION"]
id2label = {i: label for i, label in enumerate(labels)}

try:
    logger.info(f"Loading LayoutLMv3 from {MODEL_PATH}...")
    processor = LayoutLMv3Processor.from_pretrained(MODEL_PATH)
    model = LayoutLMv3ForTokenClassification.from_pretrained(MODEL_PATH)
    logger.info("Local Model loaded successfully.")
except Exception as e:
    logger.error(f"Failed to load model: {e}")
    processor, model = None, None

# --- 2. INFERENCE ---
def run_model(image_path: str, words: List[str], bboxes: List[List[int]]) -> List[Tuple[str, str]]:
    if not model or not processor: return []
    try:
        image = Image.open(image_path).convert("RGB")
        encoding = processor(image, words, boxes=bboxes, return_tensors="pt", padding="max_length", truncation=True)
        with torch.no_grad():
            outputs = model(**encoding)
            predictions = outputs.logits.argmax(-1).squeeze().tolist()
        
        word_labels = []
        token_to_word_idx = encoding.word_ids(batch_index=0)
        last_word_idx = None
        for i, word_idx in enumerate(token_to_word_idx):
            if word_idx is not None and word_idx != last_word_idx:
                if word_idx < len(words):
                    label = id2label.get(predictions[i], "O")
                    word_labels.append((words[word_idx], label))
                last_word_idx = word_idx
        return word_labels
    except Exception as e:
        logger.error(f"Inference error: {e}")
        return []

# --- 3. SMART FORMAT (WITH CITY/STATE/POSTAL CODE) ---
def smart_format(predictions: List[Tuple[str, str]]) -> Dict[str, Any]:
    data = {
        "names": [], "company": [], "phone": [], "email": [], 
        "designation": [], "address_parts": [], "zip": ""
    }
    
    addr_keywords = ['road', 'st', 'street', 'block', 'floor', 'how.', 'gt', 'rd', 'north', 'dobson', 'lane', 'ave']
    # Add common noise chars that Gemini or OCR might produce
    noise_chars = ['|', '[=]', '=', '[ae', '§', '(@)', 'fat', 'im', '169]', '(98', '1', 'jz"', 'ww', 'SEE', 'Shop', 'Mobil']

    for word, label in predictions:
        # Extra cleaning for Email and fields
        clean = word.strip(',').strip(':').strip('(').strip(')').strip('.').strip('"').strip('§')
        if not clean or clean in noise_chars or len(clean) < 2: continue

        # 1. PHONE & EMAIL (Improved cleaning)
        if re.search(r'\d{10,}', clean):
            data["phone"].append(re.sub(r'\D', '', clean))
        elif "@" in clean.lower():
            # Remove symbols like (@) from results
            email_clean = clean.split('(')[0].split(')')[0].strip()
            if email_clean: data["email"].append(email_clean)

        # 2. POSTAL CODE (6 digits for India, 5 for US)
        elif re.search(r'\b\d{5,6}\b', clean):
             data["zip"] = clean

        # 3. ADDRESS DETECTION
        elif any(kw in clean.lower() for kw in addr_keywords) or (re.match(r'^\d', clean) and len(clean) < 10):
            data["address_parts"].append(word)

        # 4. NAMES & COMPANY
        elif clean.isupper() or label == "NAME":
            # Heuristic: the first 3 Uppercase words are usually the NAME
            if len(data["names"]) < 3 and clean.lower() not in addr_keywords and not any(char.isdigit() for char in clean):
                 data["names"].append(word)
            else:
                 data["company"].append(word)
        
        elif label == "DESIGNATION":
            data["designation"].append(word)

    # Split for Flutter Form mapping
    full_names = list(dict.fromkeys(data["names"]))
    f_name = full_names[0] if full_names else ""
    l_name = " ".join(full_names[1:]) if len(full_names) > 1 else ""

    # Parse Address for City/State (Hardcoded heuristic for now)
    addr_str = " ".join(data["address_parts"])
    city = ""
    state = ""
    
    # Try to find City/State if "Howrah" or common cities are found
    if "Howrah" in addr_str or "How.-1" in addr_str:
        city = "Howrah"
        state = "West Bengal"
    elif "Kolkata" in addr_str:
        city = "Kolkata"
        state = "West Bengal"

    structured_output = {
        "first_name": f_name,
        "last_name": l_name,
        "company_name": " ".join(list(dict.fromkeys(data["company"]))),
        "primary_phone": ", ".join(list(dict.fromkeys(data["phone"]))),
        "email": ", ".join(list(dict.fromkeys(data["email"]))),
        "position": " ".join(list(dict.fromkeys(data["designation"]))),
        "street": addr_str,
        "city": city,
        "state": state,
        "postal_code": data["zip"],
        "country": "India" if data["zip"] else "",
        "website": ""
    }
    
    print("\n--- [LOCAL DATA SCAN RESULT] ---")
    print(json.dumps(structured_output, indent=2))
    print("--- [END LOCAL SCAN RESULT] ---\n")
    return structured_output

# --- 4. SCAN ENDPOINT ---
@app.post("/scan")
async def scan(file: UploadFile = File(...)):
    temp_path = f"temp_{file.filename}"
    with open(temp_path, "wb") as buffer:
        shutil.copyfileobj(file.file, buffer)
    try:
        ocr_result = extract_ocr_data(temp_path)
        words, bboxes = ocr_result["words"], ocr_result["bboxes"]
        if not words: raise HTTPException(status_code=400, detail="No text detected")
        
        predictions = run_model(temp_path, words, bboxes)
        return smart_format(predictions)
    except Exception as e:
        logger.error(f"Pipeline Error: {e}")
        raise HTTPException(status_code=500, detail=str(e))
    finally:
        if os.path.exists(temp_path): os.remove(temp_path)

if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="0.0.0.0", port=8000)