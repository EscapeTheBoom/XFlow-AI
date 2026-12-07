# X:Flow AI

Mobile App, die ein 4x4 Farb-Sudoku mit 4 Farben per Foto erkennt und löst. Dieser Stand enthält den Löser-Kern in TypeScript.

## Regeln

Jede der 4 Farben genau einmal pro Zeile und Spalte. Die 2x2-Box-Regel ist standardmäßig aktiv und lässt sich mit `{ boxes: false }` abschalten.

## API

```ts
import { solve } from "./src";

const _ = null; // leeres Feld, Farben sind Indizes 0..3
const result = solve([
  [_, _, _, 3],
  [_, _, 0, _],
  [_, 0, _, _],
  [_, 2, 1, _],
]);
// result.status: "unique" | "multiple" | "none" | "invalid"
```

`multiple` liefert zwei verschiedene Beispiellösungen, `invalid` einen Grund (falsche Form oder doppelte Farbe in den Vorgaben).

## Entwicklung

```sh
npm install
npm test
npm run typecheck
```

## Farberkennung (Flutter-App)

`app/lib/src/vision/` liest das Raster aus einem Foto, in reinem Dart ohne OpenCV: Spielfläche als dunkles Raster im hellen Rahmen finden (Rahmenfarbe egal; Otsu-Schwelle auf der Helligkeit plus Nachbarschwellen), per Homographie entzerren, jede Zelle in ihren inneren 50 % per HSV und Chroma klassifizieren. Die Farbtöne werden je Foto kalibriert (Webcam: Orange erscheint gelblich bei Hue 30, Grün bei 41). Zellen mit geringer Konfidenz oder abweichender Sättigung/Helligkeit gegenüber Steinen gleicher Farbe werden als unsicher markiert (z. B. dunkelrote Steine, die als Rot zählen). `readBoard(image)!.toGrid()` geht direkt in `solve`.

Die Tests rendern synthetische Fotos. Ein echtes Foto lässt sich lokal prüfen, ohne es einzuchecken:

```powershell
$env:XFLOW_PHOTO = 'C:\pfad\foto.jpeg'; flutter test test/vision
```
