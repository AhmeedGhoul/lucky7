import {
  compareParticipants,
  inMonth,
  ListedParticipant,
  programmeCounts,
  programmeGroupOf,
} from './list-filters';

const p = (over: Partial<ListedParticipant>): ListedParticipant => ({
  direction: 'OGX',
  category: 'OGV',
  dateApproved: null,
  dateRealized: null,
  fullName: 'Test',
  ...over,
});

describe('Operations list filters (V11)', () => {
  it('month: OGX by approval date, ICX by realization date, in Tunis time', () => {
    const ogx = p({ dateApproved: new Date('2026-11-05T10:00:00Z') });
    expect(inMonth(ogx, '2026-11')).toBe(true);
    expect(inMonth(ogx, '2026-10')).toBe(false);
    // 23:30 UTC on 31 October is already 1 November in Tunis.
    expect(
      inMonth(p({ dateApproved: new Date('2026-10-31T23:30:00Z') }), '2026-11'),
    ).toBe(true);
    const icx = p({
      direction: 'ICX',
      category: 'IGV',
      dateApproved: new Date('2026-09-01T10:00:00Z'),
      dateRealized: new Date('2026-11-02T10:00:00Z'),
    });
    expect(inMonth(icx, '2026-11')).toBe(true);
    expect(inMonth(icx, '2026-09')).toBe(false);
    expect(inMonth(p({}), '2026-11')).toBe(false); // no date: never in a month
  });

  it('programme groups: GV, GT (GTa + GTe) and unknown', () => {
    expect(programmeGroupOf('OGV')).toBe('GV');
    expect(programmeGroupOf('IGV')).toBe('GV');
    for (const c of ['OGTA', 'OGTE', 'IGTA', 'IGTE'] as const)
      expect(programmeGroupOf(c)).toBe('GT');
    expect(programmeGroupOf(null)).toBe('UNKNOWN');
    expect(
      programmeCounts([
        p({ category: 'OGV' }),
        p({ category: 'OGTA' }),
        p({ category: 'OGTE' }),
        p({ category: null }),
      ]),
    ).toEqual({ GV: 1, GT: 2, UNKNOWN: 1 });
  });

  it('order: GTa before GTe (so the separators come out right), newest first, then name', () => {
    const rows = [
      p({
        category: 'OGTE',
        fullName: 'E',
        dateApproved: new Date('2026-11-09'),
      }),
      p({
        category: 'OGTA',
        fullName: 'A old',
        dateApproved: new Date('2026-11-01'),
      }),
      p({
        category: null,
        fullName: 'Unknown',
        dateApproved: new Date('2026-11-10'),
      }),
      p({
        category: 'OGTA',
        fullName: 'A new',
        dateApproved: new Date('2026-11-08'),
      }),
      p({
        category: 'OGV',
        fullName: 'V',
        dateApproved: new Date('2026-11-02'),
      }),
    ];
    expect(rows.sort(compareParticipants).map((r) => r.fullName)).toEqual([
      'V',
      'A new',
      'A old',
      'E',
      'Unknown',
    ]);
  });
});
