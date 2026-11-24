import { useQuery } from '@tanstack/react-query';
import { ChevronLeft, ChevronRight } from 'lucide-react';
import { useState } from 'react';
import { Link } from 'react-router-dom';
import { api } from '../api/client';
import { Chip, ErrorBox, Money, PageHeader, Table, Tile, clsx, PageSkeleton } from '../components/ui';
import { fmtDay, fmtMonth } from '../lib/dates';
import { sum } from '../lib/money';

export interface NcMonthSummary {
  month: string;
  calculated: boolean;
  total: string;
  paid: string;
  outstanding: string;
  status: string;
  dueDate: string;
  overdue: boolean;
  changedSinceCalculation: boolean;
  liveTotal: string;
  unpriced: number;
}

export const NC_STATUS: Record<string, { label: string; tone: 'ok' | 'warn' | 'expense' | 'muted' | 'sky' }> = {
  NOT_CALCULATED: { label: 'Not calculated', tone: 'muted' },
  UNPAID: { label: 'Unpaid', tone: 'expense' },
  PARTIAL: { label: 'Partly paid', tone: 'warn' },
  PAID: { label: 'Paid', tone: 'ok' },
  NOTHING_DUE: { label: 'Nothing due', tone: 'sky' },
};

export default function NationalCommitteePage() {
  const [year, setYear] = useState(new Date().getFullYear());
  const q = useQuery({ queryKey: ['nc', year], queryFn: () => api<{ year: number; months: NcMonthSummary[] }>('/national-committee', { query: { year } }) });
  return (
    <>
      <PageHeader
        eyebrow="AIESEC in Tunisia"
        title="National Committee"
        subtitle="What the LC owes each month: the fixed payment plus a royalty per approval and realization. Unpaid amounts never post."
        actions={
          <div className="flex items-center gap-1 rounded-xl border-[1.5px] border-line/25 bg-card p-1">
            <button className="rounded-lg p-1.5 hover:bg-sunken" onClick={() => setYear((y) => y - 1)} aria-label="Previous year"><ChevronLeft className="h-4 w-4" /></button>
            <span className="px-3 font-black">{year}</span>
            <button className="rounded-lg p-1.5 hover:bg-sunken" onClick={() => setYear((y) => y + 1)} aria-label="Next year"><ChevronRight className="h-4 w-4" /></button>
          </div>
        }
      />
      {q.isLoading ? (
        <PageSkeleton />
      ) : q.error ? (
        <ErrorBox error={q.error} />
      ) : (
        <>
          <div className="mb-5 grid gap-4 sm:grid-cols-3">
            <Tile className="p-5">
              <div className="text-sm font-bold text-muted">Owed in {year}</div>
              <Money value={sum(q.data!.months, (m) => m.total).toFixed(3)} className="text-2xl font-black" />
            </Tile>
            <Tile className="p-5">
              <div className="text-sm font-bold text-muted">Paid</div>
              <Money value={sum(q.data!.months, (m) => m.paid).toFixed(3)} tone="income" className="text-2xl font-black" />
            </Tile>
            <Tile className="p-5">
              <div className="text-sm font-bold text-muted">Still to pay</div>
              <Money value={sum(q.data!.months, (m) => m.outstanding).toFixed(3)} tone="expense" className="text-2xl font-black" />
            </Tile>
          </div>
          <Tile className="overflow-hidden">
            <Table
              head={
                <>
                  <th className="px-5 py-3">Month</th>
                  <th className="px-3 py-3">Status</th>
                  <th className="px-3 py-3">Due</th>
                  <th className="px-3 py-3 text-right">Total</th>
                  <th className="px-3 py-3 text-right">Paid</th>
                  <th className="px-5 py-3 text-right">Still to pay</th>
                </>
              }
            >
              {q.data!.months.map((m) => (
                <tr key={m.month} className="hover:bg-sunken">
                  <td className="px-5 py-3">
                    <Link to={`/national-committee/${m.month}`} className="font-black hover:underline">
                      {fmtMonth(m.month)}
                    </Link>
                    {m.changedSinceCalculation && <div className="text-xs font-bold text-warn">Changed since calculation</div>}
                  </td>
                  <td className="px-3 py-3"><Chip tone={NC_STATUS[m.status]?.tone ?? 'muted'}>{NC_STATUS[m.status]?.label ?? m.status}</Chip></td>
                  <td className={clsx('whitespace-nowrap px-3 py-3', m.overdue ? 'font-bold text-expense' : 'text-muted')}>{fmtDay(m.dueDate)}{m.overdue && ' · overdue'}</td>
                  <td className="px-3 py-3 text-right"><Money value={m.total} unit={false} /></td>
                  <td className="px-3 py-3 text-right"><Money value={m.paid} unit={false} /></td>
                  <td className="px-5 py-3 text-right font-black"><Money value={m.outstanding} unit={false} /></td>
                </tr>
              ))}
            </Table>
          </Tile>
        </>
      )}
    </>
  );
}
