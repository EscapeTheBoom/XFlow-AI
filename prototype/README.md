# Prototyp: Farberkennung aus Foto

Python/OpenCV-Prototyp, der aus einem Foto des X:Flow-Boards das 4x4-Raster ausliest.

```
pip install opencv-python-headless numpy
python detect.py FOTO.jpg [--debug AUSGABEORDNER]
python robustheit_test.py FOTO.jpg   # 40 zufällige Perspektiven/Belichtungen
```

## Pipeline
1. **Rahmen finden:** unbunte Pixel (S < 50) mit Otsu-Schwelle auf V ergeben den silbernen Rahmen. Die Spielfläche ist das größte annähernd quadratische Loch darin (Konturhierarchie, 4-Eck-Approximation).
2. **Entzerren:** Perspektivtransformation der vier Ecken auf 400x400 px.
3. **Raster:** gleichmäßig 4x4, ausgewertet werden nur die inneren 50 % jeder Zelle (Stege, Fünfeck-Relief am Rand, Restverzug fallen weg).
4. **Klassifikation:** Zelle ist *leer*, wenn < 30 % der Pixel farbig sind (S ≥ 90, V ≥ 70). Sonst Median-Hue gegen Prototypen: Rot 2, Orange 17, Grün 36, Cyan 93 (OpenCV-Hue 0–179).
5. **Unsicherheit:** Konfidenz aus Abstand zum nächsten vs. zweitnächsten Prototyp und Anteil passender Pixel, Schwelle 0,5. Zusätzlich wird ein Stein als `abweichend` markiert, wenn Sättigung oder Helligkeit > 25 % vom Median gleichfarbiger Steine abweicht (ab 3 Steinen).

## Ergebnis Referenzfoto
```
rot?     leer     leer     gruen
gruen    leer     leer     leer
leer     gruen    rot      leer
orange   rot      gruen    cyan
```
`rot?` oben links: Hue passt zu Rot, aber Sättigung 140 statt ~225–247 der anderen roten Steine.

## Grenzen
- Farbprototypen stammen aus einem einzigen Foto; Kunstlicht/Weißabgleich ist ungetestet.
- Orientierung wird nicht erkannt (Ecken nach Bildlage sortiert). Die Kopfzeile „X:FLOW“ könnte dafür dienen.
- Robustheitstest ist synthetisch (Verzerrung ±12 %, Belichtung), keine echten Zweitfotos.
