"""
SPACE GESTURES - Webcam bridge
Elabora una singola mano localmente e invia a Godot solo x normalizzata e pinch.
Non salva immagini e non invia dati fuori dal PC.

Setup:
  py -3.11 -m venv .venv
  .venv\\Scripts\\activate
  pip install -r requirements.txt
  Metti hand_landmarker.task in questa cartella (vedi MODELLO.txt)
  python gesture_bridge.py
Premi ESC nella finestra webcam per uscire.
"""
import json
import socket
import time
from pathlib import Path

import cv2
import mediapipe as mp

HOST, PORT = "127.0.0.1", 4242
MODEL = Path(__file__).with_name("hand_landmarker.task")

def main():
    if not MODEL.exists():
        raise SystemExit("Modello mancante: leggi MODELLO.txt e copia hand_landmarker.task qui.")
    cap = cv2.VideoCapture(0, cv2.CAP_DSHOW)
    cap.set(cv2.CAP_PROP_FRAME_WIDTH, 320)
    cap.set(cv2.CAP_PROP_FRAME_HEIGHT, 240)
    if not cap.isOpened():
        raise SystemExit("Webcam non disponibile. Controlla i permessi o prova un'altra webcam.")
    sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    BaseOptions = mp.tasks.BaseOptions
    VisionRunningMode = mp.tasks.vision.RunningMode
    options = mp.tasks.vision.HandLandmarkerOptions(
        base_options=BaseOptions(model_asset_path=str(MODEL)),
        running_mode=VisionRunningMode.VIDEO,
        num_hands=1,
        min_hand_detection_confidence=0.55,
        min_hand_presence_confidence=0.50,
        min_tracking_confidence=0.50,
    )
    last_send = 0.0
    pinch_on = False
    try:
        with mp.tasks.vision.HandLandmarker.create_from_options(options) as landmarker:
            while True:
                ok, frame = cap.read()
                if not ok:
                    time.sleep(0.03)
                    continue
                frame = cv2.flip(frame, 1)
                rgb = cv2.cvtColor(frame, cv2.COLOR_BGR2RGB)
                mp_image = mp.Image(image_format=mp.ImageFormat.SRGB, data=rgb)
                timestamp = int(time.monotonic() * 1000)
                result = landmarker.detect_for_video(mp_image, timestamp)
                data = {"found": False, "x": 0.5, "pinch": False}
                if result.hand_landmarks:
                    lm = result.hand_landmarks[0]
                    # Landmarks: polso 0, pollice 4, indice 8, base medio 9.
                    raw_x = float(lm[9].x)
                    data["found"] = True
                    data["x"] = max(0.0, min(1.0, raw_x))
                    # Distanza normalizzata pinch; soglie con isteresi.
                    dx, dy = lm[4].x-lm[8].x, lm[4].y-lm[8].y
                    distance = (dx*dx + dy*dy) ** 0.5
                    if not pinch_on and distance < 0.055:
                        pinch_on = True
                    elif pinch_on and distance > 0.075:
                        pinch_on = False
                    data["pinch"] = pinch_on
                else:
                    pinch_on = False
                now = time.monotonic()
                if now - last_send >= 1.0/15.0:
                    sock.sendto(json.dumps(data, separators=(",", ":")).encode(), (HOST, PORT))
                    last_send = now
                cv2.putText(frame, "SPACE GESTURES | ESC per uscire", (8, 20),
                            cv2.FONT_HERSHEY_SIMPLEX, 0.45, (80, 230, 255), 1, cv2.LINE_AA)
                cv2.imshow("Space Gestures - Hand Tracking", frame)
                if cv2.waitKey(1) & 0xFF == 27:
                    break
    finally:
        cap.release()
        cv2.destroyAllWindows()
        sock.close()

if __name__ == "__main__":
    main()
