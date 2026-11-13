import { buildWorkbook, moneyCell, safeSheetName } from './workbook';

describe('export workbook (pure)', () => {
  it('money: exact decimal strings become numbers only in the file; other values stay', () => {
    expect(moneyCell('798.180')).toBe(798.18);
    expect(moneyCell('-40.000')).toBe(-40);
    expect(moneyCell(null)).toBeNull();
    expect(moneyCell('to be set')).toBe('to be set');
  });

  it('sheet names fit Excel rules', () => {
    expect(safeSheetName('P&L / March?')).toBe('P&L   March ');
    expect(safeSheetName('x'.repeat(40))).toHaveLength(31);
  });

  it('one sheet per spec: red header row, money columns with 3 decimals, frozen header', () => {
    const wb = buildWorkbook(
      [
        {
          name: 'Transactions',
          columns: [
            { key: 'date', header: 'Date' },
            { key: 'amount', header: 'Amount (TND)', money: true },
          ],
          rows: [
            { date: '2026-11-02', amount: '250.000' },
            { date: '2026-11-03', amount: '0.500' },
          ],
        },
        {
          name: 'Summary',
          intro: ['Lucky7 data export', 'Period'],
          columns: [{ key: 'item', header: 'Item' }],
          rows: [{ item: 'Revenue' }],
        },
      ],
      { creator: 'Lucky7', created: new Date('2026-11-13T10:00:00Z') },
    );
    const tx = wb.getWorksheet('Transactions')!;
    expect(tx.getCell('A1').value).toBe('Date');
    expect(tx.getCell('B2').value).toBe(250);
    expect(tx.getCell('B3').value).toBe(0.5);
    expect(tx.getColumn(2).numFmt).toBe('#,##0.000');
    expect(tx.views[0]).toMatchObject({ state: 'frozen', ySplit: 1 });
    const sum = wb.getWorksheet('Summary')!;
    expect(sum.getCell('A1').value).toBe('Lucky7 data export');
    expect(sum.getCell('A4').value).toBe('Item'); // header after the intro and a blank line
    expect(sum.getCell('A5').value).toBe('Revenue');
  });
});
