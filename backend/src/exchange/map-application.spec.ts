import { fixture } from '../../test/fake-gis';
import { GisApplication } from './gis.types';
import {
  isNegativeStatus,
  isStatusRegression,
  mapApplication,
  parseDuration,
  parseProgramme,
  REVIEW,
} from './map-application';

const rows = (name: string) =>
  (
    fixture(name) as {
      data: { allOpportunityApplication: { data: GisApplication[] } };
    }
  ).data.allOpportunityApplication.data;

describe('mapApplication (VP §4.3, §5.3, §6)', () => {
  it('maps an OGX row, including slot start and end dates', () => {
    const m = mapApplication(rows('ogx-page-1')[0], 'OGX')!;
    expect(m).toMatchObject({
      applicationId: '1001',
      gisPersonId: '501',
      fullName: 'Test Outgoing One',
      direction: 'OGX',
      programme: 'GV',
      category: 'OGV',
      duration: 'SHORT',
      gisStatus: 'approved',
      homeLc: 'Bardo',
      homeMc: 'Tunisia',
      hostLc: 'Lima',
      opportunityId: '91001',
      reviewReasons: [],
    });
    expect(m.dateApproved?.toISOString()).toBe('2026-11-02T10:00:00.000Z');
    expect(m.streamDate).toEqual(m.dateApproved);
    expect(m.slotStart?.toISOString().slice(0, 10)).toBe('2026-12-01');
    expect(m.slotEnd?.toISOString().slice(0, 10)).toBe('2027-01-15');
  });

  it('uses date_realized as the stream date for ICX, and keeps experience end', () => {
    const m = mapApplication(rows('icx-page-1')[0], 'ICX')!;
    expect(m.category).toBe('IGTA');
    expect(m.streamDate?.toISOString()).toBe('2026-11-02T09:00:00.000Z');
    expect(m.experienceEnd?.toISOString().slice(0, 10)).toBe('2027-01-01');
  });

  it.each([
    ['OGX', 'GTa', 'OGTA'],
    ['OGX', 'GTe', 'OGTE'],
    ['OGX', 'GV', 'OGV'],
    ['ICX', 'GTa', 'IGTA'],
    ['ICX', 'GTe', 'IGTE'],
    ['ICX', 'GV', 'IGV'],
  ] as const)('%s + %s -> %s', (direction, programme, category) => {
    const row = {
      ...rows('ogx-page-1')[0],
      opportunity: { programme: { short_name_display: programme } },
    };
    expect(mapApplication(row, direction)?.category).toBe(category);
  });

  it('reads durations case-insensitively, as given by GIS', () => {
    expect(parseDuration('short')).toBe('SHORT');
    expect(parseDuration('Mid')).toBe('MID');
    expect(parseDuration('medium')).toBe('MID'); // the value the real API sends
    expect(parseDuration('Medium')).toBe('MID');
    expect(parseDuration(' LONG ')).toBe('LONG');
    expect(parseDuration('flexible')).toBeNull();
    expect(parseProgramme('gte')).toBe('GTE');
    expect(parseProgramme('GX')).toBeNull();
  });

  it('flags unknown duration and programme instead of guessing', () => {
    const unknownDuration = mapApplication(rows('ogx-page-2')[1], 'OGX')!;
    expect(unknownDuration.duration).toBeNull();
    expect(unknownDuration.reviewReasons).toEqual([REVIEW.UNKNOWN_DURATION]);
    const unknownProgramme = mapApplication(rows('icx-page-1')[3], 'ICX')!;
    expect(unknownProgramme.programme).toBeNull();
    expect(unknownProgramme.category).toBeNull();
    expect(unknownProgramme.reviewReasons).toEqual([REVIEW.UNKNOWN_PROGRAMME]);
  });

  it('skips rows without an application id or person id', () => {
    expect(mapApplication({ person: { id: '1' } }, 'OGX')).toBeNull();
    expect(mapApplication({ id: '1' }, 'OGX')).toBeNull();
  });

  it('detects status regressions only', () => {
    expect(isStatusRegression('approved', 'withdrawn')).toBe(true);
    expect(isStatusRegression('realized', 'approved')).toBe(true);
    expect(isStatusRegression('approved', 'realized')).toBe(false);
    expect(isStatusRegression('approved', 'approved')).toBe(false);
    expect(isStatusRegression('approved', 'something_new')).toBe(false);
  });

  it('A30: knows which statuses are negative (unknown ones are not)', () => {
    for (const s of ['withdrawn', 'Rejected', 'approval_broken', 'declined'])
      expect(isNegativeStatus(s)).toBe(true);
    for (const s of ['approved', 'realized', 'completed', 'something_new'])
      expect(isNegativeStatus(s)).toBe(false);
  });
});
