// Dates: the API sends calendar days as "YYYY-MM-DD" and moments as ISO timestamps.

const pad = (n: number) => String(n).padStart(2, '0');

export function todayIso(): string {
  const d = new Date();
  return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;
}

export function monthIso(d = new Date()): string {
  return `${d.getFullYear()}-${pad(d.getMonth() + 1)}`;
}

const dayFmt = new Intl.DateTimeFormat('en-GB', { day: 'numeric', month: 'short', year: 'numeric' });
const shortFmt = new Intl.DateTimeFormat('en-GB', { day: 'numeric', month: 'short' });
const monthFmt = new Intl.DateTimeFormat('en-GB', { month: 'long', year: 'numeric' });
const timeFmt = new Intl.DateTimeFormat('en-GB', {
  day: 'numeric',
  month: 'short',
  hour: '2-digit',
  minute: '2-digit',
});

function parseDay(v: string): Date {
  const [y, m, d] = v.slice(0, 10).split('-').map(Number);
  return new Date(y, m - 1, d);
}

export const fmtDay = (v?: string | null) => (v ? dayFmt.format(v.length > 10 ? new Date(v) : parseDay(v)) : '—');
export const fmtShort = (v?: string | null) => (v ? shortFmt.format(v.length > 10 ? new Date(v) : parseDay(v)) : '—');
export const fmtMonth = (v?: string | null) => (v ? monthFmt.format(parseDay(v.length === 7 ? `${v}-01` : v)) : '—');
export const fmtTime = (v?: string | null) => (v ? timeFmt.format(new Date(v)) : '—');

export function addMonths(month: string, n: number): string {
  const [y, m] = month.split('-').map(Number);
  const d = new Date(y, m - 1 + n, 1);
  return monthIso(d);
}

export function relative(v: string): string {
  const diff = Date.now() - new Date(v).getTime();
  const min = Math.round(diff / 60000);
  if (min < 1) return 'just now';
  if (min < 60) return `${min} min ago`;
  const h = Math.round(min / 60);
  if (h < 24) return `${h} h ago`;
  const d = Math.round(h / 24);
  return d === 1 ? 'yesterday' : `${d} days ago`;
}
