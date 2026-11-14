/**
 * AIESEC terms (V25): a term runs from 1 February to 31 January ("2026.27"). Each term is
 * judged on its own (P&L, budgets), but banks, cash and accounts simply carry on.
 */

/** The year the term containing [date] (YYYY-MM-DD) started in. */
export function termStartYear(date: string): number {
  const y = Number(date.slice(0, 4));
  return Number(date.slice(5, 7)) >= 2 ? y : y - 1;
}

/** "2026.27". */
export function termLabel(startYear: number): string {
  return `${startYear}.${String(startYear + 1).slice(2)}`;
}

export function termRange(startYear: number): { from: string; to: string } {
  return { from: `${startYear}-02-01`, to: `${startYear + 1}-01-31` };
}

/** Last day of a "YYYY-MM" month. */
export function monthEnd(month: string): string {
  const [y, m] = month.split('-').map(Number);
  const d = new Date(Date.UTC(y, m, 0)).getUTCDate();
  return `${month}-${String(d).padStart(2, '0')}`;
}

/**
 * The semester a budget's months describe: Semester 1 when it starts in the first half of the
 * term (February–July), Semester 2 otherwise. Dates are the first and last day of its months.
 */
export function semesterFor(
  months: string[],
  chosen?: 1 | 2,
): {
  label: string;
  startDate: string;
  endDate: string;
} {
  const sorted = [...months].sort();
  const first = sorted[0];
  const last = sorted[sorted.length - 1];
  const start = termStartYear(`${first}-01`);
  const n = chosen ?? semesterNumberOf(first);
  return {
    label: `Semester ${n} ${termLabel(start)}`,
    startDate: `${first}-01`,
    endDate: monthEnd(last),
  };
}

/** The semester a month starts: February–July = 1, August–January = 2. */
export function semesterNumberOf(month: string): 1 | 2 {
  const m = Number(month.slice(5, 7));
  return m >= 2 && m <= 7 ? 1 : 2;
}

/** 1 or 2 from a label ("Semester 2 2026.27"), else from its first month. */
export function semesterNumberFrom(label: string, startDate: string): 1 | 2 {
  const m = /semester\s*([12])/i.exec(label);
  return m ? (Number(m[1]) as 1 | 2) : semesterNumberOf(startDate.slice(0, 7));
}

/** Every "YYYY-MM" from the month of [from] to the month of [to], inclusive. */
export function monthsBetween(from: string, to: string): string[] {
  const out: string[] = [];
  let [y, m] = from.slice(0, 7).split('-').map(Number);
  const end = to.slice(0, 7);
  for (;;) {
    const key = `${y}-${String(m).padStart(2, '0')}`;
    if (key > end) break;
    out.push(key);
    m += 1;
    if (m > 12) {
      m = 1;
      y += 1;
    }
  }
  return out;
}
