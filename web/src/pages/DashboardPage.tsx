import { useQuery } from '@tanstack/react-query';
import { AlertCircle, ArrowDownLeft, ArrowRight, ArrowUpRight, CalendarClock, Globe2, Landmark, Plus, ShieldCheck, Target, Users, Wallet } from 'lucide-react';
import { Link } from 'react-router-dom';
import { Bar, BarChart, Cell, ReferenceLine, ResponsiveContainer, Tooltip, XAxis, YAxis } from 'recharts';
import { api } from '../api/client';
import { Chip, DiceLoader, ErrorBox, Money, PageHeader, SectionTitle, Tile, clsx } from '../components/ui';
import { useAuth } from '../lib/auth';
import { fmtDay } from '../lib/dates';
import { LOCATION_LABEL, LOCATIONS, type Location } from '../lib/domain';
import { D, fmt } from '../lib/money';

interface Dashboard {
  budget: null | {
    semesterId: string;
    semester: string;
    elapsedPercent: number;
    revenue: { planned: string; actual: string } | Record<string, string>;
    costs: Record<string, string>;
    net: Record<string, string>;
    alerts: number;
    warnings: number;
    topAdvice: { tone: string; text?: string; message?: string } | null;
  };
  approvalsPending: number;
  treasury: { locations: Record<Location, string>; total: string };
  members: { memberHeldFunds: string; owedToMembers: string; memberAdvances: string };
  thisMonth: { month: string; range: { label: string }; income: string; expenses: string; net: string; result: string };
  trend: { month: string; label: string; net: string; result: string }[];
  attention: {
    memberHeldFunds: { count: number; total: string };
    owedToMembers: { count: number; total: string };
    memberAdvances: { count: number; total: string };
    staleDrafts: number;
    stalePending: number;
    staleDays: number;
  };
  exchange: { outstanding: string; unpaidCount: number; needsReviewCount: number };
  nationalCommittee: { month: string; total: string; paid: string; outstanding: string; status: string; dueDate: string; overdue: boolean; calculated: boolean }[];
  todos: { open: number; overdue: number; dueToday: number; next: { id: string; title: string; dueDate: string | null; priority: string; overdue: boolean; dueToday: boolean }[] };
}

const LOC_STYLE: Record<Location, string> = {
  BANK_1: 'bg-sky',
  BANK_2: 'bg-gold',
  PETTY_CASH: 'bg-mint',
};

export default function DashboardPage() {
  const { user, canEdit } = useAuth();
  const q = useQuery({ queryKey: ['dashboard'], queryFn: () => api<Dashboard>('/dashboard'), refetchInterval: 60_000 });
  if (q.isLoading) return <DiceLoader />;
  if (q.error) return <ErrorBox error={q.error} onRetry={() => q.refetch()} />;
  const d = q.data!;
  const hour = new Date().getHours();
  const hello = hour < 12 ? 'Good morning' : hour < 18 ? 'Good afternoon' : 'Good evening';
  const net = D(d.thisMonth.net);

  return (
    <>
      <PageHeader
        eyebrow={d.thisMonth.range.label}
        title={`${hello}, ${user?.fullName.split(' ')[0]}`}
        subtitle="Where the LC money stands right now, from the same books as the app."
        actions={
          canEdit && (
            <>
              <Link to="/treasury" className="btn-secondary">
                <Wallet className="h-4 w-4" /> Treasury move
              </Link>
              <Link to="/transactions?new=1" className="btn-primary">
                <Plus className="h-4 w-4" /> New transaction
              </Link>
            </>
          )
        }
      />

      {/* Treasury hero */}
      <div className="grid gap-5 xl:grid-cols-[1.4fr_1fr]">
        <Tile className="relative overflow-hidden animate-rise">
          <div className="relative border-b-[1.5px] border-line bg-gradient-to-br from-hero to-hero-2 px-6 py-5 text-white">
            <div className="halftone absolute inset-0" />
            <div className="relative flex flex-wrap items-end justify-between gap-4">
              <div>
                <div className="text-[11px] font-black uppercase tracking-[0.22em] text-white/80">Treasury total</div>
                <div className="num mt-1 text-4xl font-black tracking-tight md:text-5xl">
                  {fmt(d.treasury.total)} <span className="text-xl opacity-75">TND</span>
                </div>
                <div className="mt-1 text-sm text-white/80">UIB + Attijari + Petty Cash. Money members hold is not included.</div>
              </div>
              <Link to="/treasury" className="inline-flex items-center gap-1.5 rounded-xl border-2 border-white/80 px-3 py-1.5 text-sm font-black hover:bg-white/10">
                Open treasury <ArrowRight className="h-4 w-4" />
              </Link>
            </div>
          </div>
          <div className="grid divide-y-[1.5px] divide-line/10 sm:grid-cols-3 sm:divide-x-[1.5px] sm:divide-y-0">
            {LOCATIONS.map((l) => (
              <Link key={l} to={`/treasury?location=${l}`} className="group flex items-center gap-3 px-6 py-5 hover:bg-sunken">
                <span className={clsx('h-10 w-2.5 rounded-sm border-[1.5px] border-line', LOC_STYLE[l])} />
                <div className="min-w-0">
                  <div className="text-sm font-bold text-muted">{LOCATION_LABEL[l]}</div>
                  <Money value={d.treasury.locations[l]} className="text-xl font-black" />
                </div>
              </Link>
            ))}
          </div>
        </Tile>

        <Tile className="flex flex-col p-6 animate-rise [animation-delay:.05s]">
          <SectionTitle action={<Link className="btn-ghost -mr-3" to="/reports/pnl">P&amp;L <ArrowRight className="h-4 w-4" /></Link>}>This month</SectionTitle>
          <div className="grid grid-cols-3 gap-4">
            <div>
              <div className="flex items-center gap-1 text-sm font-bold text-muted"><ArrowDownLeft className="h-4 w-4 text-income" /> In</div>
              <Money value={d.thisMonth.income} tone="income" className="text-lg font-black" unit={false} />
            </div>
            <div>
              <div className="flex items-center gap-1 text-sm font-bold text-muted"><ArrowUpRight className="h-4 w-4 text-expense" /> Out</div>
              <Money value={d.thisMonth.expenses} tone="expense" className="text-lg font-black" unit={false} />
            </div>
            <div>
              <div className="text-sm font-bold text-muted">Result</div>
              <Money value={d.thisMonth.net} tone="auto" sign className="text-lg font-black" unit={false} />
            </div>
          </div>
          <div className="mt-3">
            <Chip tone={net.gt(0) ? 'ok' : net.lt(0) ? 'expense' : 'muted'}>{net.gt(0) ? 'Surplus' : net.lt(0) ? 'Deficit' : 'Break even'}</Chip>
          </div>
          <div className="mt-4 h-36 min-h-[144px] shrink-0">
            <ResponsiveContainer width="100%" height="100%">
              <BarChart data={d.trend.map((t) => ({ ...t, v: Number(t.net), short: t.label.slice(0, 3) }))} margin={{ top: 4, right: 0, left: 0, bottom: 0 }}>
                <XAxis dataKey="short" tickLine={false} axisLine={false} tick={{ fontSize: 12, fill: 'rgb(var(--muted))' }} />
                <YAxis hide />
                <ReferenceLine y={0} stroke="rgb(var(--line) / .3)" />
                <Tooltip
                  cursor={{ fill: 'rgb(var(--sunken))' }}
                  content={({ payload }) =>
                    payload?.[0] ? (
                      <div className="tile px-3 py-2 text-sm">
                        <div className="font-bold">{payload[0].payload.label}</div>
                        <Money value={payload[0].payload.net} tone="auto" sign />
                      </div>
                    ) : null
                  }
                />
                <Bar dataKey="v" radius={[5, 5, 5, 5]} stroke="rgb(var(--line))" strokeWidth={1.5}>
                  {d.trend.map((t) => (
                    <Cell key={t.month} fill={D(t.net).gte(0) ? 'rgb(var(--mint))' : 'rgb(var(--brand))'} />
                  ))}
                </Bar>
              </BarChart>
            </ResponsiveContainer>
          </div>
        </Tile>
      </div>

      {/* Needs attention */}
      <div className="mt-5 grid gap-5 md:grid-cols-2 xl:grid-cols-4">
        <AttentionTile
          to="/approvals"
          icon={<ShieldCheck />}
          color="bg-brand"
          title="Approvals"
          value={d.approvalsPending}
          text={d.approvalsPending === 1 ? 'change waits for VP Finance' : 'changes wait for VP Finance'}
        />
        <AttentionTile
          to="/people"
          icon={<Users />}
          color="bg-gold"
          title="Members"
          value={<Money value={d.members.memberHeldFunds} unit={false} />}
          text={`held by ${d.attention.memberHeldFunds.count} · owed ${fmt(d.members.owedToMembers)} · given ${fmt(d.members.memberAdvances)}`}
        />
        <AttentionTile
          to="/operations"
          icon={<Globe2 />}
          color="bg-mint"
          title="Exchange owed"
          value={<Money value={d.exchange.outstanding} unit={false} />}
          text={`${d.exchange.unpaidCount} not fully paid · ${d.exchange.needsReviewCount} to review`}
        />
        <AttentionTile
          to="/transactions?status=DRAFT"
          icon={<AlertCircle />}
          color="bg-sky"
          title="Waiting records"
          value={d.attention.staleDrafts + d.attention.stalePending}
          text={`drafts or pending older than ${d.attention.staleDays} days`}
        />
      </div>

      <div className="mt-5 grid gap-5 xl:grid-cols-3">
        {/* National Committee */}
        <Tile className="p-6 xl:col-span-2">
          <SectionTitle action={<Link className="btn-ghost -mr-3" to="/national-committee">All months <ArrowRight className="h-4 w-4" /></Link>}>
            <span className="flex items-center gap-2"><Landmark className="h-5 w-5 text-brand" /> National Committee</span>
          </SectionTitle>
          {d.nationalCommittee.length === 0 ? (
            <p className="text-sm text-muted">Nothing due.</p>
          ) : (
            <div className="divide-y divide-line/10">
              {d.nationalCommittee.map((n) => (
                <Link key={n.month} to={`/national-committee/${n.month}`} className="-mx-2 flex flex-wrap items-center justify-between gap-3 rounded-lg px-2 py-3 hover:bg-sunken">
                  <div>
                    <div className="font-black">{n.month}</div>
                    <div className={clsx('text-sm', n.overdue ? 'font-bold text-expense' : 'text-muted')}>
                      {n.overdue ? 'Overdue · ' : 'Due '} {fmtDay(n.dueDate)} {!n.calculated && '· not calculated yet'}
                    </div>
                  </div>
                  <div className="text-right">
                    <Money value={n.outstanding} className="font-black" />
                    <div className="text-xs text-muted">of {fmt(n.total)} TND</div>
                  </div>
                </Link>
              ))}
            </div>
          )}
        </Tile>

        {/* To-dos and budget */}
        <div className="flex flex-col gap-5">
          <Tile className="p-6">
            <SectionTitle action={<Link className="btn-ghost -mr-3" to="/planner">Open <ArrowRight className="h-4 w-4" /></Link>}>
              <span className="flex items-center gap-2"><CalendarClock className="h-5 w-5 text-brand" /> My To-Dos</span>
            </SectionTitle>
            <div className="mb-3 flex gap-2">
              <Chip>{d.todos.open} open</Chip>
              {d.todos.overdue > 0 && <Chip tone="expense">{d.todos.overdue} overdue</Chip>}
              {d.todos.dueToday > 0 && <Chip tone="warn">{d.todos.dueToday} today</Chip>}
            </div>
            {d.todos.next.length === 0 ? (
              <p className="text-sm text-muted">Nothing on your list.</p>
            ) : (
              <ul className="space-y-2">
                {d.todos.next.map((t) => (
                  <li key={t.id} className="flex items-center justify-between gap-2 text-sm">
                    <span className="truncate font-bold">{t.title}</span>
                    <span className={clsx('shrink-0', t.overdue ? 'font-bold text-expense' : 'text-muted')}>{t.dueDate ? fmtDay(t.dueDate) : ''}</span>
                  </li>
                ))}
              </ul>
            )}
          </Tile>
          {d.budget && (
            <Tile className="p-6">
              <SectionTitle action={<Link className="btn-ghost -mr-3" to="/planner/budget">Budget <ArrowRight className="h-4 w-4" /></Link>}>
                <span className="flex items-center gap-2"><Target className="h-5 w-5 text-brand" /> {d.budget.semester}</span>
              </SectionTitle>
              <div className="h-3 overflow-hidden rounded-full border-[1.5px] border-line bg-sunken">
                <div className="h-full bg-gold" style={{ width: `${Math.min(100, d.budget.elapsedPercent)}%` }} />
              </div>
              <div className="mt-2 text-sm text-muted">{Math.round(d.budget.elapsedPercent)}% of the semester gone</div>
              <div className="mt-3 flex gap-2">
                {d.budget.alerts > 0 && <Chip tone="expense">{d.budget.alerts} alerts</Chip>}
                {d.budget.warnings > 0 && <Chip tone="warn">{d.budget.warnings} warnings</Chip>}
              </div>
            </Tile>
          )}
        </div>
      </div>
    </>
  );
}

function AttentionTile({ to, icon, color, title, value, text }: { to: string; icon: React.ReactNode; color: string; title: string; value: React.ReactNode; text: string }) {
  return (
    <Link to={to} className="tile group overflow-hidden transition hover:-translate-y-0.5 hover:shadow-tile-lg">
      <div className={clsx('h-2.5 border-b-[1.5px] border-line', color)} />
      <div className="p-5">
        <div className="flex items-center justify-between text-muted [&_svg]:h-5 [&_svg]:w-5">
          <span className="text-sm font-bold">{title}</span>
          {icon}
        </div>
        <div className="num mt-2 text-3xl font-black tracking-tight">{value}</div>
        <div className="mt-1 text-sm text-muted">{text}</div>
      </div>
    </Link>
  );
}
