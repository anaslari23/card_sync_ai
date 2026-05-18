# ============================================================
# CardSync AI — PaddleOCR Server for Google Colab
# ============================================================
# Run each cell in order in Google Colab.
# After Cell 5 starts, copy the ngrok URL printed at the bottom
# and paste it into lib/configs/ocr_config.dart in your Flutter app.
# ============================================================

# ── CELL 1: Install dependencies ────────────────────────────
# Paste this into the first Colab cell and run it.
"""
!pip install paddlepaddle paddleocr flask pyngrok opencv-python-headless pillow numpy -q
"""

# ── CELL 2: Imports and PaddleOCR init ──────────────────────
"""
import cv2
import numpy as np
import base64
import json
import io
from PIL import Image
from flask import Flask, request, jsonify
from pyngrok import ngrok
from paddleocr import PaddleOCR

# use_angle_cls=True handles rotated/skewed text
# lang='en' for English (change to 'ch' for Chinese, etc.)
ocr_engine = PaddleOCR(use_angle_cls=True, lang='en', use_gpu=False, show_log=False)
print("PaddleOCR ready.")
"""

# ── CELL 3: Image processing helpers ────────────────────────
"""
def order_points(pts):
    \"\"\"Order 4 corner points: top-left, top-right, bottom-right, bottom-left.\"\"\"
    pts = pts.astype('float32')
    rect = np.zeros((4, 2), dtype='float32')
    s = pts.sum(axis=1)
    rect[0] = pts[np.argmin(s)]   # top-left
    rect[2] = pts[np.argmax(s)]   # bottom-right
    diff = np.diff(pts, axis=1)
    rect[1] = pts[np.argmin(diff)]  # top-right
    rect[3] = pts[np.argmax(diff)]  # bottom-left
    return rect


def find_card_corners(img):
    \"\"\"
    Detect the 4 corners of a business card using edge detection + contour fitting.
    Returns a (4,2) float32 array or None if detection fails.
    \"\"\"
    gray = cv2.cvtColor(img, cv2.COLOR_BGR2GRAY)
    blurred = cv2.GaussianBlur(gray, (5, 5), 0)

    # Canny with automatic threshold from Otsu
    otsu_threshold, _ = cv2.threshold(blurred, 0, 255, cv2.THRESH_BINARY + cv2.THRESH_OTSU)
    edged = cv2.Canny(blurred, otsu_threshold * 0.5, otsu_threshold)

    # Dilate to close small gaps along card border
    kernel = np.ones((5, 5), np.uint8)
    edged = cv2.dilate(edged, kernel, iterations=2)

    contours, _ = cv2.findContours(edged, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE)
    if not contours:
        return None

    # Take 5 largest contours by area
    contours = sorted(contours, key=cv2.contourArea, reverse=True)[:5]

    for c in contours:
        peri = cv2.arcLength(c, True)
        approx = cv2.approxPolyDP(c, 0.02 * peri, True)
        if len(approx) == 4:
            area = cv2.contourArea(approx)
            img_area = img.shape[0] * img.shape[1]
            # Card must cover at least 20% of the image
            if area > img_area * 0.20:
                return approx.reshape(4, 2).astype('float32')

    return None


def perspective_correct(img, corners):
    \"\"\"
    Apply perspective transform to get a flat top-down view of the card.
    Returns the warped image.
    \"\"\"
    rect = order_points(corners)
    tl, tr, br, bl = rect

    # Output width = max of top and bottom edge lengths
    w1 = np.linalg.norm(br - bl)
    w2 = np.linalg.norm(tr - tl)
    out_w = int(max(w1, w2))

    # Output height = max of left and right edge lengths
    h1 = np.linalg.norm(tr - br)
    h2 = np.linalg.norm(tl - bl)
    out_h = int(max(h1, h2))

    # Ensure landscape orientation (card is wider than tall)
    if out_h > out_w:
        out_w, out_h = out_h, out_w
        rect = order_points(np.array([tr, br, bl, tl]))

    dst = np.array([
        [0,         0        ],
        [out_w - 1, 0        ],
        [out_w - 1, out_h - 1],
        [0,         out_h - 1]
    ], dtype='float32')

    M = cv2.getPerspectiveTransform(rect, dst)
    warped = cv2.warpPerspective(img, M, (out_w, out_h))
    return warped


def enhance_for_ocr(img):
    \"\"\"
    Enhance contrast and apply adaptive binarization.
    Returns a 3-channel image suitable for PaddleOCR
    (PaddleOCR's detection network works better on color/gray than pure binary).
    \"\"\"
    # Upscale small images (OCR quality degrades below ~800px wide)
    h, w = img.shape[:2]
    if w < 1000:
        scale = 1000 / w
        img = cv2.resize(img, None, fx=scale, fy=scale, interpolation=cv2.INTER_CUBIC)

    # Convert to grayscale for processing
    gray = cv2.cvtColor(img, cv2.COLOR_BGR2GRAY)

    # CLAHE (Contrast Limited Adaptive Histogram Equalization)
    # improves text visibility on uneven lighting / glossy cards
    clahe = cv2.createCLAHE(clipLimit=2.0, tileGridSize=(8, 8))
    gray = clahe.apply(gray)

    # Mild denoising
    gray = cv2.fastNlMeansDenoising(gray, h=8)

    # Adaptive threshold → binarized
    binary = cv2.adaptiveThreshold(
        gray, 255,
        cv2.ADAPTIVE_THRESH_GAUSSIAN_C,
        cv2.THRESH_BINARY,
        blockSize=15,
        C=3
    )

    # Convert binary back to 3-channel BGR for PaddleOCR
    # PaddleOCR detection expects a color image
    enhanced = cv2.cvtColor(binary, cv2.COLOR_GRAY2BGR)
    return enhanced, img  # return (enhanced for OCR, original for display)


def decode_image(b64_string):
    \"\"\"Decode a base64-encoded image string to an OpenCV BGR array.\"\"\"
    img_bytes = base64.b64decode(b64_string)
    nparr = np.frombuffer(img_bytes, np.uint8)
    return cv2.imdecode(nparr, cv2.IMREAD_COLOR)


def encode_image(img, quality=90):
    \"\"\"Encode an OpenCV BGR array to a base64 JPEG string.\"\"\"
    _, buf = cv2.imencode('.jpg', img, [cv2.IMWRITE_JPEG_QUALITY, quality])
    return base64.b64encode(buf.tobytes()).decode('utf-8')


print("Helper functions loaded.")
"""

# ── CELL 4: Flask app ────────────────────────────────────────
"""
app = Flask(__name__)


@app.route('/ocr', methods=['POST'])
def ocr_endpoint():
    try:
        data = request.get_json(force=True)
        if not data or 'image' not in data:
            return jsonify({'success': False, 'error': 'No image provided'}), 400

        # 1. Decode incoming image
        img = decode_image(data['image'])
        if img is None:
            return jsonify({'success': False, 'error': 'Could not decode image'}), 400

        perspective_applied = False

        # 2. Perspective correction — detect card edges and warp to flat view
        corners = find_card_corners(img)
        if corners is not None:
            img = perspective_correct(img, corners)
            perspective_applied = True
            print(f'Perspective correction applied. Output: {img.shape[1]}x{img.shape[0]}')
        else:
            print('Card corners not detected — skipping perspective correction.')

        # 3. Save the perspective-corrected image for the response (display image)
        display_img = img.copy()

        # 4. Enhance + binarize for OCR
        ocr_img, _ = enhance_for_ocr(img)

        # 5. Run PaddleOCR
        # PaddleOCR result format:
        # [ [ [box_4pts], (text, confidence) ], ... ]
        result = ocr_engine.ocr(ocr_img, cls=True)

        words = []
        if result and result[0]:
            h, w = ocr_img.shape[:2]
            for line in result[0]:
                box_pts = line[0]   # [[x1,y1],[x2,y2],[x3,y3],[x4,y4]]
                text    = line[1][0]
                conf    = float(line[1][1])

                if conf < 0.4 or not text.strip():
                    continue  # skip low-confidence / empty results

                # Clamp coordinates to image bounds
                box_clamped = [[
                    max(0, min(w - 1, int(pt[0]))),
                    max(0, min(h - 1, int(pt[1])))
                ] for pt in box_pts]

                words.append({
                    'text':       text.strip(),
                    'confidence': round(conf, 3),
                    'box':        box_clamped,   # 4 polygon points in image space
                })

        print(f'PaddleOCR found {len(words)} text regions.')

        # 6. Encode processed image for the Flutter review screen
        processed_b64 = encode_image(display_img, quality=88)

        return jsonify({
            'success':              True,
            'words':                words,
            'image_width':          display_img.shape[1],
            'image_height':         display_img.shape[0],
            'processed_image':      processed_b64,
            'perspective_applied':  perspective_applied,
        })

    except Exception as e:
        import traceback
        traceback.print_exc()
        return jsonify({'success': False, 'error': str(e)}), 500


@app.route('/health', methods=['GET'])
def health():
    return jsonify({'status': 'ok', 'engine': 'PaddleOCR'})


print("Flask app defined.")
"""

# ── CELL 5: Start ngrok + Flask ──────────────────────────────
"""
# ──────────────────────────────────────────────────────────────
# STEP 1: Create a free ngrok account at https://ngrok.com
#         Go to Dashboard → Your Authtoken → copy it
# STEP 2: Replace YOUR_NGROK_AUTHTOKEN below
# STEP 3: Run this cell — copy the printed URL into Flutter
# ──────────────────────────────────────────────────────────────

NGROK_AUTHTOKEN = 'YOUR_NGROK_AUTHTOKEN'   # <-- paste your token here

ngrok.set_auth_token(NGROK_AUTHTOKEN)

# Kill any existing tunnels
ngrok.kill()

# Open a tunnel on port 5000
public_url = ngrok.connect(5000, bind_tls=True).public_url
print('=' * 60)
print(f'  Colab OCR Server is LIVE')
print(f'  URL: {public_url}')
print()
print(f'  Copy this URL into Flutter:')
print(f'  lib/configs/ocr_config.dart → colabUrl = \"{public_url}\"')
print('=' * 60)

# Run Flask (blocking — keep this cell running for the server to stay alive)
app.run(port=5000)
"""
