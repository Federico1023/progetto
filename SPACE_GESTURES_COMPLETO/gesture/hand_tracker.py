"""
Legge la mano dalla webcam e la manda a Godot via UDP (porta 4242).
Di solito lo avvia Godot da solo. A mano: python hand_tracker.py

Installazione:
    python -m pip install opencv-python "mediapipe==0.10.14"
Premi Q nella finestra di anteprima per uscire.
"""
import json
import os
import socket
import sys
import time

import cv2
import mediapipe as mp

HOST, PORT = "127.0.0.1", 4242
CAMERA_INDEX = 0
MARGIN = 0.12            # ignora il 12% dei bordi della webcam
PINCH_THRESHOLD = 0.35   # distanza massima pollice-indice per considerare il pizzico attivo
SHOW_PREVIEW = True      # False = nessuna finestra, il tracker lavora in silenzio
WINDOW_NAME = "Hand tracker (Q per uscire)"

mp_hands = mp.solutions.hands
mp_draw = mp.solutions.drawing_utils


def dist(a, b):
    return ((a.x - b.x) ** 2 + (a.y - b.y) ** 2) ** 0.5


def remap(v):
    return min(max((v - MARGIN) / (1 - 2 * MARGIN), 0.0), 1.0)


def is_fist(lm):
    wrist = lm[0]
    folded = 0
    for tip, pip in ((8, 6), (12, 10), (16, 14), (20, 18)):
        if dist(lm[tip], wrist) < dist(lm[pip], wrist):
            folded += 1
    return folded == 4


def process_alive(pid):
    """True se il processo con questo PID (il gioco) è ancora aperto."""
    if os.name == "nt":
        import ctypes
        kernel32 = ctypes.windll.kernel32
        handle = kernel32.OpenProcess(0x00100000, False, pid)  # SYNCHRONIZE
        if not handle:
            return False
        alive = kernel32.WaitForSingleObject(handle, 0) == 0x102  # WAIT_TIMEOUT
        kernel32.CloseHandle(handle)
        return alive
    try:
        os.kill(pid, 0)
        return True
    except OSError:
        return False


def main():
    # Godot passa il proprio PID: se il gioco si chiude, chiudiamo anche il tracker
    parent_pid = int(sys.argv[1]) if len(sys.argv) > 1 and sys.argv[1].isdigit() else None

    sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    cap = cv2.VideoCapture(CAMERA_INDEX)
    if not cap.isOpened():
        print("Webcam non trovata")
        return

    if SHOW_PREVIEW:
        cv2.namedWindow(WINDOW_NAME, cv2.WINDOW_NORMAL)
        cv2.resizeWindow(WINDOW_NAME, 320, 240)   # anteprima piccola
        cv2.moveWindow(WINDOW_NAME, 0, 0)         # in alto a sinistra
        try:
            cv2.setWindowProperty(WINDOW_NAME, cv2.WND_PROP_TOPMOST, 1)
        except cv2.error:
            pass

    last_check = time.time()
    shown = False

    with mp_hands.Hands(
        max_num_hands=1,
        min_detection_confidence=0.6,
        min_tracking_confidence=0.6,
    ) as hands:
        while True:
            if parent_pid and time.time() - last_check > 1.0:
                last_check = time.time()
                if not process_alive(parent_pid):
                    break

            ok, frame = cap.read()
            if not ok:
                break
            frame = cv2.flip(frame, 1)
            result = hands.process(cv2.cvtColor(frame, cv2.COLOR_BGR2RGB))

            if result.multi_hand_landmarks:
                hand = result.multi_hand_landmarks[0]
                lm = hand.landmark

                palm = [lm[i] for i in (0, 5, 9, 13, 17)]
                x = sum(p.x for p in palm) / len(palm)
                y = sum(p.y for p in palm) / len(palm)

                hand_size = dist(lm[0], lm[9]) or 1e-6
                pinch_dist = dist(lm[4], lm[8]) / hand_size

                data = {
                    "found": True,
                    "x": remap(x),
                    "y": remap(y),
                    "pinch": bool(pinch_dist < PINCH_THRESHOLD),
                    "fist": is_fist(lm),
                }
                mp_draw.draw_landmarks(frame, hand, mp_hands.HAND_CONNECTIONS)
            else:
                data = {
                    "found": False,
                    "x": 0.5,
                    "y": 0.5,
                    "pinch": False,
                    "fist": False,
                }

            sock.sendto(json.dumps(data).encode(), (HOST, PORT))

            if SHOW_PREVIEW:
                cv2.imshow(WINDOW_NAME, frame)
                shown = True
                if cv2.waitKey(1) & 0xFF in (ord("q"), ord("Q")):
                    break
                # finestra chiusa con la X
                if shown and cv2.getWindowProperty(WINDOW_NAME, cv2.WND_PROP_VISIBLE) < 1:
                    break

    cap.release()
    cv2.destroyAllWindows()


if __name__ == "__main__":
    main()