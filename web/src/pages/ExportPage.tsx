import { Download, FileSpreadsheet } from 'lucide-react';
import { useState } from 'react';
import { download } from '../api/client';
import { ErrorBox, Field, PageHeader, Segmented, Spinner, Tile, clsx, useToast } from '../components/ui';
import { todayIso } from '../lib/dates';
import { LOCATION_LABEL, LOCATIONS } from '../lib/domain';

const SECTIONS = [
  { key: 'summary', label: 'Summary', hint: 'Totals of the period' },
  { key: 'transactions', label: 'Transactions', hint: 'Every income and expense' },
  { key: 'journal', label: 'Journal', hint: 'Debit and credit lines' },
  { key: 'pnl', label: 'P&L', hint: 'Profit and loss' },
  { key: 'treasury', label: 'Treasury', hint: 'UIB, Attijari, Petty Cash moves' },
  { key: 'people', label: 'People', hint: 'Balances with each person' },
  { key: 'exchange', label: 'Exchange', hint: 'Participants and payments' },
  { key: 'dm', label: 'National Committee', hint: 'Payables and payments' },
  { key: 'todos', label: 'To-Dos', hint: 'Open and done reminders' },
  { key: 'accounts', label: 'Chart of accounts', hint: 'Every account' },
] as const;

export default function ExportPage() {
  const toast = useToast();
  const year = new Date().getFullYear();
  const [from, setFrom] = useState(`${todayIso().slice(0, 7)}-01`);
  const [to, setTo] = useState(todayIso());
  const [picked, setPicked] = useState<string[]>(SECTIONS.map((s) => s.key));
  const [type, setType] = useState<'ALL' | 'INCOME' | 'EXPENSE'>('ALL');
  const [status, setStatus] = useState('');
  const [location, setLocation] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<unknown>(null);
  const presets = [
    { label: 'This month', from: `${todayIso().slice(0, 7)}-01`, to: todayIso() },
    { label: 'This year', from: `${year}-01-01`, to: todayIso() },
    { label: 'Last year', from: `${year - 1}-01-01`, to: `${year - 1}-12-31` },
  ];
  const run = async () => {
    setBusy(true);
    setError(null);
    try {
      await download(
        '/exports/xlsx',
        {
          dateFrom: from,
          dateTo: to,
          sections: picked.length === SECTIONS.length ? undefined : picked.join(','),
          type: type === 'ALL' ? undefined : type,
          status: status || undefined,
          location: location || undefined,
        },
        `lucky7-${from}-to-${to}.xlsx`,
      );
      toast('Excel file ready.');
    } catch (e) {
      setError(e);
    } finally {
      setBusy(false);
    }
  };
  return (
    <>
      <PageHeader eyebrow="Reports" title="Export" subtitle="One Excel workbook with the sheets you pick, for the dates you choose. Built from the same books as the app." />
      <div className="grid gap-5 xl:grid-cols-[1.4fr_1fr]">
        <Tile className="p-6">
          <div className="eyebrow mb-3">Sheets</div>
          <div className="grid gap-2 sm:grid-cols-2">
            {SECTIONS.map((s) => {
              const on = picked.includes(s.key);
              return (
                <button key={s.key} onClick={() => setPicked((p) => (on ? p.filter((x) => x !== s.key) : [...p, s.key]))} className={clsx('flex items-start gap-3 rounded-xl border-[1.5px] p-3 text-left transition', on ? 'border-line bg-card shadow-tile-sm' : 'border-line/15 opacity-60 hover:opacity-100')}>
                  <span className={clsx('mt-0.5 flex h-5 w-5 shrink-0 items-center justify-center rounded-md border-[1.5px] border-line', on && 'bg-primary text-on-primary')}>{on && '✓'}</span>
                  <span>
                    <span className="block font-bold">{s.label}</span>
                    <span className="block text-xs text-muted">{s.hint}</span>
                  </span>
                </button>
              );
            })}
          </div>
        </Tile>
        <Tile className="flex flex-col p-6">
          <div className="eyebrow mb-3">Period</div>
          <div className="mb-3 flex flex-wrap gap-2">
            {presets.map((p) => (
              <button key={p.label} className="btn-secondary px-3 py-1.5 text-xs" onClick={() => (setFrom(p.from), setTo(p.to))}>{p.label}</button>
            ))}
          </div>
          <div className="grid grid-cols-2 gap-3">
            <Field label="From"><input type="date" className="input" value={from} onChange={(e) => setFrom(e.target.value)} /></Field>
            <Field label="To"><input type="date" className="input" value={to} onChange={(e) => setTo(e.target.value)} /></Field>
          </div>
          <div className="eyebrow mb-3 mt-6">Only (optional)</div>
          <div className="space-y-3">
            <Segmented size="sm" value={type} onChange={setType} options={[{ value: 'ALL', label: 'Income and expenses' }, { value: 'INCOME', label: 'Income' }, { value: 'EXPENSE', label: 'Expenses' }]} />
            <div className="grid grid-cols-2 gap-3">
              <select className="input py-2" value={status} onChange={(e) => setStatus(e.target.value)}>
                <option value="">Any status</option>
                <option value="DONE">Done</option>
                <option value="PENDING">Pending</option>
                <option value="DRAFT">Draft</option>
                <option value="VOIDED">Reversed</option>
              </select>
              <select className="input py-2" value={location} onChange={(e) => setLocation(e.target.value)}>
                <option value="">Any location</option>
                {LOCATIONS.map((l) => <option key={l} value={l}>{LOCATION_LABEL[l]}</option>)}
              </select>
            </div>
          </div>
          {error ? <div className="mt-4"><ErrorBox error={error} /></div> : null}
          <button className="btn-primary mt-auto w-full py-3 text-base" style={{ marginTop: 24 }} disabled={busy || !picked.length || !from || !to || from > to} onClick={run}>
            {busy ? <Spinner /> : <Download className="h-5 w-5" />} Download Excel
          </button>
          <p className="mt-2 flex items-center justify-center gap-1.5 text-xs text-muted"><FileSpreadsheet className="h-3.5 w-3.5" /> .xlsx · opens in Excel, Numbers or Google Sheets</p>
        </Tile>
      </div>
    </>
  );
}
