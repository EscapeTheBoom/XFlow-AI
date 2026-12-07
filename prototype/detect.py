"""X:Flow Farberkennung – Prototyp.

Pipeline: Rahmen finden -> Perspektive entzerren -> 4x4-Raster -> HSV-Klassifikation.
Aufruf: python detect.py FOTO [--debug OUTDIR]
"""
import argparse, json, sys
import cv2
import numpy as np

WORK = 1200          # Arbeitsauflösung (längere Kante)
WARP = 400           # Kantenlänge des entzerrten Spielfelds
# Farb-Prototypen in OpenCV-HSV (H 0..179). Werte aus dem Referenzfoto abgeleitet.
COLORS = {"rot": 2, "orange": 17, "gruen": 36, "cyan": 93}
MIN_SAT, MIN_VAL = 90, 70   # darunter gilt eine Zelle als leer (schwarze Mulde)


def order_corners(pts):
    pts = pts.reshape(4, 2).astype(np.float32)
    s, d = pts.sum(1), np.diff(pts, axis=1).ravel()
    return np.array([pts[s.argmin()], pts[d.argmin()], pts[s.argmax()], pts[d.argmax()]], np.float32)


def find_board(img):
    """Sucht die Spielfläche als Loch im silbernen Rahmen (graue Pixel, wenig Sättigung)."""
    hsv = cv2.cvtColor(img, cv2.COLOR_BGR2HSV)
    # Helligkeitsschwelle per Otsu über die unbunten Pixel: trennt silbernen Rahmen
    # von schwarzen Mulden, unabhängig von Belichtung
    gray_px = hsv[..., 2][hsv[..., 1] < 50]
    vthr, _ = cv2.threshold(gray_px.reshape(-1, 1), 0, 255, cv2.THRESH_BINARY + cv2.THRESH_OTSU)
    silver = ((hsv[..., 1] < 50) & (hsv[..., 2] > vthr)).astype(np.uint8) * 255
    silver = cv2.morphologyEx(silver, cv2.MORPH_CLOSE, np.ones((7, 7), np.uint8))
    contours, hier = cv2.findContours(silver, cv2.RETR_CCOMP, cv2.CHAIN_APPROX_SIMPLE)
    h, w = img.shape[:2]
    best, best_score = None, 0
    for i, c in enumerate(contours):
        if hier[0][i][3] < 0:          # nur Löcher (Kinder einer Außenkontur)
            continue
        area = cv2.contourArea(c)
        if area < 0.03 * h * w:
            continue
        hull = cv2.convexHull(c)
        approx = cv2.approxPolyDP(hull, 0.03 * cv2.arcLength(hull, True), True)
        if len(approx) != 4:
            continue
        x, y, bw, bh = cv2.boundingRect(approx)
        aspect = min(bw, bh) / max(bw, bh)
        fill = area / cv2.contourArea(approx)
        score = area * aspect * fill
        if aspect > 0.7 and fill > 0.8 and score > best_score:
            best, best_score = approx, score
    if best is None:
        raise RuntimeError("Spielfeld-Rahmen nicht gefunden")
    return order_corners(best)


def classify_cell(cell_hsv):
    h, s, v = [cell_hsv[..., i].astype(np.float32).ravel() for i in range(3)]
    colored = (s >= MIN_SAT) & (v >= MIN_VAL)
    frac = colored.mean()
    if frac < 0.3:
        return {"farbe": "leer", "konfidenz": round(float(1 - frac), 2), "anteil_farbig": round(float(frac), 2)}
    hue = h[colored]
    # zirkulärer Median-Ersatz: Rot-Bereich um 0/180 zusammenfalten
    hue = np.where(hue > 160, hue - 180, hue)
    mh = float(np.median(hue))
    dists = sorted((abs(mh - ref), name) for name, ref in COLORS.items())
    (d1, name), (d2, _) = dists[0], dists[1]
    margin = (d2 - d1) / (d2 + d1 + 1e-6)          # 0 = genau zwischen zwei Farben, 1 = eindeutig
    agree = float(np.mean(np.abs(hue - COLORS[name]) < 8))  # Anteil Pixel nahe Prototyp
    conf = round(float(min(margin, agree) * min(1.0, frac / 0.6)), 2)
    return {"farbe": name, "konfidenz": conf, "hue": round(mh, 1),
            "sat": int(np.median(s[colored])), "val": int(np.median(v[colored])),
            "anteil_farbig": round(float(frac), 2)}


def analyse(path, debug=None):
    img = cv2.imread(path)
    if img is None:
        raise RuntimeError(f"Bild nicht lesbar: {path}")
    scale = WORK / max(img.shape[:2])
    img = cv2.resize(img, None, fx=scale, fy=scale, interpolation=cv2.INTER_AREA)
    corners = find_board(img)
    dst = np.float32([[0, 0], [WARP, 0], [WARP, WARP], [0, WARP]])
    M = cv2.getPerspectiveTransform(corners, dst)
    warp = cv2.warpPerspective(img, M, (WARP, WARP))
    hsv = cv2.cvtColor(warp, cv2.COLOR_BGR2HSV)
    step, grid, cells = WARP / 4, [], []
    for r in range(4):
        row = []
        for c in range(4):
            # nur die inneren 50 % der Zelle auswerten (Stege, Ränder, Verzug ausblenden)
            y0, y1 = int((r + .25) * step), int((r + .75) * step)
            x0, x1 = int((c + .25) * step), int((c + .75) * step)
            res = classify_cell(hsv[y0:y1, x0:x1])
            res["unsicher"] = bool(res["konfidenz"] < 0.5)
            res.update(zeile=r, spalte=c)
            cells.append(res)
            row.append(res["farbe"] + ("?" if res["unsicher"] else ""))
        grid.append(row)
    # Ausreißer: gleiche Farbklasse, aber deutlich andere Sättigung/Helligkeit als die übrigen
    # (z. B. abweichender Farbton eines Steins oder Schatten) -> als unsicher markieren
    for name in COLORS:
        peers = [x for x in cells if x["farbe"] == name]
        if len(peers) < 3:      # erst ab 3 Steinen ist ein Median als Referenz belastbar
            continue
        ms = np.median([y["sat"] for y in peers]); mv = np.median([y["val"] for y in peers])
        for x in peers:
            if abs(x["sat"] - ms) > 0.25 * ms or abs(x["val"] - mv) > 0.25 * mv:
                x["abweichend"] = True
                x["unsicher"] = True
                grid[x["zeile"]][x["spalte"]] = x["farbe"] + "?"
    if debug:
        dbg = img.copy()
        cv2.polylines(dbg, [corners.astype(int)], True, (255, 0, 255), 3)
        cv2.imwrite(f"{debug}/1_rahmen.jpg", dbg)
        vis = warp.copy()
        for res in cells:
            r, c = res["zeile"], res["spalte"]
            cv2.rectangle(vis, (int((c + .25) * step), int((r + .25) * step)),
                          (int((c + .75) * step), int((r + .75) * step)),
                          (0, 0, 255) if res["unsicher"] else (255, 255, 255), 2)
            cv2.putText(vis, f"{res['farbe'][:4]} {res['konfidenz']:.2f}", (int(c * step + 6), int(r * step + 18)),
                        cv2.FONT_HERSHEY_SIMPLEX, 0.45, (255, 255, 255), 1, cv2.LINE_AA)
        for i in range(1, 4):
            cv2.line(vis, (int(i * step), 0), (int(i * step), WARP), (255, 0, 255), 1)
            cv2.line(vis, (0, int(i * step)), (WARP, int(i * step)), (255, 0, 255), 1)
        cv2.imwrite(f"{debug}/2_raster.jpg", vis)
    return {"raster": grid, "zellen": cells, "ecken": (corners / scale).round(1).tolist()}


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("foto")
    ap.add_argument("--debug")
    a = ap.parse_args()
    out = analyse(a.foto, a.debug)
    for row in out["raster"]:
        print(" ".join(f"{x:8}" for x in row))
    json.dump(out, sys.stdout if not a.debug else open(f"{a.debug}/ergebnis.json", "w"), ensure_ascii=False, indent=1)
