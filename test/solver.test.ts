import { describe, expect, it } from "vitest";
import { countSolutions, Grid, isValidSolution, solve } from "../src/solver";

const _ = null;

const SOLVED: Grid = [
  [0, 1, 2, 3],
  [2, 3, 0, 1],
  [1, 0, 3, 2],
  [3, 2, 1, 0],
];

/** Prüft Grundregeln unabhängig vom Solver. */
function checkRules(g: Grid, boxes = true) {
  const groups: number[][] = [];
  for (let i = 0; i < 4; i++) {
    groups.push(g[i] as number[]);
    groups.push(g.map((row) => row[i] as number));
  }
  if (boxes) {
    for (const br of [0, 2]) for (const bc of [0, 2]) {
      groups.push([g[br][bc], g[br][bc + 1], g[br + 1][bc], g[br + 1][bc + 1]] as number[]);
    }
  }
  for (const grp of groups) expect([...grp].sort()).toEqual([0, 1, 2, 3]);
}

function givensKept(puzzle: Grid, sol: Grid) {
  puzzle.forEach((row, r) => row.forEach((v, c) => v !== null && expect(sol[r][c]).toBe(v)));
}

describe("solve – eindeutige Rätsel", () => {
  it("löst ein eindeutiges Rätsel mit nur 5 Vorgaben und behält sie", () => {
    const puzzle: Grid = [
      [_, _, _, 3],
      [_, _, 0, _],
      [_, 0, _, _],
      [_, 2, 1, _],
    ];
    const res = solve(puzzle);
    expect(res.status).toBe("unique");
    if (res.status !== "unique") return;
    checkRules(res.solution);
    givensKept(puzzle, res.solution);
  });

  it("gibt ein vollständiges gültiges Grid unverändert zurück", () => {
    const res = solve(SOLVED);
    expect(res).toEqual({ status: "unique", solution: SOLVED });
  });

  it("löst ein Rätsel mit nur einem fehlenden Feld", () => {
    const puzzle = SOLVED.map((r) => r.slice());
    puzzle[2][2] = null;
    const res = solve(puzzle);
    expect(res.status).toBe("unique");
    if (res.status === "unique") expect(res.solution[2][2]).toBe(3);
  });

  it("verändert das Eingabe-Grid nicht", () => {
    const puzzle: Grid = [
      [_, _, _, 3],
      [_, _, 0, _],
      [_, 0, _, _],
      [_, 2, 1, _],
    ];
    const copy = JSON.stringify(puzzle);
    solve(puzzle);
    expect(JSON.stringify(puzzle)).toBe(copy);
  });
});

describe("solve – Mehrdeutigkeit", () => {
  it("leeres Grid ist mehrdeutig, liefert zwei verschiedene gültige Lösungen", () => {
    const empty: Grid = Array.from({ length: 4 }, () => [_, _, _, _]);
    const res = solve(empty);
    expect(res.status).toBe("multiple");
    if (res.status !== "multiple") return;
    const [a, b] = res.solutions;
    checkRules(a);
    checkRules(b);
    expect(a).not.toEqual(b);
  });

  it("erkennt mehrdeutige Rätsel mit vielen Vorgaben (tauschbares Rechteck)", () => {
    // 12 Vorgaben, aber Farben 0/2 in Zeilen 0,1 × Spalten 0,2 sind vertauschbar.
    const puzzle = SOLVED.map((r) => r.slice());
    puzzle[0][0] = null;
    puzzle[0][2] = null;
    puzzle[1][0] = null;
    puzzle[1][2] = null;
    const res = solve(puzzle);
    expect(res.status).toBe("multiple");
    if (res.status !== "multiple") return;
    res.solutions.forEach((s) => {
      checkRules(s);
      givensKept(puzzle, s);
    });
    expect(countSolutions(puzzle)).toBe(2);
  });

  it("findet genau 288 Lösungen im leeren 4x4 mit Boxen", () => {
    const empty: Grid = Array.from({ length: 4 }, () => [_, _, _, _]);
    expect(countSolutions(empty)).toBe(288);
  });

  it("findet genau 576 lateinische Quadrate ohne Box-Regel", () => {
    const empty: Grid = Array.from({ length: 4 }, () => [_, _, _, _]);
    expect(countSolutions(empty, { boxes: false })).toBe(576);
  });

  it("Box-Regel macht ein sonst mehrdeutiges Rätsel eindeutig", () => {
    const puzzle: Grid = [
      [_, _, _, 3],
      [_, _, 0, _],
      [_, 0, _, _],
      [_, 2, 1, _],
    ];
    expect(solve(puzzle, { boxes: true }).status).toBe("unique");
    expect(solve(puzzle, { boxes: false }).status).toBe("multiple");
  });
});

describe("solve – unlösbar und ungültig", () => {
  it("meldet widersprüchliche Vorgaben in einer Zeile als invalid", () => {
    const res = solve([
      [0, 0, _, _],
      [_, _, _, _],
      [_, _, _, _],
      [_, _, _, _],
    ]);
    expect(res.status).toBe("invalid");
  });

  it("meldet Konflikt in einer Spalte als invalid", () => {
    const res = solve([
      [1, _, _, _],
      [_, _, _, _],
      [1, _, _, _],
      [_, _, _, _],
    ]);
    expect(res.status).toBe("invalid");
  });

  it("meldet Box-Konflikt nur mit Box-Regel", () => {
    const g: Grid = [
      [2, _, _, _],
      [_, 2, _, _],
      [_, _, _, _],
      [_, _, _, _],
    ];
    expect(solve(g).status).toBe("invalid");
    expect(solve(g, { boxes: false }).status).toBe("multiple");
  });

  it("erkennt widerspruchsfreie, aber unlösbare Rätsel", () => {
    // Feld (0,0) hat keinen Kandidaten: Zeile hat 1,2 – Spalte hat 3 – Box hat 0.
    const res = solve([
      [_, 1, 2, _],
      [_, 0, _, _],
      [3, _, _, _],
      [_, _, _, _],
    ]);
    expect(res.status).toBe("none");
  });

  it.each([
    ["zu wenige Zeilen", [[0, 1, 2, 3]]],
    ["zu kurze Zeile", [[0, 1, 2], [_, _, _, _], [_, _, _, _], [_, _, _, _]]],
    ["Farbe außerhalb 0..3", [[4, _, _, _], [_, _, _, _], [_, _, _, _], [_, _, _, _]]],
    ["Kommazahl", [[1.5, _, _, _], [_, _, _, _], [_, _, _, _], [_, _, _, _]]],
  ])("lehnt ungültige Form ab: %s", (_name, grid) => {
    expect(solve(grid as Grid).status).toBe("invalid");
  });
});

describe("isValidSolution", () => {
  it("akzeptiert gültige Lösung", () => expect(isValidSolution(SOLVED)).toBe(true));
  it("lehnt unvollständiges Grid ab", () => {
    const g = SOLVED.map((r) => r.slice());
    g[0][0] = null;
    expect(isValidSolution(g)).toBe(false);
  });
  it("lehnt Grid mit Konflikt ab", () => {
    const g = SOLVED.map((r) => r.slice());
    g[0][0] = 1;
    expect(isValidSolution(g)).toBe(false);
  });
});

describe("Konsistenz über alle Lösungen", () => {
  it("jede Lösung mit genau einem entfernten Feld ist eindeutig lösbar", () => {
    for (let r = 0; r < 4; r++)
      for (let c = 0; c < 4; c++) {
        const p = SOLVED.map((row) => row.slice());
        p[r][c] = null;
        const res = solve(p);
        expect(res).toEqual({ status: "unique", solution: SOLVED });
      }
  });
});
