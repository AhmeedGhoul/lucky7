import { keepPreviousData, useQuery } from '@tanstack/react-query';
import { Paperclip, Plus, Search } from 'lucide-react';
import { useEffect, useMemo, useState } from 'react';
import { Link, useNavigate, useSearchParams } from 'react-router-dom';
import { api } from '../api/client';
import TransactionForm from '../components/TransactionForm';
import { DiceLoader, EmptyState, ErrorBox, Money, PageHeader, Pager, Segmented, StatusChip, Table, Tile, clsx } from '../components/ui';
import { useAuth } from '../lib/auth';
import { fmtDay } from '../lib/dates';
import { counterpartyLabel, memberOf, methodText, shortAccount, type Paged, type Transaction } from '../lib/domain';

interface TxList extends Paged<Transaction> {
  totals: { income: string; expense: string; net: string };
  pending: { income: string; expense: string; net: string };
}

type Period = 'all' | 'today' | 'this_week' | 'this_month' | 'custom';

export default function TransactionsPage() {
  const { canEdit } = useAuth();
  const nav = useNavigate();
  const [params, setParams] = useSearchParams();
  const [q, setQ] = useState('');
  const [debounced, setDebounced] = useState('');
  const [period, setPeriod] = useState<Period>('all');
  const [from, setFrom] = useState('');
  const [to, setTo] = useState('');
  const [type, setType] = useState<'ALL' | 'INCOME' | 'EXPENSE'>('ALL');
  const [status, setStatus] = useState<string>(params.get('status') ?? 'ALL');
  const [page, setPage] = useState(1);
  const [creating, setCreating] = useState(params.get('new') === '1');

  useEffect(() => {
    const t = setTimeout(() => setDebounced(q.trim()), 300);
    return () => clearTimeout(t);
  }, [q]);
  useEffect(() => setPage(1), [debounced, period, from, to, type, status]);

  const query = useMemo(
    () => ({
      q: debounced,
      period: period !== 'all' && period !== 'custom' ? period : undefined,
      dateFrom: period === 'custom' ? from : undefined,
      dateTo: period === 'custom' ? to : undefined,
      type: type === 'ALL' ? undefined : type,
      status: status === 'ALL' ? undefined : status,
      page,
      pageSize: 25,
    }),
    [debounced, period, from, to, type, status, page],
  );
  const list = useQuery({
    queryKey: ['transactions', query],
    queryFn: () => api<TxList>('/transactions', { query }),
    placeholderData: keepPreviousData,
  });

  return (
    <>
      <PageHeader
        eyebrow="The book"
        title="Transactions"
        subtitle="Every income and expense. Only Done records count in balances and the P&L."
        actions={
          canEdit && (
            <button className="btn-primary" onClick={() => setCreating(true)}>
              <Plus className="h-4 w-4" /> New transaction
            </button>
          )
        }
      />

      {list.data && (
        <div className="mb-5 grid gap-4 sm:grid-cols-3">
          <TotalTile label="Income (Done)" value={list.data.totals.income} tone="income" hint={`+ ${list.data.pending.income} waiting`} />
          <TotalTile label="Expenses (Done)" value={list.data.totals.expense} tone="expense" hint={`+ ${list.data.pending.expense} waiting`} />
          <TotalTile label="Net" value={list.data.totals.net} tone="auto" hint="Drafts and Pending are not counted" />
        </div>
      )}

      <Tile className="overflow-hidden">
        <div className="flex flex-wrap items-center gap-3 border-b-[1.5px] border-line/15 p-4">
          <div className="relative min-w-[220px] flex-1">
            <Search className="pointer-events-none absolute left-3.5 top-1/2 h-4 w-4 -translate-y-1/2 text-faint" />
            <input className="input pl-10" placeholder="Search description, account, person…" value={q} onChange={(e) => setQ(e.target.value)} />
          </div>
          <Segmented
            size="sm"
            value={type}
            onChange={setType}
            options={[
              { value: 'ALL', label: 'All' },
              { value: 'INCOME', label: 'Income' },
              { value: 'EXPENSE', label: 'Expense' },
            ]}
          />
          <select className="input w-auto py-2" value={status} onChange={(e) => setStatus(e.target.value)}>
            <option value="ALL">Any status</option>
            <option value="DRAFT">Draft</option>
            <option value="PENDING">Pending</option>
            <option value="DONE">Done</option>
            <option value="VOIDED">Reversed</option>
          </select>
          <select className="input w-auto py-2" value={period} onChange={(e) => setPeriod(e.target.value as Period)}>
            <option value="all">All dates</option>
            <option value="today">Today</option>
            <option value="this_week">This week</option>
            <option value="this_month">This month</option>
            <option value="custom">Custom range…</option>
          </select>
          {period === 'custom' && (
            <div className="flex items-center gap-2">
              <input type="date" className="input w-auto py-2" value={from} onChange={(e) => setFrom(e.target.value)} />
              <span className="text-muted">to</span>
              <input type="date" className="input w-auto py-2" value={to} onChange={(e) => setTo(e.target.value)} />
            </div>
          )}
        </div>

        {list.isLoading ? (
          <DiceLoader />
        ) : list.error ? (
          <div className="p-4">
            <ErrorBox error={list.error} onRetry={() => list.refetch()} />
          </div>
        ) : list.data!.items.length === 0 ? (
          <EmptyState title="No transactions here" body="Try another filter, or record a new one." />
        ) : (
          <>
            <Table
              head={
                <>
                  <th className="px-5 py-3">Date</th>
                  <th className="px-3 py-3">What</th>
                  <th className="px-3 py-3">Who</th>
                  <th className="px-3 py-3">Paid with</th>
                  <th className="px-3 py-3">Status</th>
                  <th className="px-5 py-3 text-right">Amount</th>
                </>
              }
            >
              {list.data!.items.map((t) => {
                const who = counterpartyLabel(t);
                const income = t.type === 'INCOME';
                return (
                  <tr key={t.id} className={clsx('cursor-pointer hover:bg-sunken', t.status === 'VOIDED' && 'opacity-60')} onClick={() => nav(`/transactions/${t.id}`)}>
                    <td className="whitespace-nowrap px-5 py-3.5 text-muted">{fmtDay(t.date)}</td>
                    <td className="max-w-[340px] px-3 py-3.5">
                      <Link to={`/transactions/${t.id}`} className="block truncate font-bold hover:underline" onClick={(e) => e.stopPropagation()}>
                        {t.description || shortAccount(t.account.name)}
                      </Link>
                      <div className="flex items-center gap-1.5 truncate text-xs text-muted">
                        {shortAccount(t.account.name)}
                        {t.isRefund && <span className="chip border-warn/40 py-0 text-warn">Refund</span>}
                        {t.hasProof && <Paperclip className="h-3 w-3" />}
                      </div>
                    </td>
                    <td className="max-w-[200px] truncate px-3 py-3.5">{who?.fullName ?? <span className="text-faint">—</span>}</td>
                    <td className="whitespace-nowrap px-3 py-3.5 text-muted">{methodText(t, memberOf(t))}</td>
                    <td className="px-3 py-3.5">
                      <StatusChip status={t.status} />
                    </td>
                    <td className="whitespace-nowrap px-5 py-3.5 text-right font-black">
                      <Money value={`${income !== t.isRefund ? '' : '-'}${t.amount}`} tone={income !== t.isRefund ? 'income' : 'expense'} sign />
                    </td>
                  </tr>
                );
              })}
            </Table>
            <Pager page={page} pageSize={25} total={list.data!.total} onPage={setPage} />
          </>
        )}
      </Tile>

      <TransactionForm
        open={creating}
        onClose={() => {
          setCreating(false);
          if (params.get('new')) {
            params.delete('new');
            setParams(params, { replace: true });
          }
        }}
        onSaved={(t) => nav(`/transactions/${t.id}`)}
      />
    </>
  );
}

function TotalTile({ label, value, tone, hint }: { label: string; value: string; tone: 'income' | 'expense' | 'auto'; hint: string }) {
  return (
    <Tile className="p-5">
      <div className="text-sm font-bold text-muted">{label}</div>
      <Money value={value} tone={tone} sign={tone === 'auto'} className="mt-1 block text-2xl font-black" />
      <div className="mt-1 text-xs text-muted">{hint}</div>
    </Tile>
  );
}
