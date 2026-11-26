import { useInfiniteQuery, useQuery, useQueryClient } from '@tanstack/react-query';
import { ArrowDownToLine, ArrowLeftRight, ArrowUpFromLine, Gift, HandCoins, Landmark, RotateCcw, Undo2, Wallet } from 'lucide-react';
import { useState } from 'react';
import { Link } from 'react-router-dom';
import { useUrlState } from '../hooks/useUrlState';
import { api } from '../api/client';
import TermOpeningCard, { useTerm } from '../components/TermOpeningCard';
import TreasuryOperationForm, { type OperationKind } from '../components/TreasuryOperationForm';
import { Chip, PageSkeleton, EmptyState, ErrorBox, Money, PageHeader, SectionTitle, Segmented, Table, Tile, clsx, errorText, useConfirm, useToast } from '../components/ui';
import { useAuth } from '../lib/auth';
import { fmtDay, fmtTime } from '../lib/dates';
import { LOCATION_LABEL, LOCATIONS, type Location, type PersonRef } from '../lib/domain';
import { fmt } from '../lib/money';

interface Balances {
  locations: Record<Location, string>;
  treasuryTotal: string;
  memberHeldFunds: string;
  owedToMembers: string;
  memberAdvances: string;
  loansPayable: string;
  correctionsSuspense: string;
  openingBalanceSet: Record<Location, boolean>;
}
interface Positions {
  memberHeldFunds: { person: PersonRef; amount: string }[];
  owedToMembers: { person: PersonRef; amount: string }[];
  memberAdvances: { person: PersonRef; amount: string }[];
}
interface Movement {
  id: string;
  type: string;
  activity: string;
  nature: string | null;
  amount: string;
  date: string;
  fromLocation: Location | null;
  toLocation: Location | null;
  person: PersonRef | null;
  description: string | null;
  reversed: boolean;
  reversedAt: string | null;
  createdBy: { fullName: string } | null;
  createdAt: string;
}
interface Statement {
  openingBalance: string;
  closingBalance: string;
  items: { date: string; description: string; sourceType: string; sourceId: string; isReversal: boolean; change: string; balance: string }[];
  nextCursor: string | null;
}

const ACTIVITY_LABEL: Record<string, string> = {
  TRANSFER: 'Transfer',
  DEPOSIT: 'Deposit',
  WITHDRAWAL: 'Withdrawal',
  MEMBER_HANDOVER: 'Member hands over',
  MEMBER_REIMBURSEMENT: 'Reimbursement',
  ADVANCE_TO_MEMBER: 'Given to a member',
  ADVANCE_RETURN: 'Member returned money',
  OPENING_BALANCE: 'Opening balance',
};
const LOC_COLOR: Record<Location, string> = { BANK_1: 'bg-sky', BANK_2: 'bg-gold', PETTY_CASH: 'bg-mint' };

export default function TreasuryPage() {
  const { canEdit, isVp } = useAuth();
  // Tab, location and an open operation live in the address bar (links from search and Home work).
  const [u, setU] = useUrlState({ tab: 'overview', location: 'BANK_1', op: '' });
  const tab = u.tab as 'overview' | 'members' | 'activity';
  const setTab = (t: string) => setU({ tab: t });
  const location = (LOCATIONS.includes(u.location as Location) ? u.location : 'BANK_1') as Location;
  const setLocation = (l: Location) => setU({ location: l });
  const [opPerson, setOpPerson] = useState<PersonRef | undefined>();
  const op = u.op && canEdit ? { kind: u.op as OperationKind, person: opPerson } : null;
  const setOp = (o: { kind: OperationKind; person?: PersonRef } | null) => {
    setOpPerson(o?.person);
    setU({ op: o?.kind ?? '' });
  };
  const b = useQuery({ queryKey: ['treasury', 'balances'], queryFn: () => api<Balances>('/treasury/balances') });
  const pos = useQuery({ queryKey: ['treasury', 'positions'], queryFn: () => api<Positions>('/treasury/member-positions') });

  if (b.isLoading) return <PageSkeleton />;
  if (b.error) return <ErrorBox error={b.error} onRetry={() => b.refetch()} />;
  const bal = b.data!;
  const unsetOpening = LOCATIONS.some((l) => !bal.openingBalanceSet[l]);

  const actions: { kind: OperationKind; label: string; icon: React.ReactNode; show?: boolean }[] = [
    { kind: 'transfer', label: 'Transfer', icon: <ArrowLeftRight /> },
    { kind: 'deposit', label: 'Deposit', icon: <ArrowDownToLine /> },
    { kind: 'withdrawal', label: 'Withdrawal', icon: <ArrowUpFromLine /> },
    { kind: 'handover', label: 'Member hands over', icon: <HandCoins /> },
    { kind: 'advance', label: 'Give to a member', icon: <Gift /> },
    { kind: 'advanceReturn', label: 'Member returns money', icon: <Undo2 /> },
    { kind: 'reimbursement', label: 'Reimburse a member', icon: <Wallet /> },
    { kind: 'openingBalance', label: 'Opening balance', icon: <Landmark />, show: isVp && unsetOpening },
  ];

  return (
    <>
      <PageHeader eyebrow="Where the money is" title="Treasury" subtitle="UIB, Attijari and Petty Cash, plus the LC money members hold. Moves here never touch the P&L." />

      <div className="grid gap-5 lg:grid-cols-4">
        <Tile className="relative overflow-hidden lg:col-span-1">
          <div className="relative h-full bg-gradient-to-br from-hero to-hero-2 p-6 text-white">
            <div className="halftone absolute inset-0" />
            <div className="relative">
              <div className="text-[11px] font-black uppercase tracking-[0.22em] text-white/80">Treasury total</div>
              <div className="num mt-2 text-3xl font-black">{fmt(bal.treasuryTotal)}</div>
              <div className="text-sm font-bold text-white/70">TND</div>
            </div>
          </div>
        </Tile>
        {LOCATIONS.map((l) => (
          <button key={l} onClick={() => (setLocation(l), setTab('overview'))} className={clsx('tile overflow-hidden text-left transition hover:-translate-y-0.5', location === l && tab === 'overview' && 'ring-4 ring-brand/20')}>
            <div className={clsx('h-3 border-b-[1.5px] border-line', LOC_COLOR[l])} />
            <div className="p-5">
              <div className="flex items-center justify-between">
                <span className="text-sm font-bold text-muted">{LOCATION_LABEL[l]}</span>
                {!bal.openingBalanceSet[l] && <Chip tone="warn">No opening balance</Chip>}
              </div>
              <Money value={bal.locations[l]} className="mt-1 block text-2xl font-black" />
            </div>
          </button>
        ))}
      </div>

      <TermOpeningCard />

      {canEdit && (
        <Tile className="mt-5 p-4">
          <div className="flex flex-wrap gap-2">
            {actions
              .filter((a) => a.show !== false)
              .map((a) => (
                <button key={a.kind} className="btn-secondary [&_svg]:h-4 [&_svg]:w-4" onClick={() => setOp({ kind: a.kind })}>
                  <span className="text-brand">{a.icon}</span> {a.label}
                </button>
              ))}
          </div>
        </Tile>
      )}

      <div className="mb-4 mt-6">
        <Segmented
          value={tab}
          onChange={setTab}
          options={[
            { value: 'overview', label: `${LOCATION_LABEL[location]} statement` },
            { value: 'members', label: 'Members' },
            { value: 'activity', label: 'All operations' },
          ]}
        />
      </div>

      {tab === 'overview' && <LocationStatement location={location} />}
      {tab === 'members' && (
        <div className="grid gap-5 lg:grid-cols-3">
          <PositionList title="LC money members hold" hint="Collected, not handed over yet." items={pos.data?.memberHeldFunds} total={bal.memberHeldFunds} action={canEdit ? (p) => setOp({ kind: 'handover', person: p }) : undefined} actionLabel="Hand over" />
          <PositionList title="Given to members" hint="Not spent or returned yet." items={pos.data?.memberAdvances} total={bal.memberAdvances} action={canEdit ? (p) => setOp({ kind: 'advanceReturn', person: p }) : undefined} actionLabel="Returns money" />
          <PositionList title="The LC owes members" hint="They paid with their own money." items={pos.data?.owedToMembers} total={bal.owedToMembers} action={canEdit ? (p) => setOp({ kind: 'reimbursement', person: p }) : undefined} actionLabel="Reimburse" />
        </div>
      )}
      {tab === 'activity' && <Activity />}

      {op && <TreasuryOperationForm kind={op.kind} presetPerson={op.person} openingSet={bal.openingBalanceSet} onClose={() => setOp(null)} />}
    </>
  );
}

function PositionList({ title, hint, items, total, action, actionLabel }: { title: string; hint: string; items?: { person: PersonRef; amount: string }[]; total: string; action?: (p: PersonRef) => void; actionLabel: string }) {
  return (
    <Tile className="p-5">
      <SectionTitle action={<Money value={total} className="font-black" />}>{title}</SectionTitle>
      <p className="-mt-2 mb-3 text-sm text-muted">{hint}</p>
      {!items?.length ? (
        <p className="py-4 text-sm text-muted">Nobody.</p>
      ) : (
        <ul className="divide-y divide-line/10">
          {items.map((i) => (
            <li key={i.person.id} className="flex items-center justify-between gap-3 py-2.5">
              <Link to={`/people/${i.person.id}`} className="truncate font-bold hover:underline">
                {i.person.fullName}
              </Link>
              <div className="flex items-center gap-2">
                <Money value={i.amount} className="font-bold" unit={false} />
                {action && (
                  <button className="btn-ghost px-2 py-1 text-xs" onClick={() => action(i.person)}>
                    {actionLabel}
                  </button>
                )}
              </div>
            </li>
          ))}
        </ul>
      )}
    </Tile>
  );
}

function LocationStatement({ location }: { location: Location }) {
  const [period, setPeriod] = useState<'this_month' | 'this_week' | 'term' | 'last_term' | 'all'>('this_month');
  const term = useTerm().data;
  const q = useInfiniteQuery({
    queryKey: ['treasury', 'statement', location, period, term?.startYear],
    enabled: (period !== 'term' && period !== 'last_term') || !!term,
    queryFn: ({ pageParam }) => api<Statement>(`/treasury/locations/${location}/movements`, { query: {
        ...(period === 'term' || period === 'last_term'
          ? { dateFrom: (period === 'term' ? term : term?.previous)?.from, dateTo: (period === 'term' ? term : term?.previous)?.to }
          : { period: period === 'all' ? undefined : period }),
        ...(period === 'all' ? { dateFrom: '2000-01-01' } : {}),
        cursor: pageParam,
        limit: 50,
        order: 'desc',
      } }),
    initialPageParam: undefined as string | undefined,
    getNextPageParam: (p) => p.nextCursor ?? undefined,
  });
  const first = q.data?.pages[0];
  const rows = q.data?.pages.flatMap((p) => p.items) ?? [];
  return (
    <Tile className="overflow-hidden">
      <div className="flex flex-wrap items-center justify-between gap-3 border-b-[1.5px] border-line/15 p-4">
        <div className="flex gap-6">
          <div>
            <div className="text-xs font-bold text-muted">Opening</div>
            <Money value={first?.openingBalance} className="font-black" />
          </div>
          <div>
            <div className="text-xs font-bold text-muted">Closing</div>
            <Money value={first?.closingBalance} className="font-black" />
          </div>
        </div>
        <Segmented
          size="sm"
          value={period}
          onChange={setPeriod}
          options={[
            { value: 'this_week', label: 'This week' },
            { value: 'this_month', label: 'This month' },
            { value: 'term', label: term ? `Term ${term.label}` : 'This term' },
            { value: 'last_term', label: term ? `Term ${term.previous.label}` : 'Last term' },
            { value: 'all', label: 'All' },
          ]}
        />
      </div>
      {q.isLoading ? (
        <PageSkeleton />
      ) : q.error ? (
        <div className="p-4"><ErrorBox error={q.error} /></div>
      ) : rows.length === 0 ? (
        <EmptyState title="No money moved here" body="Nothing in this period." />
      ) : (
        <>
          <Table
            head={
              <>
                <th className="px-5 py-3">Date</th>
                <th className="px-3 py-3">What</th>
                <th className="px-3 py-3 text-right">Change</th>
                <th className="px-5 py-3 text-right">Balance</th>
              </>
            }
          >
            {rows.map((r, i) => (
              <tr key={i} className={clsx(r.isReversal && 'opacity-70')}>
                <td className="whitespace-nowrap px-5 py-3 text-muted">{fmtDay(r.date)}</td>
                <td className="px-3 py-3">
                  {r.sourceType === 'FINANCIAL_EVENT' ? (
                    <Link to={`/transactions/${r.sourceId}`} className="font-bold hover:underline">
                      {r.description}
                    </Link>
                  ) : (
                    <span className="font-bold">{r.description}</span>
                  )}
                  {r.isReversal && <span className="chip ml-2 border-expense/40 text-expense">Reversal</span>}
                </td>
                <td className="px-3 py-3 text-right font-bold">
                  <Money value={r.change} tone="auto" sign unit={false} />
                </td>
                <td className="num px-5 py-3 text-right">{fmt(r.balance)}</td>
              </tr>
            ))}
          </Table>
          {q.hasNextPage && (
            <div className="p-4 text-center">
              <button className="btn-secondary" onClick={() => q.fetchNextPage()} disabled={q.isFetchingNextPage}>
                Show more
              </button>
            </div>
          )}
        </>
      )}
    </Tile>
  );
}

function Activity() {
  const qc = useQueryClient();
  const toast = useToast();
  const confirm = useConfirm();
  const { canEdit, isVp } = useAuth();
  const q = useInfiniteQuery({
    queryKey: ['treasury', 'activity'],
    queryFn: ({ pageParam }) => api<{ items: Movement[]; nextCursor: string | null }>('/treasury/movements', { query: { cursor: pageParam, limit: 40 } }),
    initialPageParam: undefined as string | undefined,
    getNextPageParam: (p) => p.nextCursor ?? undefined,
  });
  const reverse = async (m: Movement) => {
    const { ok, reason } = await confirm({ title: 'Reverse this operation?', body: `${ACTIVITY_LABEL[m.activity] ?? m.activity}, ${fmt(m.amount)} TND. A reversal entry cancels it.`, confirm: 'Reverse', danger: true, reason: 'Why reverse it?' });
    if (!ok) return;
    try {
      const res = await api<{ approval?: unknown }>(`/treasury/movements/${m.id}/reverse`, { method: 'POST', body: { reason } });
      toast(res?.approval ? 'Reversal sent to VP Finance for approval.' : 'Operation reversed.');
      qc.invalidateQueries({ queryKey: ['treasury'] });
      qc.invalidateQueries({ queryKey: ['dashboard'] });
    } catch (e) {
      toast(errorText(e), 'error');
    }
  };
  const rows = q.data?.pages.flatMap((p) => p.items) ?? [];
  if (q.isLoading) return <PageSkeleton />;
  if (q.error) return <ErrorBox error={q.error} />;
  return (
    <Tile className="overflow-hidden">
      {rows.length === 0 ? (
        <EmptyState title="No operations yet" body="Deposits, withdrawals, transfers, handovers and reimbursements appear here." />
      ) : (
        <Table
          head={
            <>
              <th className="px-5 py-3">Date</th>
              <th className="px-3 py-3">Operation</th>
              <th className="px-3 py-3">Flow</th>
              <th className="px-3 py-3">By</th>
              <th className="px-3 py-3 text-right">Amount</th>
              <th className="px-5 py-3" />
            </>
          }
        >
          {rows.map((m) => (
            <tr key={m.id} className={clsx(m.reversed && 'opacity-60')}>
              <td className="whitespace-nowrap px-5 py-3 text-muted">{fmtDay(m.date)}</td>
              <td className="px-3 py-3">
                <div className="font-bold">{ACTIVITY_LABEL[m.activity] ?? m.activity}</div>
                {m.description && <div className="max-w-[280px] truncate text-xs text-muted">{m.description}</div>}
              </td>
              <td className="whitespace-nowrap px-3 py-3 text-sm">
                {m.fromLocation ? LOCATION_LABEL[m.fromLocation] : m.person?.fullName ?? '—'} → {m.toLocation ? LOCATION_LABEL[m.toLocation] : m.person?.fullName ?? '—'}
              </td>
              <td className="whitespace-nowrap px-3 py-3 text-sm text-muted">
                {m.createdBy?.fullName}
                <div className="text-xs">{fmtTime(m.createdAt)}</div>
              </td>
              <td className="px-3 py-3 text-right font-black">
                <Money value={m.amount} />
              </td>
              <td className="px-5 py-3 text-right">
                {m.reversed ? (
                  <Chip tone="expense">Reversed</Chip>
                ) : (
                  canEdit &&
                  (isVp || m.activity !== 'OPENING_BALANCE') && (
                    <button className="btn-ghost px-2 py-1 text-xs" onClick={() => reverse(m)}>
                      <RotateCcw className="h-3.5 w-3.5" /> Reverse
                    </button>
                  )
                )}
              </td>
            </tr>
          ))}
        </Table>
      )}
      {q.hasNextPage && (
        <div className="p-4 text-center">
          <button className="btn-secondary" onClick={() => q.fetchNextPage()}>
            Show more
          </button>
        </div>
      )}
    </Tile>
  );
}
