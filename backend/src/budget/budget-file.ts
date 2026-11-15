import type * as ExcelJS from 'exceljs';
import { BudgetFileError, Cell, rowsFromPdfLines } from './budget-parse';

/**
 * V32: the Excel library (~200 files with jszip) loads on first use, not at start-up, so the
 * server wakes faster on Cloud Run.
 */
function excel(): typeof ExcelJS {
  // eslint-disable-next-line @typescript-eslint/no-require-imports
  return require('exceljs') as typeof ExcelJS;
}

/** What a budget upload may be: an Excel workbook (.xlsx) or a PDF of the same table. */
export type BudgetFileKind = 'xlsx' | 'pdf';

/** By the file's first bytes (never by its name alone). */
export function budgetFileKind(buffer: Buffer): BudgetFileKind | null {
  if (buffer.subarray(0, 4).toString('latin1') === '%PDF') return 'pdf';
  // .xlsx is a ZIP file: "PK\x03\x04".
  if (
    buffer[0] === 0x50 &&
    buffer[1] === 0x4b &&
    buffer[2] === 0x03 &&
    buffer[3] === 0x04
  )
    return 'xlsx';
  return null;
}

/** The first sheet as a grid of plain values (formulas → their last computed result). */
export async function rowsFromXlsx(buffer: Buffer): Promise<Cell[][]> {
  const wb = new (excel().Workbook)();
  try {
    await wb.xlsx.load(
      buffer.buffer.slice(
        buffer.byteOffset,
        buffer.byteOffset + buffer.length,
      ) as ArrayBuffer,
    );
  } catch {
    throw new BudgetFileError('This Excel file could not be read.');
  }
  // The sheet with the most rows is the budget (templates sometimes add a cover sheet).
  const ws = [...wb.worksheets].sort((a, b) => b.rowCount - a.rowCount)[0];
  if (!ws) throw new BudgetFileError('This Excel file has no sheet.');
  const rows: Cell[][] = [];
  ws.eachRow({ includeEmpty: true }, (row, n) => {
    const cells: Cell[] = [];
    row.eachCell({ includeEmpty: true }, (cell, c) => {
      cells[c - 1] = plain(cell.value);
    });
    rows[n - 1] = cells;
  });
  return rows.map((r) => r ?? []);
}

function plain(v: ExcelJS.CellValue): Cell {
  if (v == null) return null;
  if (typeof v === 'number' || typeof v === 'string') return v;
  if (typeof v === 'boolean') return String(v);
  if (v instanceof Date) return v.toISOString().slice(0, 10);
  if (typeof v === 'object') {
    if ('result' in v) return plain(v.result); // formula
    if ('richText' in v) return v.richText.map((t) => t.text).join('');
    if ('text' in v) return String(v.text); // hyperlink
  }
  return null;
}

/** Every page's text pieces, grouped into lines by height and read left to right. */
export async function rowsFromPdf(buffer: Buffer): Promise<Cell[][]> {
  const pdfjs = await import('pdfjs-dist/legacy/build/pdf.mjs');
  let doc: Awaited<ReturnType<typeof pdfjs.getDocument>['promise']>;
  try {
    doc = await pdfjs.getDocument({
      data: new Uint8Array(buffer),
      isEvalSupported: false,
      useSystemFonts: false,
    }).promise;
  } catch {
    throw new BudgetFileError('This PDF could not be read.');
  }
  const lines: string[][] = [];
  for (let p = 1; p <= doc.numPages; p++) {
    const page = await doc.getPage(p);
    const content = await page.getTextContent();
    const byY = new Map<number, { x: number; s: string }[]>();
    for (const item of content.items) {
      if (!('str' in item) || item.str.trim() === '') continue;
      const t = item.transform as number[]; // [a, b, c, d, x, y]
      const y = Math.round(t[5] / 3); // pieces within ~3pt are one line
      const x = t[4];
      if (!byY.has(y)) byY.set(y, []);
      byY.get(y)!.push({ x, s: item.str });
    }
    [...byY.entries()]
      .sort((a, b) => b[0] - a[0]) // top of the page first
      .forEach(([, pieces]) =>
        lines.push(pieces.sort((a, b) => a.x - b.x).map((q) => q.s)),
      );
  }
  await doc.destroy();
  if (lines.length === 0)
    throw new BudgetFileError(
      'This PDF has no text (a scanned picture?). Export the budget from Excel as PDF, or upload the Excel file.',
    );
  return rowsFromPdfLines(lines);
}
