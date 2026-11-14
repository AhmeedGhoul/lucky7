import { Prisma } from '@prisma/client';

/**
 * Pure: reads a semester budget table (from Excel or PDF) into planned amounts per account and
 * month. The layout is the AIESEC budget template: one row per Chart of Accounts entry
 * ("LC | Direct Revenue: iGV Partner Fee"), one column per month ("Feb", "Mar", …), optional
 * code column, total rows at the bottom. Nothing is saved here: the app shows a preview first.
 */
export type Cell = string | number | null | undefined;

export interface KnownAccount {
  id: string;
  name: string;
}

export interface ParsedLine {
  accountId: string;
  name: string;
  /** 1-based row in the file, to point at it in the preview. */
  row: number;
  /** "YYYY-MM" → exact decimal string ("700.000"). Every month of the file is present. */
  amounts: Record<string, string>;
}

export interface ParsedBudget {
  months: string[];
  lines: ParsedLine[];
  /** Rows with numbers whose name matches no account (to fix in the file or ignore). */
  unmatched: { row: number; name: string }[];
  /** Total rows recognised and skipped ("LC Revenue", "LC Costs", "PnL", "Total"). */
  ignored: string[];
}

export class BudgetFileError extends Error {}

const MONTHS: Record<string, number> = {
  jan: 1,
  january: 1,
  janv: 1,
  janvier: 1,
  feb: 2,
  february: 2,
  fev: 2,
  fevr: 2,
  fevrier: 2,
  mar: 3,
  march: 3,
  mars: 3,
  apr: 4,
  april: 4,
  avr: 4,
  avril: 4,
  may: 5,
  mai: 5,
  jun: 6,
  june: 6,
  juin: 6,
  jul: 7,
  july: 7,
  juil: 7,
  juillet: 7,
  aug: 8,
  august: 8,
  aou: 8,
  aout: 8,
  sep: 9,
  sept: 9,
  september: 9,
  septembre: 9,
  oct: 10,
  october: 10,
  octobre: 10,
  nov: 11,
  november: 11,
  novembre: 11,
  dec: 12,
  december: 12,
  decembre: 12,
};

const TOTAL_ROW =
  /^(lc\s+)?(revenue|revenues|costs?|expenses?|pnl|p&l|p ?& ?l|total.*|net.*|result.*|sum.*)$/i;

/** Lower case, no accents, single spaces, no spaces around "|" and ":". */
export function normalizeName(s: string): string {
  return s
    .normalize('NFD')
    .replace(/[̀-ͯ]/g, '')
    .toLowerCase()
    .replace(/\s+/g, ' ')
    .replace(/\s*([|:])\s*/g, '$1')
    .trim();
}

/** The month number of a header cell ("Feb", "February", "Fév.", "2026-02"), or null. */
export function monthOf(cell: Cell): number | null {
  if (cell == null) return null;
  const s = String(cell).trim();
  const iso = /^\d{4}-(\d{2})(-\d{2})?$/.exec(s);
  if (iso) return Number(iso[1]);
  const key = normalizeName(s).replace(/[^a-z]/g, '');
  return MONTHS[key] ?? null;
}

/** A planned amount: a number, or a string like "1 750,50" / "1,750.50". Blank = 0. */
export function amountOf(cell: Cell): Prisma.Decimal | null {
  if (cell == null || cell === '') return new Prisma.Decimal(0);
  if (typeof cell === 'number') {
    if (!Number.isFinite(cell)) return null;
    return new Prisma.Decimal(String(cell)).toDecimalPlaces(3);
  }
  let s = cell.trim().replace(/\s|TND|DT/gi, ''); // \s also covers non-breaking spaces
  if (s === '' || s === '-') return new Prisma.Decimal(0);
  if (/^\(.*\)$/.test(s)) s = `-${s.slice(1, -1)}`;
  // Separators: with both "," and ".", the last one is the decimal ("1.750,50", "1,750.50").
  // A lone "," before exactly 3 digits groups thousands ("2,100" = 2100, as English Excel
  // exports it); before 1 or 2 digits it is a decimal comma ("1750,5").
  const lastComma = s.lastIndexOf(',');
  const lastDot = s.lastIndexOf('.');
  if (lastComma >= 0 && lastDot >= 0) {
    s =
      lastComma > lastDot
        ? s.replace(/\./g, '').replace(',', '.')
        : s.replace(/,/g, '');
  } else if (lastComma >= 0) {
    s = /^-?\d{1,3}(,\d{3})+$/.test(s)
      ? s.replace(/,/g, '')
      : s.replace(',', '.');
  } else if (/^-?\d{1,3}(\.\d{3}){2,}$/.test(s)) {
    s = s.replace(/\./g, ''); // "1.250.000"
  }
  if (!/^-?\d+(\.\d+)?$/.test(s)) return null;
  return new Prisma.Decimal(s).toDecimalPlaces(3);
}

/** "YYYY-MM" of a month number in the term that starts on 1 February [termStartYear]. */
export function termMonth(month: number, termStartYear: number): string {
  const year = month >= 2 ? termStartYear : termStartYear + 1;
  return `${year}-${String(month).padStart(2, '0')}`;
}

export function parseBudgetTable(
  rows: Cell[][],
  accounts: KnownAccount[],
  termStartYear: number,
): ParsedBudget {
  // 1. The header: the first row with at least two month names.
  const headerIndex = rows.findIndex(
    (r) => r.filter((c) => monthOf(c) !== null).length >= 2,
  );
  if (headerIndex < 0)
    throw new BudgetFileError(
      'No month columns found. The first row of the table must name the months (Feb, Mar, …).',
    );
  const header = rows[headerIndex];
  const monthCols: [number, string][] = [];
  header.forEach((c, i) => {
    const m = monthOf(c);
    if (m !== null) monthCols.push([i, termMonth(m, termStartYear)]);
  });
  const months = monthCols.map(([, m]) => m);
  if (new Set(months).size !== months.length)
    throw new BudgetFileError('A month appears twice in the header.');

  // 2. Accounts by normalised name, with and without the "LC |" prefix.
  const byName = new Map<string, KnownAccount>();
  for (const a of accounts) {
    const n = normalizeName(a.name);
    byName.set(n, a);
    byName.set(n.replace(/^lc\|/, ''), a);
  }
  const firstMonthCol = Math.min(...monthCols.map(([i]) => i));
  const find = (row: Cell[]): [KnownAccount | null, string] => {
    let label = '';
    for (let i = 0; i < firstMonthCol; i++) {
      const c = row[i];
      if (typeof c !== 'string' || c.trim() === '') continue;
      const hit = byName.get(normalizeName(c));
      if (hit) return [hit, c.trim()];
      if (c.trim().length > label.length) label = c.trim();
    }
    return [null, label];
  };

  // 3. One line per account row.
  const lines: ParsedLine[] = [];
  const unmatched: { row: number; name: string }[] = [];
  const ignored: string[] = [];
  const seen = new Set<string>();
  for (let r = headerIndex + 1; r < rows.length; r++) {
    const row = rows[r] ?? [];
    const [account, label] = find(row);
    const hasNumbers = monthCols.some(([i]) => row[i] != null && row[i] !== '');
    if (!account) {
      if (!label || !hasNumbers) continue; // blank row, or a note like "LC accounts are filled"
      if (TOTAL_ROW.test(normalizeName(label))) ignored.push(label);
      else unmatched.push({ row: r + 1, name: label });
      continue;
    }
    if (seen.has(account.id))
      throw new BudgetFileError(
        `"${account.name}" appears twice (row ${r + 1}).`,
      );
    seen.add(account.id);
    const amounts: Record<string, string> = {};
    for (const [i, m] of monthCols) {
      const v = amountOf(row[i]);
      if (v === null)
        throw new BudgetFileError(
          `Row ${r + 1} (${label}): "${String(row[i])}" is not an amount.`,
        );
      if (v.isNegative())
        throw new BudgetFileError(
          `Row ${r + 1} (${label}): a planned amount cannot be negative.`,
        );
      amounts[m] = v.toFixed(3);
    }
    lines.push({
      accountId: account.id,
      name: account.name,
      row: r + 1,
      amounts,
    });
  }
  if (lines.length === 0)
    throw new BudgetFileError(
      'No account of the Chart of Accounts was found. Check that the account names match the app.',
    );
  return { months, lines, unmatched, ignored };
}

/**
 * PDF text comes as loose pieces with positions. Rows are pieces at the same height, left to
 * right; a row's leading words are its name, its trailing numbers its months (right-aligned
 * under the month headers). Returns a table [parseBudgetTable] understands.
 */
export function rowsFromPdfLines(lines: string[][]): Cell[][] {
  const isNum = (s: string) => amountOf(s) !== null && /\d/.test(s);
  let monthCount = 0;
  const out: Cell[][] = [];
  for (const pieces of lines) {
    const cells = pieces.map((p) => p.trim()).filter(Boolean);
    if (cells.length === 0) continue;
    const months = cells.filter((c) => monthOf(c) !== null);
    if (monthCount === 0 && months.length >= 2) {
      monthCount = months.length;
      out.push(['', ...months]);
      continue;
    }
    let k = cells.length;
    while (k > 0 && isNum(cells[k - 1])) k--;
    const nums = cells.slice(k);
    const name = cells
      .slice(0, k)
      .join(' ')
      .replace(/^\d{4}-[A-Z]{2}-[A-Z]{2}-[A-Z]{2}\s*/, '');
    if (monthCount === 0) continue;
    const padded: Cell[] = Array<Cell>(
      Math.max(0, monthCount - nums.length),
    ).fill(null);
    out.push([name, ...padded, ...nums.slice(-monthCount)]);
  }
  return out;
}
