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
