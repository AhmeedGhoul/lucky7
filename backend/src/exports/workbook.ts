import type * as ExcelJS from 'exceljs';

/**
 * V32: the Excel library (~200 files with jszip) loads on first use, not at start-up, so the
 * server wakes faster on Cloud Run.
 */
function excel(): typeof ExcelJS {
  // eslint-disable-next-line @typescript-eslint/no-require-imports
  return require('exceljs') as typeof ExcelJS;
}

/**
 * Pure Excel writer for the data export. Money comes in as exact decimal strings ("798.180")
 * and is written as an Excel number with 3 decimals only here, at the file boundary
 * (assumption A36): Excel stores every number as a double, and people need to sum columns.
 * Nothing in the app ever reads these numbers back.
 */
export type CellValue = string | number | boolean | null | undefined;

export interface SheetColumn {
  key: string;
  header: string;
  width?: number;
  /** A decimal string: written as a number with 3 decimals ("#,##0.000"). */
  money?: boolean;
}

export interface SheetSpec {
  name: string;
  columns: SheetColumn[];
  rows: Record<string, CellValue>[];
  /** Optional lines above the table (title, period, notes). */
  intro?: string[];
}

const RED = 'FFC8102E';
const INK = 'FF16130F';
const PAPER = 'FFF7F2E7';

/** "1234.500" → 1234.5 for the cell; anything else is kept as text. */
export function moneyCell(v: CellValue): CellValue {
  if (typeof v !== 'string' || !/^-?\d+(\.\d+)?$/.test(v)) return v;
  return Number(v);
}

/** Excel limits sheet names to 31 characters and forbids : \ / ? * [ ]. */
export function safeSheetName(name: string): string {
  return name.replace(/[:\\/?*[\]]/g, ' ').slice(0, 31);
}

export function buildWorkbook(
  sheets: SheetSpec[],
  meta: { creator: string; created: Date },
): ExcelJS.Workbook {
  const wb = new (excel().Workbook)();
  wb.creator = meta.creator;
  wb.created = meta.created;
  for (const spec of sheets) {
    const ws = wb.addWorksheet(safeSheetName(spec.name), {
      properties: { tabColor: { argb: RED } },
    });
    const intro = spec.intro ?? [];
    intro.forEach((line, i) => {
      const cell = ws.getCell(i + 1, 1);
      cell.value = line;
      cell.font =
        i === 0
          ? { bold: true, size: 14, color: { argb: RED } }
          : { color: { argb: INK } };
    });
    const headerRow = intro.length > 0 ? intro.length + 2 : 1;
    spec.columns.forEach((c, i) => {
      const col = ws.getColumn(i + 1);
      col.width = c.width ?? Math.max(12, c.header.length + 4);
      if (c.money) col.numFmt = '#,##0.000';
      const cell = ws.getCell(headerRow, i + 1);
      cell.value = c.header;
      cell.font = { bold: true, color: { argb: 'FFFFFFFF' } };
      cell.fill = { type: 'pattern', pattern: 'solid', fgColor: { argb: RED } };
      cell.border = { bottom: { style: 'medium', color: { argb: INK } } };
      cell.alignment = { vertical: 'middle' };
    });
    spec.rows.forEach((row, r) => {
      spec.columns.forEach((c, i) => {
        const cell = ws.getCell(headerRow + 1 + r, i + 1);
        const v = row[c.key];
        cell.value = (c.money ? moneyCell(v) : v) ?? null;
        if (r % 2 === 1)
          cell.fill = {
            type: 'pattern',
            pattern: 'solid',
            fgColor: { argb: PAPER },
          };
      });
    });
    if (spec.columns.length > 0) {
      ws.views = [{ state: 'frozen', ySplit: headerRow }];
      ws.autoFilter = {
        from: { row: headerRow, column: 1 },
        to: {
          row: headerRow + Math.max(spec.rows.length, 1),
          column: spec.columns.length,
        },
      };
    }
  }
  return wb;
}
