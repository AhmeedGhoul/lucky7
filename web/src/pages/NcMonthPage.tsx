import { useQuery, useQueryClient } from '@tanstack/react-query';
import { ArrowLeft, Calculator, Plus, RotateCcw } from 'lucide-react';
import { useState } from 'react';
import { Link, useParams } from 'react-router-dom';
import { api } from '../api/client';
import { Chip, ErrorBox, Field, Modal, Money, Notice, SectionTitle, Spinner, Table, Tile, clsx, errorText, useConfirm, useToast, PageSkeleton } from '../components/ui';
import { useAuth } from '../lib/auth';
import { fmtDay, fmtMonth, todayIso } from '../lib/dates';
import { LOCATION_LABEL, LOCATIONS, type Location } from '../lib/domain';
import { D, fmt, parseAmount } from '../lib/money';
import { NC_STATUS, type NcMonthSummary } from './NationalCommitteePage';

interface Line {
  component: string;
  duration: string | null;
  count: number;
  rate: string;
  amount: string;
}
interface NcMonth extends NcMonthSummary {
  calculatedAt: string | null;
  calculatedBy: { fullName: string } | null;
  lines: Line[];
  liveLines: Line[];
  payments: { id: string; amount: string; date: string; location: Location; description: string | null; createdBy: { fullName: string } | null; reversedAt?: string | null; reversalReason?: string | null }[];
  pendingApprovals: unknown[];
}

const COMPONENT: Record<string, string> = {
  FIXED: 'Fixed monthly payment',
  OGV: 'oGV approvals',
  OGTA: 'oGTa approvals',
  OGTE: 'oGTe approvals',
  IGV: 'iGV realizations',
  IGTA: 'iGTa realizations',
  IGTE: 'iGTe realizations',
};

export default function NcMonthPage() {
  const { month } = useParams();
  const qc = useQueryClient();
  const toast = useToast();
  const confirm = useConfirm();
  const { canEdit, isVp } = useAuth();
  const [paying, setPaying] = useState(false);
  const q = useQuery({ queryKey: ['nc', 'month', month], queryFn: () => api<NcMonth>(`/national-committee/${month}`) });
  if (q.isLoading) return <PageSkeleton />;
  if (q.error) return <ErrorBox error={q.error} onRetry={() => q.refetch()} />;
  const m = q.data!;
  const refresh = () => {
    for (const k of ['nc', 'treasury', 'dashboard', 'approvals']) qc.invalidateQueries({ queryKey: [k] });
  };
  const calculate = async () => {
    const { ok } = await confirm({ title: `Calculate ${fmtMonth(m.month)}?`, body: 'Counts the approvals and realizations of the month and fixes what the LC owes.', confirm: 'Calculate' });
    if (!ok) return;
    try {
      await api(`/national-committee/${m.month}/calculate`, { method: 'POST' });
      toast('Calculated.');
      refresh();
    } catch (e) {
      toast(errorText(e), 'error');
    }
  };
  const reverse = async (id: string, amount: string) => {
    const { ok, reason } = await confirm({ title: 'Reverse this payment?', body: `${fmt(amount)} TND goes back to where it came from.`, confirm: 'Reverse', danger: true, reason: 'Why reverse it?' });
    if (!ok) return;
    try {
      const res = await api<{ approval?: unknown }>(`/national-committee/payments/${id}/reverse`, { method: 'POST', body: { reason } });
      toast(res?.approval ? 'Reversal sent to VP Finance for approval.' : 'Payment reversed.');
      refresh();
    } catch (e) {
      toast(errorText(e), 'error');
    }
  };
  const lines = m.calculated ? m.lines : m.liveLines;
  return (
    <>
      <Link to="/national-committee" className="btn-ghost -ml-3 mb-3">
        <ArrowLeft className="h-4 w-4" /> National Committee
      </Link>
      <div className="grid gap-5 xl:grid-cols-[1.4fr_1fr]">
        <div className="space-y-5">
          <Tile className="p-6">
            <div className="flex flex-wrap items-start justify-between gap-4">
              <div>
                <div className="eyebrow">National Committee</div>
                <h1 className="text-3xl font-black tracking-tight">{fmtMonth(m.month)}</h1>
                <div className={clsx('mt-1 text-sm', m.overdue ? 'font-bold text-expense' : 'text-muted')}>
                  Due {fmtDay(m.dueDate)}
                  {m.overdue && ' · overdue'}
                </div>
              </div>
              <Chip tone={NC_STATUS[m.status]?.tone ?? 'muted'}>{NC_STATUS[m.status]?.label ?? m.status}</Chip>
            </div>
            <div className="mt-6 grid gap-4 sm:grid-cols-3">
              <div><div className="text-sm font-bold text-muted">Total</div><Money value={m.total} className="text-2xl font-black" /></div>
              <div><div className="text-sm font-bold text-muted">Paid</div><Money value={m.paid} tone="income" className="text-2xl font-black" /></div>
              <div><div className="text-sm font-bold text-muted">Still to pay</div><Money value={m.outstanding} tone={D(m.outstanding).gt(0) ? 'expense' : undefined} className="text-2xl font-black" /></div>
            </div>
            {canEdit && (
              <div className="mt-6 flex flex-wrap gap-2">
                {isVp && (
                  <button className="btn-secondary" onClick={calculate}>
                    <Calculator className="h-4 w-4" /> {m.calculated ? 'Calculate again' : 'Calculate'}
                  </button>
                )}
                <button className="btn-primary" onClick={() => setPaying(true)} disabled={D(m.outstanding).lte(0)}>
                  <Plus className="h-4 w-4" /> Record a payment
                </button>
              </div>
            )}
          </Tile>
          {!m.calculated && <Notice tone="info" title="Not calculated yet">These are live counts; they are fixed when VP Finance calculates the month.</Notice>}
          {m.changedSinceCalculation && <Notice tone="warn" title="Changed since calculation">GIS counts changed after the month was calculated (live total {fmt(m.liveTotal)} TND). Calculate again to update it.</Notice>}
          <Tile className="overflow-hidden">
            <div className="p-5 pb-2"><SectionTitle>How it adds up</SectionTitle></div>
            <Table
              head={
                <>
                  <th className="px-5 py-3">Component</th>
                  <th className="px-3 py-3 text-right">Count</th>
                  <th className="px-3 py-3 text-right">Rate</th>
                  <th className="px-5 py-3 text-right">Amount</th>
                </>
              }
            >
              {lines.map((l, i) => (
                <tr key={i}>
                  <td className="px-5 py-3 font-bold">{COMPONENT[l.component] ?? l.component}{l.duration && <span className="text-muted"> · {l.duration.toLowerCase()}</span>}</td>
                  <td className="num px-3 py-3 text-right">{l.count}</td>
                  <td className="num px-3 py-3 text-right">{fmt(l.rate)}</td>
                  <td className="px-5 py-3 text-right font-black"><Money value={l.amount} unit={false} /></td>
                </tr>
              ))}
            </Table>
          </Tile>
        </div>
        <Tile className="h-fit p-6">
          <SectionTitle>Payments</SectionTitle>
          {m.payments.length === 0 ? (
            <p className="text-sm text-muted">No payment yet.</p>
          ) : (
            <ul className="divide-y divide-line/10">
              {m.payments.map((p) => (
                <li key={p.id} className={clsx('flex items-center justify-between gap-3 py-3', p.reversedAt && 'opacity-60')}>
                  <div>
                    <div className="font-bold">{fmtDay(p.date)} · {LOCATION_LABEL[p.location]}</div>
                    <div className="text-xs text-muted">{p.description ?? p.createdBy?.fullName}</div>
                    {p.reversedAt && <div className="text-xs font-bold text-expense">Reversed</div>}
                  </div>
                  <div className="flex items-center gap-2">
                    <Money value={p.amount} className="font-black" />
                    {canEdit && !p.reversedAt && (
                      <button className="btn-ghost px-2 py-1 text-xs" onClick={() => reverse(p.id, p.amount)}>
                        <RotateCcw className="h-3.5 w-3.5" />
                      </button>
                    )}
                  </div>
                </li>
              ))}
            </ul>
          )}
        </Tile>
      </div>
      {paying && <NcPaymentForm month={m} onClose={() => setPaying(false)} onSaved={refresh} />}
    </>
  );
}

function NcPaymentForm({ month, onClose, onSaved }: { month: NcMonth; onClose: () => void; onSaved: () => void }) {
  const toast = useToast();
  const [amount, setAmount] = useState(month.outstanding);
  const [date, setDate] = useState(todayIso());
  const [location, setLocation] = useState<Location>('BANK_1');
  const [description, setDescription] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<unknown>(null);
  const a = parseAmount(amount);
  const tooMuch = a && D(a).gt(D(month.outstanding));
  const save = async () => {
    if (!a || tooMuch) return;
    setBusy(true);
    try {
      const res = await api<{ approval?: unknown }>(`/national-committee/${month.month}/payments`, { method: 'POST', body: { amount: a, date, location, ...(description.trim() ? { description: description.trim() } : {}) } });
      toast(res?.approval ? 'Sent to VP Finance for approval.' : 'Payment recorded.');
      onSaved();
      onClose();
    } catch (e) {
      setError(e);
    } finally {
      setBusy(false);
    }
  };
  return (
    <Modal open side onClose={onClose} title={`Pay ${fmtMonth(month.month)}`} footer={<><button className="btn-secondary" onClick={onClose}>Cancel</button><button className="btn-primary" disabled={busy || !a || !!tooMuch} onClick={save}>{busy && <Spinner />} Record payment</button></>}>
      <div className="space-y-4">
        {error ? <ErrorBox error={error} /> : null}
        <div className="grid gap-4 sm:grid-cols-2">
          <Field label="Amount (TND)" error={tooMuch ? `At most ${fmt(month.outstanding)} TND.` : undefined}>
            <input className="input num text-lg font-black" value={amount} onChange={(e) => setAmount(e.target.value)} />
          </Field>
          <Field label="Date"><input className="input" type="date" value={date} onChange={(e) => setDate(e.target.value)} /></Field>
        </div>
        <Field label="Paid from">
          <div className="flex gap-2">
            {LOCATIONS.map((l) => (
              <button key={l} type="button" onClick={() => setLocation(l)} className={clsx('rounded-xl border-[1.5px] px-4 py-2 text-sm font-bold', location === l ? 'border-line bg-ink text-paper shadow-tile-sm' : 'border-line/25 bg-card')}>{LOCATION_LABEL[l]}</button>
            ))}
          </div>
        </Field>
        <Field label="Description" hint="Optional"><input className="input" value={description} onChange={(e) => setDescription(e.target.value)} /></Field>
      </div>
    </Modal>
  );
}
