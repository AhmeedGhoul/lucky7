import { keepPreviousData, useQuery } from '@tanstack/react-query';
import { ArrowDown, ArrowUp, ExternalLink, Paperclip, Plus, Search, X } from 'lucide-react';
import { useEffect, useMemo, useState } from 'react';
import { Link } from 'react-router-dom';
import { api } from '../api/client';
import TransactionForm from '../components/TransactionForm';
import { EmptyState, ErrorBox, Kbd, Modal, Money, PageHeader, Pager, Segmented, StatusChip, TableSkeleton, Tile, clsx } from '../components/ui';
import { useUrlState } from '../hooks/useUrlState';
import { useAuth } from '../lib/auth';
import { fmtDay, fmtShort } from '../lib/dates';
import { counterpartyLabel, memberOf, methodText, shortAccount, type Paged, type Transaction } from '../lib/domain';
import { TransactionDetail } from './TransactionDetailPage';

interface TxList extends Paged<Transaction> {
  totals: { income: string; expense: string; net: string };
  pending: { income: string; expense: string; net: string };
}

const PAGE_SIZE = 25;
const signed = (t: Transaction) => `${t.type === 'INCOME' !== t.isRefund ? '' : '-'}${t.amount}`;
const inflow = (t: Transaction) => t.type === 'INCOME' !== t.isRefund;

/**
 * The book. Filters and the open record live in the address bar (shareable, Back works);
 * a click opens the record in a side panel so the list stays in view.
 */
export default function TransactionsPage() {
  const { canEdit } = useAuth();
  const [f, setF] = useUrlState({ q: '', type: 'ALL', status: 'ALL', period: 'all', from: '', to: '', sort: 'date', order: 'desc', page: '1', open: '', new: '' });
  const [q, setQ] = useState(f.q);
  useEffect(() => {
    const t = setTimeout(() => q.trim() !== f.q && setF({ q: q.trim(), page: '1' }), 300);
    return () => clearTimeout(t);
  }, [q, f.q, setF]);
  const page = Number(f.page) || 1;

  const query = useMemo(
    () => ({
      q: f.q,
      period: f.period !== 'all' && f.period !== 'custom' ? f.period : undefined,
      dateFrom: f.period === 'custom' ? f.from : undefined,
      dateTo: f.period === 'custom' ? f.to : undefined,
      type: f.type === 'ALL' ? undefined : f.type,
      status: f.status === 'ALL' ? undefined : f.status,
      sort: f.sort,
      order: f.order,
      page,
      pageSize: PAGE_SIZE,
    }),
    [f.q, f.period, f.from, f.to, f.type, f.status, f.sort, f.order, page],
  );
  const list = useQuery({
    queryKey: ['transactions', query],
    queryFn: () => api<TxList>('/transactions', { query }),
    placeholderData: keepPreviousData,
  });
  const filtered = f.q || f.type !== 'ALL' || f.status !== 'ALL' || f.period !== 'all';
  const sortBy = (col: 'date' | 'amount') => setF({ sort: col, order: f.sort === col && f.order === 'desc' ? 'asc' : 'desc', page: '1' });
  const SortIcon = ({ col }: { col: string }) => (f.sort === col ? f.order === 'desc' ? <ArrowDown className="h-3.5 w-3.5" /> : <ArrowUp className="h-3.5 w-3.5" /> : null);

  return (
    <>
      <PageHeader
        eyebrow="The book"
        title="Transactions"
        subtitle="Every income and expense. Only Done records count in balances and the P&L."
        actions={
          canEdit && (
            <button className="btn-primary" onClick={() => setF({ new: '1' })}>
              <Plus className="h-4 w-4" /> New transaction <span className="ml-1 hidden opacity-70 lg:inline"><Kbd>N</Kbd></span>
            </button>
          )
        }
      />

      <div className="mb-5 grid gap-4 sm:grid-cols-3">
        <TotalTile label="Income (Done)" value={list.data?.totals.income} tone="income" hint={list.data && `+ ${list.data.pending.income} waiting`} />
        <TotalTile label="Expenses (Done)" value={list.data?.totals.expense} tone="expense" hint={list.data && `+ ${list.data.pending.expense} waiting`} />
        <TotalTile label={filtered ? 'Net (these filters)' : 'Net'} value={list.data?.totals.net} tone="auto" hint="Drafts and Pending are not counted" />
      </div>

      <Tile className="overflow-hidden">
        <div className="flex flex-wrap items-center gap-3 border-b-[1.5px] border-line/15 p-4">
          <div className="relative min-w-[220px] flex-1">
            <Search className="pointer-events-none absolute left-3.5 top-1/2 h-4 w-4 -translate-y-1/2 text-faint" />
            <input className="input pl-10 pr-9" placeholder="Search description, account, person…" value={q} onChange={(e) => setQ(e.target.value)} aria-label="Search transactions" />
            {q && (
              <button className="absolute right-2.5 top-1/2 -translate-y-1/2 rounded p-1 text-faint hover:text-ink" onClick={() => setQ('')} aria-label="Clear search">
                <X className="h-4 w-4" />
              </button>
            )}
          </div>
          <Segmented size="sm" value={f.type} onChange={(v) => setF({ type: v, page: '1' })} options={[{ value: 'ALL', label: 'All' }, { value: 'INCOME', label: 'Income' }, { value: 'EXPENSE', label: 'Expense' }]} />
          <select className="input w-auto py-2" value={f.status} onChange={(e) => setF({ status: e.target.value, page: '1' })} aria-label="Status">
            <option value="ALL">Any status</option>
            <option value="DRAFT">Draft</option>
            <option value="PENDING">Pending</option>
            <option value="DONE">Done</option>
            <option value="VOIDED">Reversed</option>
          </select>
          <select className="input w-auto py-2" value={f.period} onChange={(e) => setF({ period: e.target.value, page: '1' })} aria-label="Dates">
            <option value="all">All dates</option>
            <option value="today">Today</option>
            <option value="this_week">This week</option>
            <option value="this_month">This month</option>
            <option value="custom">Custom range…</option>
          </select>
          {f.period === 'custom' && (
            <div className="flex items-center gap-2">
              <input type="date" className="input w-auto py-2" value={f.from} onChange={(e) => setF({ from: e.target.value, page: '1' })} aria-label="From" />
              <span className="text-muted">to</span>
              <input type="date" className="input w-auto py-2" value={f.to} onChange={(e) => setF({ to: e.target.value, page: '1' })} aria-label="To" />
            </div>
          )}
          {filtered && (
            <button className="btn-ghost px-2 py-1.5 text-xs" onClick={() => (setQ(''), setF({ q: '', type: 'ALL', status: 'ALL', period: 'all', from: '', to: '', page: '1' }))}>
              Clear filters
            </button>
          )}
        </div>

        {list.isLoading ? (
          <TableSkeleton rows={10} cols={6} />
        ) : list.error ? (
          <div className="p-4">
            <ErrorBox error={list.error} onRetry={() => list.refetch()} />
          </div>
        ) : list.data!.items.length === 0 ? (
          <EmptyState title="No transactions here" body={filtered ? 'Nothing matches these filters.' : 'Record the first one.'} />
        ) : (
          <div className={clsx('transition-opacity', list.isPlaceholderData && 'opacity-60')}>
            {/* Large screens: a sortable table with a sticky header. */}
            <div className="hidden max-h-[calc(100vh-330px)] min-h-[300px] overflow-auto md:block">
              <table className="w-full border-collapse text-sm">
                <thead className="sticky top-0 z-10 bg-card">
                  <tr className="border-b-[1.5px] border-line/15 text-left text-xs font-bold uppercase tracking-wider text-muted">
                    <th className="px-5 py-3">
                      <button className="flex items-center gap-1 uppercase hover:text-ink" onClick={() => sortBy('date')}>Date <SortIcon col="date" /></button>
                    </th>
                    <th className="px-3 py-3">What</th>
                    <th className="px-3 py-3">Who</th>
                    <th className="hidden px-3 py-3 lg:table-cell">Paid with</th>
                    <th className="px-3 py-3">Status</th>
                    <th className="px-5 py-3 text-right">
                      <button className="ml-auto flex items-center gap-1 uppercase hover:text-ink" onClick={() => sortBy('amount')}><SortIcon col="amount" /> Amount</button>
                    </th>
                  </tr>
                </thead>
                <tbody className="[&>tr]:border-b [&>tr]:border-line/10">
                  {list.data!.items.map((t) => (
                    <tr
                      key={t.id}
                      tabIndex={0}
                      onClick={() => setF({ open: t.id })}
                      onKeyDown={(e) => e.key === 'Enter' && setF({ open: t.id })}
                      className={clsx('cursor-pointer outline-none hover:bg-sunken focus-visible:bg-sunken', f.open === t.id && 'bg-brand/5', t.status === 'VOIDED' && 'opacity-60')}
                    >
                      <td className="whitespace-nowrap px-5 py-3.5 text-muted">{fmtDay(t.date)}</td>
                      <td className="max-w-[340px] px-3 py-3.5">
                        <div className="truncate font-bold">{t.description || shortAccount(t.account.name)}</div>
                        <div className="flex items-center gap-1.5 truncate text-xs text-muted">
                          {shortAccount(t.account.name)}
                          {t.isRefund && <span className="chip border-warn/40 py-0 text-warn">Refund</span>}
                          {t.hasProof && <Paperclip className="h-3 w-3" aria-label="Has proof" />}
                        </div>
                      </td>
                      <td className="max-w-[200px] truncate px-3 py-3.5">{counterpartyLabel(t)?.fullName ?? <span className="text-faint">—</span>}</td>
                      <td className="hidden whitespace-nowrap px-3 py-3.5 text-muted lg:table-cell">{methodText(t, memberOf(t))}</td>
                      <td className="px-3 py-3.5"><StatusChip status={t.status} /></td>
                      <td className="whitespace-nowrap px-5 py-3.5 text-right font-black">
                        <Money value={signed(t)} tone={inflow(t) ? 'income' : 'expense'} sign />
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
            {/* Phones: one card per record, no sideways scrolling. */}
            <ul className="divide-y divide-line/10 md:hidden">
              {list.data!.items.map((t) => (
                <li key={t.id}>
                  <Link to={`/transactions/${t.id}`} className={clsx('flex items-center gap-3 px-4 py-3 active:bg-sunken', t.status === 'VOIDED' && 'opacity-60')}>
                    <div className="min-w-0 flex-1">
                      <div className="truncate font-bold">{t.description || shortAccount(t.account.name)}</div>
                      <div className="truncate text-xs text-muted">
                        {fmtShort(t.date)} · {counterpartyLabel(t)?.fullName ?? shortAccount(t.account.name)}
                      </div>
                    </div>
                    <div className="text-right">
                      <Money value={signed(t)} tone={inflow(t) ? 'income' : 'expense'} sign unit={false} className="font-black" />
                      <div className="mt-0.5"><StatusChip status={t.status} /></div>
                    </div>
                  </Link>
                </li>
              ))}
            </ul>
            <Pager page={page} pageSize={PAGE_SIZE} total={list.data!.total} onPage={(p) => setF({ page: String(p) })} />
          </div>
        )}
      </Tile>

      <Modal
        open={!!f.open}
        onClose={() => setF({ open: '' })}
        side
        wide
        title="Transaction"
        subtitle={
          <Link to={`/transactions/${f.open}`} className="inline-flex items-center gap-1 font-bold text-primary hover:underline">
            Open full page <ExternalLink className="h-3.5 w-3.5" />
          </Link>
        }
      >
        {f.open && <TransactionDetail id={f.open} panel onGone={() => setF({ open: '' })} />}
      </Modal>

      <TransactionForm open={f.new === '1'} onClose={() => setF({ new: '' })} onSaved={(t) => setF({ new: '', open: t.id })} />
    </>
  );
}

function TotalTile({ label, value, tone, hint }: { label: string; value?: string; tone: 'income' | 'expense' | 'auto'; hint?: string | false }) {
  return (
    <Tile className="p-5">
      <div className="text-sm font-bold text-muted">{label}</div>
      {value === undefined ? <div className="mt-2 h-7 w-36 animate-pulse rounded-lg bg-line/10" /> : <Money value={value} tone={tone} sign={tone === 'auto'} className="mt-1 block text-2xl font-black" />}
      <div className="mt-1 h-4 text-xs text-muted">{hint}</div>
    </Tile>
  );
}
