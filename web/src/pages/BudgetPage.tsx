import { useQuery, useQueryClient } from '@tanstack/react-query';
import { FileUp, Pencil } from 'lucide-react';
import { useEffect, useRef, useState } from 'react';
import { api, upload } from '../api/client';
import { Chip, EmptyState, ErrorBox, Field, Modal, Money, Notice, PageHeader, SectionTitle, Spinner, Table, Tile, clsx, errorText, useToast, PageSkeleton } from '../components/ui';
import { useAuth } from '../lib/auth';
import { fmtMonth } from '../lib/dates';
import { shortAccount } from '../lib/domain';
import { D, fmt } from '../lib/money';

interface SemesterRow {
  semesterId: string;
  label: string;
  startDate: string;
  endDate: string;
  term: string;
  current: boolean;
  hasBudget: boolean;
  lines: number;
}
interface Figures {
  planned: string;
  plannedToDate: string;
  actual: string;
}
interface Report {
  semester: { id: string; label: string; startDate: string; endDate: string };
  term: string;
  semesterMonths: string[];
  month: string | null;
  sourceFileName: string | null;
  createdBy: string;
  months: string[];
  elapsedPercent: string;
  accounts: (Figures & { id: string; name: string; classification: string; variance: string; execution: string | null; status: string; monthly: { month: string; planned: string; actual: string }[] })[];
  totals: { revenue: Figures; costs: Figures; net: Figures };
  advice: { id: string; tone: 'alert' | 'warning' | 'info' | 'good' | string; title: string; body: string }[];
}
interface Preview {
  fileName: string | null;
  term: string;
  months: string[];
  lines: { accountId: string; name: string; amounts: Record<string, string> }[];
  unmatched: unknown[];
  warnings: string[];
  totals: { month: string; revenue: string; costs: string; net: string }[];
  suggestedSemester: { label: string; startDate: string; endDate: string };
  existingSemester: { id: string; label: string; hasBudget: boolean } | null;
}

const STATUS: Record<string, { label: string; tone: 'ok' | 'warn' | 'expense' | 'muted' | 'sky' }> = {
  NO_PLAN: { label: 'No plan', tone: 'muted' },
  ON_TRACK: { label: 'On track', tone: 'ok' },
  AHEAD: { label: 'Ahead', tone: 'ok' },
  REACHED: { label: 'Reached', tone: 'ok' },
  BEHIND: { label: 'Behind', tone: 'warn' },
  NEAR: { label: 'Near the limit', tone: 'warn' },
  FAST: { label: 'Spending fast', tone: 'warn' },
  OVER: { label: 'Over budget', tone: 'expense' },
};
const REVENUE = ['REVENUE', 'CONTRA_REVENUE'];

/** V25: the semester budget against the books. Planned amounts never post. */
export default function BudgetPage() {
  const { canEdit } = useAuth();
  const [semesterId, setSemesterId] = useState<string | null>(null);
  const [month, setMonth] = useState<string>('');
  const [importing, setImporting] = useState(false);
  const [edit, setEdit] = useState<{ accountId: string; name: string } | null>(null);
  const list = useQuery({ queryKey: ['budgets'], queryFn: () => api<SemesterRow[]>('/budgets') });
  useEffect(() => {
    if (!semesterId && list.data?.length) setSemesterId((list.data.find((s) => s.current && s.hasBudget) ?? list.data.find((s) => s.hasBudget) ?? list.data[0]).semesterId);
  }, [list.data, semesterId]);
  const sem = list.data?.find((s) => s.semesterId === semesterId);
  const report = useQuery({
    queryKey: ['budget', semesterId, month],
    queryFn: () => api<Report>(`/budgets/${semesterId}`, { query: { month: month || undefined } }),
    enabled: !!semesterId && !!sem?.hasBudget,
  });

  return (
    <>
      <PageHeader
        eyebrow="Planner"
        title="Budget"
        subtitle="The semester plan against what really happened in the books. Planned amounts never count as money."
        actions={
          <>
            {list.data && list.data.length > 0 && (
              <select className="input w-auto py-2" value={semesterId ?? ''} onChange={(e) => (setSemesterId(e.target.value), setMonth(''))}>
                {list.data.map((s) => (
                  <option key={s.semesterId} value={s.semesterId}>
                    {s.label} {s.hasBudget ? '' : '(no budget)'}
                  </option>
                ))}
              </select>
            )}
            {canEdit && <button className="btn-primary" onClick={() => setImporting(true)}><FileUp className="h-4 w-4" /> Import a budget</button>}
          </>
        }
      />
      {list.isLoading ? (
        <PageSkeleton />
      ) : !sem?.hasBudget ? (
        <Tile><EmptyState title="No budget for this semester" body="Import the semester budget (Excel or PDF) to compare it with the books." action={canEdit && <button className="btn-primary" onClick={() => setImporting(true)}>Import a budget</button>} /></Tile>
      ) : report.isLoading ? (
        <PageSkeleton />
      ) : report.error ? (
        <ErrorBox error={report.error} />
      ) : (
        (() => {
          const r = report.data!;
          return (
            <>
              <div className="mb-5 flex flex-wrap items-center gap-3">
                <select className="input w-auto py-2" value={month} onChange={(e) => setMonth(e.target.value)}>
                  <option value="">Whole semester</option>
                  {r.semesterMonths.map((m) => <option key={m} value={m}>{fmtMonth(m)}</option>)}
                </select>
                <div className="flex min-w-[220px] flex-1 items-center gap-3">
                  <div className="h-3 flex-1 overflow-hidden rounded-full border-[1.5px] border-line bg-sunken">
                    <div className="h-full bg-gold" style={{ width: `${Math.min(100, Number(r.elapsedPercent))}%` }} />
                  </div>
                  <span className="text-sm font-bold text-muted">{Math.round(Number(r.elapsedPercent))}% of the semester gone</span>
                </div>
              </div>
              <div className="mb-5 grid gap-4 md:grid-cols-3">
                <FigTile label="Revenue" f={r.totals.revenue} tone="income" />
                <FigTile label="Costs" f={r.totals.costs} tone="expense" />
                <FigTile label="Net" f={r.totals.net} />
              </div>
              {r.advice.length > 0 && (
                <div className="mb-5 grid gap-3 lg:grid-cols-2">
                  {r.advice.map((a) => (
                    <Notice key={a.id} tone={a.tone === 'alert' ? 'error' : a.tone === 'warning' ? 'warn' : a.tone === 'good' ? 'ok' : 'info'} title={a.title}>{a.body}</Notice>
                  ))}
                </div>
              )}
              <Tile className="overflow-hidden">
                <div className="p-5 pb-2"><SectionTitle>By account</SectionTitle></div>
                <Table head={<><th className="px-5 py-3">Account</th><th className="px-3 py-3 text-right">Planned</th><th className="px-3 py-3 text-right">Planned so far</th><th className="px-3 py-3 text-right">Actual</th><th className="px-3 py-3">Used</th><th className="px-5 py-3">Status</th></>}>
                  {r.accounts.map((a) => {
                    const pct = a.execution ? Math.min(140, Number(a.execution)) : 0;
                    const rev = REVENUE.includes(a.classification);
                    return (
                      <tr key={a.id}>
                        <td className="px-5 py-3">
                          <div className="flex items-center gap-2 font-bold">
                            {shortAccount(a.name)}
                            {canEdit && !month && <button className="text-faint hover:text-ink" onClick={() => setEdit({ accountId: a.id, name: a.name })} aria-label="Edit plan"><Pencil className="h-3.5 w-3.5" /></button>}
                          </div>
                          <div className="text-xs text-muted">{rev ? 'Revenue' : 'Cost'}</div>
                        </td>
                        <td className="num px-3 py-3 text-right">{fmt(a.planned)}</td>
                        <td className="num px-3 py-3 text-right text-muted">{fmt(a.plannedToDate)}</td>
                        <td className="num px-3 py-3 text-right font-black">{fmt(a.actual)}</td>
                        <td className="w-40 px-3 py-3">
                          <div className="h-2.5 overflow-hidden rounded-full border border-line/30 bg-sunken">
                            <div className={clsx('h-full', pct > 100 ? (rev ? 'bg-ok' : 'bg-brand') : rev ? 'bg-mint' : 'bg-gold')} style={{ width: `${Math.min(100, pct)}%` }} />
                          </div>
                          <div className="mt-0.5 text-xs text-muted">{a.execution ? `${a.execution}%` : '—'}</div>
                        </td>
                        <td className="px-5 py-3"><Chip tone={STATUS[a.status]?.tone ?? 'muted'}>{STATUS[a.status]?.label ?? a.status}</Chip></td>
                      </tr>
                    );
                  })}
                </Table>
              </Tile>
              {edit && <EditLine semesterId={r.semester.id} months={r.semesterMonths} account={edit} current={r.accounts.find((a) => a.id === edit.accountId)?.monthly ?? []} onClose={() => setEdit(null)} />}
            </>
          );
        })()
      )}
      {importing && <ImportBudget semesters={list.data ?? []} onClose={() => setImporting(false)} onSaved={(id) => (setSemesterId(id), setMonth(''))} />}
    </>
  );
}

function FigTile({ label, f, tone }: { label: string; f: Figures; tone?: 'income' | 'expense' }) {
  return (
    <Tile className="p-5">
      <div className="text-sm font-bold text-muted">{label}</div>
      <Money value={f.actual} tone={tone ?? 'auto'} className="mt-1 block text-2xl font-black" />
      <div className="mt-1 text-xs text-muted">of {fmt(f.planned)} planned · {fmt(f.plannedToDate)} so far</div>
    </Tile>
  );
}

function EditLine({ semesterId, months, account, current, onClose }: { semesterId: string; months: string[]; account: { accountId: string; name: string }; current: { month: string; planned: string }[]; onClose: () => void }) {
  const qc = useQueryClient();
  const toast = useToast();
  const [month, setMonth] = useState(months[0]);
  const [amount, setAmount] = useState(current.find((c) => c.month === months[0])?.planned ?? '0.000');
  const [reason, setReason] = useState('');
  const [error, setError] = useState<unknown>(null);
  const save = async () => {
    try {
      const a = amount.trim() === '' ? '0' : amount.replace(',', '.');
      if (!/^\d+(\.\d{0,3})?$/.test(a)) throw new Error('Enter an amount (0 or more).');
      await api(`/budgets/${semesterId}/lines`, { method: 'PATCH', body: { accountId: account.accountId, month, amount: D(a).toFixed(3), reason: reason.trim() || undefined } });
      qc.invalidateQueries({ queryKey: ['budget'] });
      toast('Plan updated.');
      onClose();
    } catch (e) {
      setError(e);
    }
  };
  return (
    <Modal open onClose={onClose} title={`Plan: ${shortAccount(account.name)}`} footer={<><button className="btn-secondary" onClick={onClose}>Cancel</button><button className="btn-primary" onClick={save}>Save</button></>}>
      <div className="space-y-4">
        {error ? <ErrorBox error={error} /> : null}
        <Field label="Month">
          <select className="input" value={month} onChange={(e) => (setMonth(e.target.value), setAmount(current.find((c) => c.month === e.target.value)?.planned ?? '0.000'))}>
            {months.map((m) => <option key={m} value={m}>{fmtMonth(m)}</option>)}
          </select>
        </Field>
        <Field label="Planned amount (TND)"><input className="input num" value={amount} onChange={(e) => setAmount(e.target.value)} /></Field>
        <Field label="Why the change?" hint="Kept in the budget history"><input className="input" value={reason} onChange={(e) => setReason(e.target.value)} /></Field>
      </div>
    </Modal>
  );
}

function ImportBudget({ semesters, onClose, onSaved }: { semesters: SemesterRow[]; onClose: () => void; onSaved: (semesterId: string) => void }) {
  const qc = useQueryClient();
  const toast = useToast();
  const input = useRef<HTMLInputElement>(null);
  const [preview, setPreview] = useState<Preview | null>(null);
  const [target, setTarget] = useState<string>('new');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<unknown>(null);
  const read = async (file?: File) => {
    if (!file) return;
    setBusy(true);
    setError(null);
    try {
      const p = await upload<Preview>('/budgets/preview', file);
      setPreview(p);
      setTarget(p.existingSemester?.id ?? 'new');
    } catch (e) {
      setError(e);
    } finally {
      setBusy(false);
    }
  };
  const save = async () => {
    if (!preview) return;
    setBusy(true);
    try {
      const lines = preview.lines.flatMap((l) => preview.months.map((m) => ({ accountId: l.accountId, month: m, amount: l.amounts[m] ?? '0.000' })));
      const res = await api<{ semesterId?: string; semester?: { id: string } }>('/budgets', {
        method: 'POST',
        body: { ...(target === 'new' ? { newSemester: preview.suggestedSemester } : { semesterId: target }), sourceFileName: preview.fileName ?? undefined, lines },
      });
      qc.invalidateQueries({ queryKey: ['budgets'] });
      qc.invalidateQueries({ queryKey: ['budget'] });
      qc.invalidateQueries({ queryKey: ['semesters'] });
      toast('Budget saved.');
      onSaved(res.semesterId ?? res.semester?.id ?? (target === 'new' ? '' : target));
      onClose();
    } catch (e) {
      toast(errorText(e), 'error');
    } finally {
      setBusy(false);
    }
  };
  return (
    <Modal open side onClose={onClose} title="Import a budget" wide footer={preview && <><button className="btn-secondary" onClick={() => setPreview(null)}>Choose another file</button><button className="btn-primary" disabled={busy} onClick={save}>{busy && <Spinner />} Save budget</button></>}>
      {error ? <div className="mb-4"><ErrorBox error={error} /></div> : null}
      {!preview ? (
        <div className="flex flex-col items-center rounded-tile border-[1.5px] border-dashed border-line/30 px-6 py-12 text-center">
          <FileUp className="h-10 w-10 text-brand" />
          <div className="mt-3 text-lg font-black">The semester budget, as Excel or PDF</div>
          <p className="mt-1 max-w-md text-sm text-muted">Each row is an account of the app, each column a month. You check everything before it is saved.</p>
          <input ref={input} type="file" className="hidden" accept=".xlsx,.pdf,application/pdf,application/vnd.openxmlformats-officedocument.spreadsheetml.sheet" onChange={(e) => read(e.target.files?.[0])} />
          <button className="btn-primary mt-5" disabled={busy} onClick={() => input.current?.click()}>{busy && <Spinner />} Choose a file</button>
        </div>
      ) : (
        <div className="space-y-4">
          {preview.warnings.map((w, i) => <Notice key={i} tone="warn" title={w} />)}
          <Field label="Semester">
            <select className="input" value={target} onChange={(e) => setTarget(e.target.value)}>
              <option value="new">New: {preview.suggestedSemester.label} ({preview.suggestedSemester.startDate} → {preview.suggestedSemester.endDate})</option>
              {semesters.map((s) => <option key={s.semesterId} value={s.semesterId}>{s.label}{s.hasBudget ? ' (replaces its budget)' : ''}</option>)}
            </select>
          </Field>
          <Table head={<><th className="py-2 pr-3">Month</th><th className="px-3 py-2 text-right">Revenue</th><th className="px-3 py-2 text-right">Costs</th><th className="py-2 pl-3 text-right">Net</th></>}>
            {preview.totals.map((t) => (
              <tr key={t.month}>
                <td className="py-2 pr-3 font-bold">{fmtMonth(t.month)}</td>
                <td className="num px-3 py-2 text-right">{fmt(t.revenue)}</td>
                <td className="num px-3 py-2 text-right">{fmt(t.costs)}</td>
                <td className="py-2 pl-3 text-right font-black"><Money value={t.net} tone="auto" sign unit={false} /></td>
              </tr>
            ))}
          </Table>
          <p className="text-sm text-muted">{preview.lines.length} accounts read from {preview.fileName ?? 'the file'}.</p>
        </div>
      )}
    </Modal>
  );
}
