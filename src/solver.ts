/**
 * Backtracking-Solver für 4x4 Farb-Sudoku mit 4 Farben.
 *
 * Regeln: Jede Farbe genau einmal pro Zeile und Spalte; optional (Standard: an)
 * zusätzlich genau einmal pro 2x2-Box.
 */

export const SIZE = 4;
export const BOX = 2;

/** Farbindex 0..3. Die Zuordnung zu echten Farben (Rot, Grün, …) passiert außerhalb. */
export type Color = 0 | 1 | 2 | 3;
/** null = leeres Feld. */
export type Cell = Color | null;
export type Grid = Cell[][];
export type SolvedGrid = Color[][];

export interface SolveOptions {
  /** 2x2-Boxen als zusätzliche Bedingung. Standard: true. */
  boxes?: boolean;
}

export type SolveResult =
  | { status: "unique"; solution: SolvedGrid }
  /** Mindestens zwei Lösungen; zwei Beispiele werden mitgeliefert. */
  | { status: "multiple"; solutions: [SolvedGrid, SolvedGrid] }
  | { status: "none" }
  | { status: "invalid"; reason: string };

const ALL = (1 << SIZE) - 1;

function boxIndex(r: number, c: number): number {
  return Math.floor(r / BOX) * (SIZE / BOX) + Math.floor(c / BOX);
}

/** Prüft Form und Wertebereich. Liefert Fehlermeldung oder null. */
export function validateShape(grid: unknown): string | null {
  if (!Array.isArray(grid) || grid.length !== SIZE) return `Grid muss ${SIZE} Zeilen haben`;
  for (let r = 0; r < SIZE; r++) {
    const row = grid[r];
    if (!Array.isArray(row) || row.length !== SIZE) return `Zeile ${r} muss ${SIZE} Felder haben`;
    for (let c = 0; c < SIZE; c++) {
      const v = row[c];
      if (v === null) continue;
      if (!Number.isInteger(v) || v < 0 || v >= SIZE) return `Ungültiger Wert ${String(v)} in (${r},${c})`;
    }
  }
  return null;
}

/**
 * Zählt Lösungen bis `limit` und sammelt sie. Bitmasken je Zeile/Spalte/Box,
 * Feldwahl nach MRV (wenigste Kandidaten zuerst).
 */
function search(grid: Grid, boxes: boolean, limit: number): SolvedGrid[] | string {
  const rowMask = new Array<number>(SIZE).fill(0);
  const colMask = new Array<number>(SIZE).fill(0);
  const boxMask = new Array<number>(SIZE).fill(0);
  const work: Cell[][] = grid.map((row) => row.slice());
  const empties: [number, number][] = [];

  for (let r = 0; r < SIZE; r++) {
    for (let c = 0; c < SIZE; c++) {
      const v = work[r][c];
      if (v === null) {
        empties.push([r, c]);
        continue;
      }
      const bit = 1 << v;
      const b = boxIndex(r, c);
      if (rowMask[r] & bit) return `Farbe ${v} doppelt in Zeile ${r}`;
      if (colMask[c] & bit) return `Farbe ${v} doppelt in Spalte ${c}`;
      if (boxes && boxMask[b] & bit) return `Farbe ${v} doppelt in Box ${b}`;
      rowMask[r] |= bit;
      colMask[c] |= bit;
      boxMask[b] |= bit;
    }
  }

  const solutions: SolvedGrid[] = [];
  const candidates = (r: number, c: number) =>
    ALL & ~(rowMask[r] | colMask[c] | (boxes ? boxMask[boxIndex(r, c)] : 0));

  const recurse = (remaining: number): boolean => {
    if (remaining === 0) {
      solutions.push(work.map((row) => row.slice()) as SolvedGrid);
      return solutions.length >= limit;
    }
    // MRV: leeres Feld mit den wenigsten Kandidaten nach vorn holen.
    let best = -1;
    let bestCount = SIZE + 1;
    for (let i = 0; i < remaining; i++) {
      const [r, c] = empties[i];
      const n = popcount(candidates(r, c));
      if (n < bestCount) {
        best = i;
        bestCount = n;
        if (n === 0) return false;
      }
    }
    [empties[best], empties[remaining - 1]] = [empties[remaining - 1], empties[best]];
    const [r, c] = empties[remaining - 1];
    const b = boxIndex(r, c);
    let cand = candidates(r, c);
    while (cand) {
      const bit = cand & -cand;
      cand ^= bit;
      const v = (31 - Math.clz32(bit)) as Color;
      work[r][c] = v;
      rowMask[r] |= bit;
      colMask[c] |= bit;
      boxMask[b] |= bit;
      const stop = recurse(remaining - 1);
      rowMask[r] ^= bit;
      colMask[c] ^= bit;
      boxMask[b] ^= bit;
      work[r][c] = null;
      if (stop) return true;
    }
    return false;
  };

  recurse(empties.length);
  return solutions;
}

function popcount(x: number): number {
  let n = 0;
  while (x) {
    x &= x - 1;
    n++;
  }
  return n;
}

/** Löst das Rätsel und erkennt, ob es keine, genau eine oder mehrere Lösungen gibt. */
export function solve(grid: Grid, options: SolveOptions = {}): SolveResult {
  const shapeError = validateShape(grid);
  if (shapeError) return { status: "invalid", reason: shapeError };
  const result = search(grid, options.boxes ?? true, 2);
  if (typeof result === "string") return { status: "invalid", reason: result };
  if (result.length === 0) return { status: "none" };
  if (result.length === 1) return { status: "unique", solution: result[0] };
  return { status: "multiple", solutions: [result[0], result[1]] };
}

/** Zählt alle Lösungen (bis `limit`). Nützlich für Tests und Analyse. */
export function countSolutions(grid: Grid, options: SolveOptions = {}, limit = Infinity): number {
  const shapeError = validateShape(grid);
  if (shapeError) throw new Error(shapeError);
  const result = search(grid, options.boxes ?? true, limit);
  if (typeof result === "string") return 0;
  return result.length;
}

/** Prüft, ob ein vollständig gefülltes Grid alle Regeln erfüllt. */
export function isValidSolution(grid: Grid, options: SolveOptions = {}): boolean {
  if (validateShape(grid)) return false;
  if (grid.some((row) => row.some((v) => v === null))) return false;
  return countSolutions(grid, options, 1) === 1;
}
