import { useQuery } from '@tanstack/react-query';
import { ChevronDown, ChevronRight } from 'lucide-react';
import { useState } from 'react';
import { Link } from 'react-router-dom';
import { api } from '../api/client';
import { Chip, ErrorBox, Modal, Money, PageHeader, Segmented, Table, Tile, clsx, PageSkeleton } from '../components/ui';
import { addMonths, fmtDay, monthIso } from '../lib/dates';
import { LOCATION_LABEL, LOCATIONS, shortAccount, type Location } from '../lib/domain';
import { D } from '../lib/money';

interface Group {
  id: string;
  name: string;
  total: string;
  accounts: { id: string; name: string; amount: string }[];
}
interface Section {
  label?: string;
  total: string;
  groups: Group[];
}
interface Pnl {
  range: { from: string; to: string; label: string };
  revenue: Section;
  contraRevenue: Section;
  netRevenue: string;
  costs: Record<string, Section>;
  totalExpenses: string;
  net: string;
  result: string;
  cash: { asOf: string; locations: Record<Location, string>; total: string };
}
interface Entries {
  total: string;
  items: { date: string; description: string; sourceType: string; sourceId: string; participantId: string | null; isReversal: boolean; account: { name: string }; amount: string }[];
}

type Period = 'month' | 'semester' | 'term' | 'year' | 'custom';

/** Spec §9.1: built only from journal lines on P&L accounts (Done records only). */
export default function PnlPage() {
  const [period, setPeriod] = useState<Period>('month');
  const [month, setMonth] = useState(monthIso());
  const [year, setYear] = useState(new Date().getFullYear());
  const [semesterId, setSemesterId] = useState('');
  const [from, setFrom] = useState('');
  const [to, setTo] = useState('');
  const [drill, setDrill] = useState<{ title: string; path: string } | null>(null);
  const semesters = useQuery({ queryKey: ['semesters'], queryFn: () => api<{ id: string; label: string }[]>('/semesters') });
  const query = {
    period,
    month: period === 'month' ? month : undefined,
    year: period === 'year' || period === 'term' ? String(year) : undefined,
    semesterId: period === 'semester' ? semesterId || semesters.data?.[0]?.id : undefined,
    dateFrom: period === 'custom' ? from : undefined,
    dateTo: period === 'custom' ? to : undefined,
  };
  const ready = period !== 'custom' || (from && to);
  const q = useQuery({ queryKey: ['pnl', query], queryFn: () => api<Pnl>('/reports/pnl', { query }), enabled: !!ready && (period !== 'semester' || !!query.semesterId) });
  const rq = new URLSearchParams(Object.entries(query).filter(([, v]) => v) as [string, string][]).toString();

  return (
    <>
      <PageHeader
        eyebrow="Reports"
        title="Profit & Loss"
        subtitle="Only money that really came in or went out is counted. Drafts, reminders, moves between UIB, Attijari and Petty Cash, handovers, reimbursements and amounts not paid yet are left out."
      />
      <div className="mb-5 flex flex-wrap items-center gap-3">
        <Segmented value={period} onChange={setPeriod} options={[{ value: 'month', label: 'Month' }, { value: 'semester', label: 'Semester' }, { value: 'term', label: 'Term' }, { value: 'year', label: 'Year' }, { value: 'custom', label: 'Custom' }]} />
        {period === 'month' && (
          <div className="flex items-center gap-2">
            <button className="btn-secondary px-3 py-2" onClick={() => setMonth(addMonths(month, -1))}>‹</button>
            <input type="month" className="input w-auto py-2" value={month} onChange={(e) => e.target.value && setMonth(e.target.value)} />
            <button className="btn-secondary px-3 py-2" onClick={() => setMonth(addMonths(month, 1))}>›</button>
          </div>
        )}
        {(period === 'year' || period === 'term') && (
          <div className="flex items-center gap-2">
            <button className="btn-secondary px-3 py-2" onClick={() => setYear((y) => y - 1)}>‹</button>
            <span className="min-w-[60px] text-center font-black">{period === 'term' ? `${year}/${String(year + 1).slice(2)}` : year}</span>
            <button className="btn-secondary px-3 py-2" onClick={() => setYear((y) => y + 1)}>›</button>
          </div>
        )}
        {period === 'semester' && (
          <select className="input w-auto py-2" value={query.semesterId ?? ''} onChange={(e) => setSemesterId(e.target.value)}>
            {semesters.data?.map((s) => <option key={s.id} value={s.id}>{s.label}</option>)}
          </select>
        )}
        {period === 'custom' && (
          <div className="flex items-center gap-2">
            <input type="date" className="input w-auto py-2" value={from} onChange={(e) => setFrom(e.target.value)} />
            <span className="text-muted">to</span>
            <input type="date" className="input w-auto py-2" value={to} onChange={(e) => setTo(e.target.value)} />
          </div>
        )}
      </div>

      {!ready ? (
        <Tile className="p-8 text-center text-muted">Choose both dates.</Tile>
      ) : q.isLoading ? (
        <PageSkeleton />
      ) : q.error ? (
        <ErrorBox error={q.error} />
      ) : q.data ? (
        <div className="grid gap-5 xl:grid-cols-[1.5fr_1fr]">
          <Tile className="overflow-hidden">
            <div className="flex items-center justify-between border-b-[1.5px] border-line/15 px-6 py-4">
              <div className="font-black">{q.data.range.label}</div>
              <div className="text-sm text-muted">{fmtDay(q.data.range.from)} – {fmtDay(q.data.range.to)}</div>
            </div>
            <div className="divide-y-[1.5px] divide-line/10">
              <SectionBlock title="Revenue" section={q.data.revenue} tone="income" onDrill={(id, name) => setDrill({ title: name, path: `/reports/pnl/accounts/${id}/entries?${rq}` })} />
              {D(q.data.contraRevenue.total).gt(0) && <SectionBlock title="Refunds and discounts" section={q.data.contraRevenue} tone="expense" negative onDrill={(id, name) => setDrill({ title: name, path: `/reports/pnl/accounts/${id}/entries?${rq}` })} />}
              <TotalRow label="Net revenue" value={q.data.netRevenue} />
              {Object.entries(q.data.costs)
                .filter(([, s]) => D(s.total).gt(0))
                .map(([key, s]) => (
                  <SectionBlock key={key} title={s.label ?? key} section={s} tone="expense" onTitle={() => setDrill({ title: s.label ?? key, path: `/reports/pnl/sections/${key}/entries?${rq}` })} onDrill={(id, name) => setDrill({ title: name, path: `/reports/pnl/accounts/${id}/entries?${rq}` })} />
                ))}
              <TotalRow label="Total costs" value={q.data.totalExpenses} />
            </div>
            <div className={clsx('flex items-center justify-between border-t-[1.5px] border-line px-6 py-5', D(q.data.net).gte(0) ? 'bg-mint/30' : 'bg-brand/10')}>
              <div>
                <div className="text-lg font-black">Result</div>
                <Chip tone={D(q.data.net).gt(0) ? 'ok' : D(q.data.net).lt(0) ? 'expense' : 'muted'}>{q.data.result === 'SURPLUS' ? 'Surplus' : q.data.result === 'DEFICIT' ? 'Deficit' : 'Break even'}</Chip>
              </div>
              <Money value={q.data.net} tone="auto" sign className="text-3xl font-black" />
            </div>
          </Tile>
          <div className="space-y-5">
            <Tile className="p-6">
              <div className="eyebrow mb-3">Cash at {fmtDay(q.data.cash.asOf)} (beside the P&amp;L, never in it)</div>
              <div className="space-y-2.5">
                {LOCATIONS.map((l) => (
                  <div key={l} className="flex justify-between"><span className="font-bold text-muted">{LOCATION_LABEL[l]}</span><Money value={q.data!.cash.locations[l]} className="font-bold" /></div>
                ))}
                <div className="flex justify-between border-t-[1.5px] border-line/15 pt-2.5"><span className="font-black">Total</span><Money value={q.data.cash.total} className="font-black" /></div>
              </div>
            </Tile>
          </div>
        </div>
      ) : null}

      <DrillModal drill={drill} onClose={() => setDrill(null)} />
    </>
  );
}

function SectionBlock({ title, section, tone, negative, onDrill, onTitle }: { title: string; section: Section; tone: 'income' | 'expense'; negative?: boolean; onDrill: (id: string, name: string) => void; onTitle?: () => void }) {
  const [open, setOpen] = useState(true);
  return (
    <div className="px-6 py-4">
      <div className="flex items-center justify-between">
        <button className="flex items-center gap-1.5 font-black" onClick={() => setOpen((o) => !o)}>
          {open ? <ChevronDown className="h-4 w-4" /> : <ChevronRight className="h-4 w-4" />} {title}
        </button>
        <button onClick={onTitle} disabled={!onTitle} className={clsx(onTitle && 'hover:underline')}>
          <Money value={negative ? `-${section.total}` : section.total} tone={tone} className="font-black" />
        </button>
      </div>
      {open && (
        <div className="mt-2 space-y-3 pl-6">
          {section.groups.map((g) => (
            <div key={g.id}>
              <div className="flex justify-between text-sm font-bold text-muted"><span>{g.name.replace(/^LC \| /, '')}</span><span className="num">{g.total}</span></div>
              {g.accounts.map((a) => (
                <button key={a.id} className="flex w-full justify-between rounded-lg px-2 py-1 text-sm hover:bg-sunken" onClick={() => onDrill(a.id, shortAccount(a.name))}>
                  <span>{shortAccount(a.name)}</span>
                  <Money value={a.amount} unit={false} />
                </button>
              ))}
            </div>
          ))}
        </div>
      )}
    </div>
  );
}

function TotalRow({ label, value }: { label: string; value: string }) {
  return (
    <div className="flex items-center justify-between bg-sunken/60 px-6 py-3">
      <span className="font-black">{label}</span>
      <Money value={value} className="font-black" />
    </div>
  );
}

function DrillModal({ drill, onClose }: { drill: { title: string; path: string } | null; onClose: () => void }) {
  const q = useQuery({ queryKey: ['pnl-drill', drill?.path], queryFn: () => api<Entries>(drill!.path), enabled: !!drill });
  return (
    <Modal open={!!drill} onClose={onClose} title={drill?.title ?? ''} wide>
      {q.isLoading ? (
        <PageSkeleton />
      ) : q.data ? (
        <>
          <div className="mb-3 flex justify-between font-black"><span>Total</span><Money value={q.data.total} /></div>
          <Table head={<><th className="py-2 pr-3">Date</th><th className="px-3 py-2">Entry</th><th className="py-2 pl-3 text-right">Amount</th></>}>
            {q.data.items.map((i, k) => (
              <tr key={k} className={clsx(i.isReversal && 'opacity-60')}>
                <td className="whitespace-nowrap py-2 pr-3 text-muted">{fmtDay(i.date)}</td>
                <td className="px-3 py-2">
                  {i.sourceType === 'FINANCIAL_EVENT' ? <Link className="font-bold hover:underline" to={`/transactions/${i.sourceId}`} onClick={onClose}>{i.description}</Link> : i.participantId ? <Link className="font-bold hover:underline" to={`/operations/participants/${i.participantId}`} onClick={onClose}>{i.description}</Link> : i.description}
                  <div className="text-xs text-muted">{shortAccount(i.account.name)}</div>
                </td>
                <td className="py-2 pl-3 text-right font-bold"><Money value={i.amount} unit={false} /></td>
              </tr>
            ))}
          </Table>
        </>
      ) : null}
    </Modal>
  );
}
