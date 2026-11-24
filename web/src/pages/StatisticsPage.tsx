import { useQuery } from '@tanstack/react-query';
import { useState } from 'react';
import { Bar, BarChart, CartesianGrid, Legend, ResponsiveContainer, Tooltip, XAxis, YAxis } from 'recharts';
import { api } from '../api/client';
import { ErrorBox, Money, PageHeader, SectionTitle, Segmented, Tile, PageSkeleton } from '../components/ui';
import { fmtMonth } from '../lib/dates';
import { shortAccount } from '../lib/domain';
import { fmt } from '../lib/money';

interface Stats {
  range: { from: string; to: string; months: number };
  monthly: { month: string; label: string; income: string; expenses: string; net: string; apds: number; realizations: number }[];
  averages: { income: string; expenses: string; net: string };
  best: string | null;
  worst: string | null;
  totals: { income: string; expenses: string; net: string };
  topIncome: { name: string; amount: string; share: string }[];
  topExpenses: { name: string; amount: string; share: string }[];
  exchange: { category: string; count: number; expected?: string; paid?: string }[];
  nationalCommittee: { year: number; total: string; paid: string; outstanding: string };
}

export default function StatisticsPage() {
  const [months, setMonths] = useState<'3' | '6' | '12'>('6');
  const q = useQuery({ queryKey: ['statistics', months], queryFn: () => api<Stats>('/statistics', { query: { months } }) });
  return (
    <>
      <PageHeader eyebrow="Reports" title="Statistics" subtitle="How the LC is doing month by month: income, costs and exchanges." actions={<Segmented value={months} onChange={setMonths} options={[{ value: '3', label: '3 months' }, { value: '6', label: '6 months' }, { value: '12', label: '12 months' }]} />} />
      {q.isLoading ? (
        <PageSkeleton />
      ) : q.error ? (
        <ErrorBox error={q.error} />
      ) : (
        (() => {
          const s = q.data!;
          // Chart heights only: the figures shown are the exact decimal strings.
          const data = s.monthly.map((m) => ({ ...m, short: m.label.slice(0, 3), Income: Number(m.income), Costs: Number(m.expenses) }));
          return (
            <>
              <div className="mb-5 grid gap-4 sm:grid-cols-2 xl:grid-cols-4">
                <Tile className="p-5"><div className="text-sm font-bold text-muted">Income</div><Money value={s.totals.income} tone="income" className="text-2xl font-black" /><div className="text-xs text-muted">avg {fmt(s.averages.income)} / month</div></Tile>
                <Tile className="p-5"><div className="text-sm font-bold text-muted">Costs</div><Money value={s.totals.expenses} tone="expense" className="text-2xl font-black" /><div className="text-xs text-muted">avg {fmt(s.averages.expenses)} / month</div></Tile>
                <Tile className="p-5"><div className="text-sm font-bold text-muted">Net</div><Money value={s.totals.net} tone="auto" sign className="text-2xl font-black" /><div className="text-xs text-muted">avg {fmt(s.averages.net)} / month</div></Tile>
                <Tile className="p-5"><div className="text-sm font-bold text-muted">Best · worst month</div><div className="mt-1 font-black">{s.best ? fmtMonth(s.best) : '—'}</div><div className="text-sm text-muted">{s.worst ? fmtMonth(s.worst) : '—'}</div></Tile>
              </div>
              <Tile className="p-6">
                <SectionTitle>Month by month</SectionTitle>
                <div className="h-80">
                  <ResponsiveContainer width="100%" height="100%">
                    <BarChart data={data} barGap={4}>
                      <CartesianGrid vertical={false} stroke="rgb(var(--line) / .12)" />
                      <XAxis dataKey="short" tickLine={false} axisLine={false} tick={{ fill: 'rgb(var(--muted))', fontSize: 12 }} />
                      <YAxis tickLine={false} axisLine={false} tick={{ fill: 'rgb(var(--muted))', fontSize: 12 }} width={60} />
                      <Tooltip
                        cursor={{ fill: 'rgb(var(--sunken))' }}
                        content={({ payload }) => {
                          const m = payload?.[0]?.payload as (typeof data)[number] | undefined;
                          return m ? (
                            <div className="tile space-y-1 px-3 py-2 text-sm">
                              <div className="font-black">{m.label}</div>
                              <div>In <Money value={m.income} tone="income" /></div>
                              <div>Out <Money value={m.expenses} tone="expense" /></div>
                              <div>Net <Money value={m.net} tone="auto" sign /></div>
                              <div className="text-muted">{m.apds} approvals · {m.realizations} realizations</div>
                            </div>
                          ) : null;
                        }}
                      />
                      <Legend wrapperStyle={{ fontSize: 13, fontWeight: 700 }} />
                      <Bar dataKey="Income" fill="rgb(var(--mint))" stroke="rgb(var(--line))" strokeWidth={1.5} radius={[5, 5, 0, 0]} />
                      <Bar dataKey="Costs" fill="rgb(var(--brand))" stroke="rgb(var(--line))" strokeWidth={1.5} radius={[5, 5, 0, 0]} />
                    </BarChart>
                  </ResponsiveContainer>
                </div>
              </Tile>
              <div className="mt-5 grid gap-5 lg:grid-cols-2">
                <TopList title="Where the money came from" rows={s.topIncome} color="bg-mint" />
                <TopList title="Where the money went" rows={s.topExpenses} color="bg-brand" />
              </div>
              <Tile className="mt-5 p-6">
                <SectionTitle>National Committee {s.nationalCommittee.year}</SectionTitle>
                <div className="grid gap-4 sm:grid-cols-3">
                  <div><div className="text-sm font-bold text-muted">Owed</div><Money value={s.nationalCommittee.total} className="text-xl font-black" /></div>
                  <div><div className="text-sm font-bold text-muted">Paid</div><Money value={s.nationalCommittee.paid} tone="income" className="text-xl font-black" /></div>
                  <div><div className="text-sm font-bold text-muted">Still to pay</div><Money value={s.nationalCommittee.outstanding} tone="expense" className="text-xl font-black" /></div>
                </div>
              </Tile>
            </>
          );
        })()
      )}
    </>
  );
}

function TopList({ title, rows, color }: { title: string; rows: { name: string; amount: string; share: string }[]; color: string }) {
  return (
    <Tile className="p-6">
      <SectionTitle>{title}</SectionTitle>
      {rows.length === 0 ? (
        <p className="text-sm text-muted">Nothing yet.</p>
      ) : (
        <ul className="space-y-3">
          {rows.map((r) => (
            <li key={r.name}>
              <div className="mb-1 flex justify-between gap-3 text-sm">
                <span className="truncate font-bold">{shortAccount(r.name)}</span>
                <Money value={r.amount} unit={false} />
              </div>
              <div className="h-2.5 overflow-hidden rounded-full border border-line/30 bg-sunken">
                <div className={`h-full ${color}`} style={{ width: `${Math.min(100, Number(r.share))}%` }} />
              </div>
            </li>
          ))}
        </ul>
      )}
    </Tile>
  );
}
