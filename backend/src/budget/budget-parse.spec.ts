import {
  amountOf,
  BudgetFileError,
  monthOf,
  normalizeName,
  parseBudgetTable,
  rowsFromPdfLines,
  termMonth,
} from './budget-parse';

const accounts = [
  { id: 'igv', name: 'LC | Direct Revenue: iGV Partner Fee' },
  { id: 'ogta', name: 'LC | Direct Revenue: oGTa Program Fee' },
  { id: 'fixed', name: 'LC | Entity Affiliation Fee Costs: Fixed Payment' },
  { id: 'bank', name: 'LC | Bank Fees' },
];

/** The layout of the AIESEC budget template (code, name, Feb…Aug, total rows). */
const table = [
  [
    'GFB Code',
    'Input Budgeted Data in the Table',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
  ],
  [
    '7001-EX-RV-LC',
    'LC | Direct Revenue: iGV Partner Fee',
    2100,
    700,
    3500,
    1750,
    5950,
    22750,
    7000,
  ],
  // Double space and trailing space, as in the real file.
  [
    '7013-EX-RV-LC',
    'LC | Direct Revenue: oGTa  Program Fee ',
    1520,
    1750,
    1750,
    1470,
    480,
    760,
    1040,
  ],
  [
    '8207-IN-CO-LC',
    'LC | Entity Affiliation Fee Costs: Fixed Payment',
    798.18,
    798.18,
    798.18,
    798.18,
    798.18,
    798.18,
    798.18,
  ],
  ['8001-FN-CO-LC', 'LC | Bank Fees', 75, 100, null, '75', 50, 50, 50],
  ['9999-XX-XX-LC', 'LC | Something not in our chart', 10, 0, 0, 0, 0, 0, 0],
  [null, null, 'LC accounts are filled', 'LC accounts are filled'],
  [null, 'LC Revenue', 29230, 12330, 24760, 9950, 22530, 45260, 21670],
  [
    null,
    'LC Costs',
    20657.18,
    9428.18,
    17892.18,
    8872.18,
    24598.18,
    43684.18,
    26074.18,
  ],
  [
    null,
    'PnL',
    8572.82,
    2901.8199999999997,
    6867.82,
    1077.82,
    -2068.18,
    1575.82,
    -4404.18,
  ],
];

describe('budget file reader (pure)', () => {
  it('months: short, long, French and ISO names', () => {
    expect(monthOf('Feb')).toBe(2);
    expect(monthOf('February')).toBe(2);
    expect(monthOf('Févr.')).toBe(2);
    expect(monthOf('Août')).toBe(8);
    expect(monthOf('2026-09')).toBe(9);
    expect(monthOf('Input Budgeted Data in the Table')).toBeNull();
  });

  it('months belong to the term: February to December this year, January next year', () => {
    expect(termMonth(2, 2026)).toBe('2026-02');
    expect(termMonth(12, 2026)).toBe('2026-12');
    expect(termMonth(1, 2026)).toBe('2027-01');
  });

  it('amounts: numbers, blanks, spaces and comma decimals; exact to 3 decimals', () => {
    expect(amountOf(798.18)!.toFixed(3)).toBe('798.180');
    expect(amountOf(null)!.toFixed(3)).toBe('0.000');
    expect(amountOf('1 750,50')!.toFixed(3)).toBe('1750.500');
    expect(amountOf('1,750.50')!.toFixed(3)).toBe('1750.500');
    expect(amountOf('2 100 TND')!.toFixed(3)).toBe('2100.000');
    expect(amountOf('2,100')!.toFixed(3)).toBe('2100.000');
    expect(amountOf('1750,5')!.toFixed(3)).toBe('1750.500');
    expect(amountOf('1.750,500')!.toFixed(3)).toBe('1750.500');
    expect(amountOf('1.250.000')!.toFixed(3)).toBe('1250000.000');
    expect(amountOf('abc')).toBeNull();
  });

  it('names match the Chart of Accounts whatever the spacing and case', () => {
    expect(normalizeName('LC | Direct Revenue: oGTa  Program Fee ')).toBe(
      normalizeName('lc|direct revenue:ogta program fee'),
    );
  });

  it('the template: one line per account, every month, unknown rows listed, totals skipped', () => {
    const r = parseBudgetTable(table, accounts, 2026);
    expect(r.months).toEqual([
      '2026-02',
      '2026-03',
      '2026-04',
      '2026-05',
      '2026-06',
      '2026-07',
      '2026-08',
    ]);
    expect(r.lines.map((l) => l.accountId)).toEqual([
      'igv',
      'ogta',
      'fixed',
      'bank',
    ]);
    expect(r.lines[0].amounts['2026-07']).toBe('22750.000');
    expect(r.lines[2].amounts['2026-02']).toBe('798.180');
    expect(r.lines[3].amounts['2026-04']).toBe('0.000'); // blank cell
    expect(r.lines[3].amounts['2026-05']).toBe('75.000'); // text cell
    expect(r.unmatched).toEqual([
      { row: 6, name: 'LC | Something not in our chart' },
    ]);
    expect(r.ignored).toEqual(['LC Revenue', 'LC Costs', 'PnL']);
  });

  it('clear errors: no month row, negative amount, the same account twice, nothing matched', () => {
    expect(() => parseBudgetTable([['a', 'b']], accounts, 2026)).toThrow(
      BudgetFileError,
    );
    expect(() =>
      parseBudgetTable(
        [
          ['', 'Feb', 'Mar'],
          ['LC | Bank Fees', -1, 0],
        ],
        accounts,
        2026,
      ),
    ).toThrow(/negative/);
    expect(() =>
      parseBudgetTable(
        [
          ['', 'Feb', 'Mar'],
          ['LC | Bank Fees', 1, 0],
          ['LC | Bank Fees', 2, 0],
        ],
        accounts,
        2026,
      ),
    ).toThrow(/twice/);
    expect(() =>
      parseBudgetTable(
        [
          ['', 'Feb', 'Mar'],
          ['Nothing', 1, 2],
        ],
        accounts,
        2026,
      ),
    ).toThrow(/No account/);
  });

  it('PDF lines become the same table (numbers right-aligned under the months)', () => {
    const rows = rowsFromPdfLines([
      ['GFB Code', 'Input Budgeted Data in the Table', 'Feb', 'Mar', 'Apr'],
      [
        '7001-EX-RV-LC',
        'LC | Direct Revenue:',
        'iGV Partner Fee',
        '2,100',
        '700',
        '3,500',
      ],
      ['8001-FN-CO-LC LC | Bank Fees', '75', '100'],
    ]);
    const r = parseBudgetTable(rows, accounts, 2026);
    expect(r.months).toEqual(['2026-02', '2026-03', '2026-04']);
    expect(r.lines[0]).toMatchObject({
      accountId: 'igv',
      amounts: {
        '2026-02': '2100.000',
        '2026-03': '700.000',
        '2026-04': '3500.000',
      },
    });
    // A shorter row lines up with the last months.
    expect(r.lines[1].amounts).toEqual({
      '2026-02': '0.000',
      '2026-03': '75.000',
      '2026-04': '100.000',
    });
  });
});
