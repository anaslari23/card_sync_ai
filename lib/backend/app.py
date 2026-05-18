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

@app.get("/")
def health():
    return {"status": "ok", "model_loaded": model is not None}

# --- 1. LOAD TRAINED MODEL ---
MODEL_PATH = "model/"
labels = ["O", "NAME", "COMPANY", "PHONE", "EMAIL", "DESIGNATION", "ADDRESS"]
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
    if not model or not processor:
        raise HTTPException(status_code=503, detail="Model not loaded")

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

# --- 3. CITY/STATE EXTRACTION ---
# India state → capitals / major cities mapping (extend as needed)
_IN_STATE_CITIES: Dict[str, List[str]] = {
    "West Bengal":    ["kolkata", "howrah", "durgapur", "asansol", "siliguri"],
    "Maharashtra":    ["mumbai", "pune", "nagpur", "thane", "nashik"],
    "Karnataka":      ["bangalore", "bengaluru", "mysore", "hubli", "mangalore"],
    "Tamil Nadu":     ["chennai", "coimbatore", "madurai", "salem", "trichy"],
    "Delhi":          ["delhi", "new delhi"],
    "Telangana":      ["hyderabad", "warangal", "nizamabad"],
    "Gujarat":        ["ahmedabad", "surat", "vadodara", "rajkot"],
    "Rajasthan":      ["jaipur", "jodhpur", "udaipur", "kota"],
    "Uttar Pradesh":  ["lucknow", "kanpur", "agra", "varanasi", "noida", "ghaziabad"],
    "Madhya Pradesh": ["bhopal", "indore", "jabalpur", "gwalior"],
    "Punjab":         ["chandigarh", "amritsar", "ludhiana", "jalandhar"],
    "Bihar":          ["patna", "gaya", "muzaffarpur"],
    "Odisha":         ["bhubaneswar", "cuttack", "rourkela"],
    "Kerala":         ["thiruvananthapuram", "kochi", "kozhikode", "thrissur"],
}

# US state abbreviations (two-letter codes commonly found on business cards)
_US_STATE_ABBR: Dict[str, str] = {
    "al": "Alabama", "ak": "Alaska", "az": "Arizona", "ar": "Arkansas",
    "ca": "California", "co": "Colorado", "ct": "Connecticut", "de": "Delaware",
    "fl": "Florida", "ga": "Georgia", "hi": "Hawaii", "id": "Idaho",
    "il": "Illinois", "in": "Indiana", "ia": "Iowa", "ks": "Kansas",
    "ky": "Kentucky", "la": "Louisiana", "me": "Maine", "md": "Maryland",
    "ma": "Massachusetts", "mi": "Michigan", "mn": "Minnesota", "ms": "Mississippi",
    "mo": "Missouri", "mt": "Montana", "ne": "Nebraska", "nv": "Nevada",
    "nh": "New Hampshire", "nj": "New Jersey", "nm": "New Mexico", "ny": "New York",
    "nc": "North Carolina", "nd": "North Dakota", "oh": "Ohio", "ok": "Oklahoma",
    "or": "Oregon", "pa": "Pennsylvania", "ri": "Rhode Island", "sc": "South Carolina",
    "sd": "South Dakota", "tn": "Tennessee", "tx": "Texas", "ut": "Utah",
    "vt": "Vermont", "va": "Virginia", "wa": "Washington", "wv": "West Virginia",
    "wi": "Wisconsin", "wy": "Wyoming", "dc": "District of Columbia",
}

def _extract_city_state(addr_str: str) -> Tuple[str, str]:
    """
    Returns (city, state) extracted from an address string.
    Checks Indian cities first, then US state abbreviations.
    Falls back to ("", "") when nothing is recognised.
    """
    lower = addr_str.lower()

    for state_name, cities in _IN_STATE_CITIES.items():
        for city in cities:
            if city in lower:
                # Capitalise city name as it appears in the original string
                idx = lower.index(city)
                original_city = addr_str[idx: idx + len(city)].title()
                return original_city, state_name

    # Try to match "City, ST" or "City ST ZIPCODE" patterns for US addresses
    us_match = re.search(
        r'\b([A-Za-z ]{2,}),?\s+([A-Z]{2})\b(?:\s+\d{5})?', addr_str
    )
    if us_match:
        abbr = us_match.group(2).lower()
        if abbr in _US_STATE_ABBR:
            return us_match.group(1).strip().title(), _US_STATE_ABBR[abbr]

    return "", ""


# --- 4. SMART FORMAT (WITH CITY/STATE/POSTAL CODE) ---
def smart_format(predictions: List[Tuple[str, str]]) -> Dict[str, Any]:
    data = {
        "names": [], "company": [], "phone": [], "email": [], 
        "designation": [], "address_parts": [], "zip": ""
    }
    
    addr_keywords = ['road', 'st', 'street', 'block', 'floor', 'how.', 'gt', 'rd', 'north', 'dobson', 'lane', 'ave']

    def is_noise(token: str) -> bool:
        if len(token) < 2:
            return True
        alnum = sum(c.isalnum() for c in token)
        # More than 60 % non-alphanumeric → OCR artifact
        return alnum / len(token) < 0.4

    for word, label in predictions:
        clean = word.strip(',').strip(':').strip('(').strip(')').strip('.').strip('"').strip('§')
        if not clean or is_noise(clean): continue

        # 1. PHONE & EMAIL (Improved cleaning)
        if label == "PHONE" or re.search(r'\d{10,}', clean):
            data["phone"].append(re.sub(r'\D', '', clean))
        elif label == "EMAIL" or "@" in clean.lower():
            # Remove symbols like (@) from results
            email_clean = clean.split('(')[0].split(')')[0].strip()
            if email_clean: data["email"].append(email_clean)

        # 2. POSTAL CODE (6 digits for India, 5 for US)
        elif re.search(r'\b\d{5,6}\b', clean):
             data["zip"] = clean

        # 3. ADDRESS DETECTION (model label takes priority over keyword heuristic)
        elif label == "ADDRESS":
            data["address_parts"].append(word)
        elif any(kw in clean.lower() for kw in addr_keywords) or (re.match(r'^\d', clean) and len(clean) < 10):
            data["address_parts"].append(word)

        # 4. NAMES & COMPANY
        elif label == "NAME":
            # Heuristic: the first 3 Uppercase words are usually the NAME
            if len(data["names"]) < 3 and clean.lower() not in addr_keywords and not any(char.isdigit() for char in clean):
                 data["names"].append(word)
            else:
                 data["company"].append(word)
        
        elif label == "COMPANY":
            data["company"].append(word)
        
        elif label == "DESIGNATION":
            data["designation"].append(word)
        
        elif clean.isupper():
            if len(data["names"]) < 3 and clean.lower() not in addr_keywords and not any(char.isdigit() for char in clean):
                 data["names"].append(word)
            else:
                 data["company"].append(word)

    # Split for Flutter Form mapping
    full_names = list(dict.fromkeys(data["names"]))
    f_name = full_names[0] if full_names else ""
    l_name = " ".join(full_names[1:]) if len(full_names) > 1 else ""

    addr_str = " ".join(data["address_parts"])
    city, state = _extract_city_state(addr_str)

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

# --- 5. SCAN ENDPOINT ---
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
