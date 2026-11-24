import { keepPreviousData, useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { ArrowRight, ChevronLeft, ChevronRight, Hourglass, RefreshCw, Search } from 'lucide-react';
import { useEffect, useMemo, useState } from 'react';
import { Link, useNavigate } from 'react-router-dom';
import { api } from '../api/client';
import { Chip, TableSkeleton, EmptyState, ErrorBox, Money, PageHeader, Pager, Segmented, StatusChip, Table, Tile, clsx, errorText, useToast } from '../components/ui';
import { useUrlState } from '../hooks/useUrlState';
import { useAuth } from '../lib/auth';
import { addMonths, fmtDay, fmtMonth, fmtTime, monthIso } from '../lib/dates';
import { CATEGORY_LABEL, DURATION_LABEL, PAY_STATUS_LABEL, type Direction, type ParticipantItem } from '../lib/exchange';

interface List {
  items: ParticipantItem[];
  page: number;
  pageSize: number;
  total: number;
  summary: { expected: string; paid: string; outstanding: string };
  counts: Record<Direction, number>;
  programmeCounts: Record<'GV' | 'GT' | 'UNKNOWN', number>;
}
interface Runs {
  items: { id: string; stream: string; status: string; startedAt: string; finishedAt: string | null; error?: string | null }[];
  syncEnabled: boolean;
}

export default function OperationsPage() {
  const qc = useQueryClient();
  const toast = useToast();
  const nav = useNavigate();
  const { isVp } = useAuth();
  // Filters live in the address bar: a shared link or a refresh keeps them.
  const [u, setU] = useUrlState({ direction: 'OGX', programme: 'GV', month: '', status: '', search: '', page: '1' });
  const direction = u.direction as Direction;
  const setDirection = (d: Direction) => setU({ direction: d, page: '1' });
  const programme = u.programme as 'GV' | 'GT';
  const setProgramme = (p: 'GV' | 'GT') => setU({ programme: p, page: '1' });
  const month = u.month || null;
  const setMonth = (m: string | null) => setU({ month: m ?? '', page: '1' });
  const status = u.status;
  const setStatus = (v: string) => setU({ status: v, page: '1' });
  const search = u.search;
  const page = Number(u.page) || 1;
  const setPage = (p: number) => setU({ page: String(p) });
  const [q, setQ] = useState(u.search);
  useEffect(() => {
    const t = setTimeout(() => q.trim() !== u.search && setU({ search: q.trim(), page: '1' }), 300);
    return () => clearTimeout(t);
  }, [q, u.search, setU]);

  const current = monthIso();
  const past = month !== null && month < current;
  // V13: a past month is loaded from GIS first, then listed.
  const monthLoad = useQuery({
    queryKey: ['exchange', 'month-load', month],
    queryFn: () => api('/exchange/sync', { method: 'POST', body: { month } }),
    enabled: past,
    staleTime: 10 * 60_000,
    retry: false,
  });
  const query = useMemo(
    () => ({ direction, programme, month: month ?? undefined, paymentStatus: status || undefined, search: search || undefined, page, pageSize: 30 }),
    [direction, programme, month, status, search, page],
  );
  const list = useQuery({
    queryKey: ['exchange', 'participants', query, monthLoad.dataUpdatedAt],
    queryFn: () => api<List>('/exchange/participants', { query }),
    placeholderData: keepPreviousData,
  });
  const runs = useQuery({ queryKey: ['exchange', 'runs'], queryFn: () => api<Runs>('/exchange/sync-runs', { query: { pageSize: 1 } }) });
  const accepted = useQuery({
    queryKey: ['exchange', 'accepted'],
    queryFn: () => api<{ summary: { count: number; expected: string } }>('/exchange/accepted'),
    enabled: direction === 'OGX',
  });
  const sync = useMutation({
    mutationFn: () => api('/exchange/sync', { method: 'POST', body: {} }),
    onSuccess: () => {
      toast('Synced with GIS.');
      qc.invalidateQueries({ queryKey: ['exchange'] });
    },
    onError: (e) => toast(errorText(e), 'error'),
  });

  const last = runs.data?.items[0];
  return (
    <>
      <PageHeader
        eyebrow="Exchange"
        title="Operations"
        subtitle="Participants from GIS (EXPA): what each one owes and paid. OGX by approval date, ICX by realization date."
        actions={
          isVp && (
            <button className="btn-secondary" disabled={sync.isPending || runs.data?.syncEnabled === false} onClick={() => sync.mutate()}>
              <RefreshCw className={clsx('h-4 w-4', sync.isPending && 'animate-spin')} /> Sync now
            </button>
          )
        }
      />

      <div className="mb-5 flex flex-wrap items-center gap-3">
        <Segmented
          value={direction}
          onChange={setDirection}
          options={[
            { value: 'OGX', label: `OGX${list.data ? ` · ${list.data.counts.OGX}` : ''}` },
            { value: 'ICX', label: `ICX${list.data ? ` · ${list.data.counts.ICX}` : ''}` },
          ]}
        />
        <Segmented
          value={programme}
          onChange={setProgramme}
          options={[
            { value: 'GV', label: `${direction === 'OGX' ? 'o' : 'i'}GV${list.data ? ` · ${list.data.programmeCounts.GV}` : ''}` },
            { value: 'GT', label: `${direction === 'OGX' ? 'o' : 'i'}GT${list.data ? ` · ${list.data.programmeCounts.GT}` : ''}` },
          ]}
        />
        <div className="flex items-center gap-1 rounded-xl border-[1.5px] border-line/25 bg-card p-1">
          <button className="rounded-lg p-1.5 hover:bg-sunken" onClick={() => setMonth(addMonths(month ?? current, -1))} aria-label="Previous month">
            <ChevronLeft className="h-4 w-4" />
          </button>
          <button className="min-w-[130px] px-2 text-sm font-bold" onClick={() => setMonth(null)}>
            {month ? fmtMonth(month) : 'All months'}
          </button>
          <button className="rounded-lg p-1.5 hover:bg-sunken disabled:opacity-30" disabled={!month || month >= current} onClick={() => setMonth(addMonths(month!, 1))} aria-label="Next month">
            <ChevronRight className="h-4 w-4" />
          </button>
        </div>
        {last && (
          <span className="text-xs text-muted">
            Last GIS sync {fmtTime(last.finishedAt ?? last.startedAt)} · {last.status.toLowerCase()}
          </span>
        )}
      </div>

      {past && monthLoad.isFetching && <div className="mb-4"><Chip tone="sky">Loading {fmtMonth(month!)} from GIS…</Chip></div>}
      {past && monthLoad.error ? <div className="mb-4"><ErrorBox error={monthLoad.error} /></div> : null}

      <div className="grid gap-5 xl:grid-cols-[1fr_320px]">
        <Tile className="overflow-hidden">
          <div className="flex flex-wrap items-center gap-3 border-b-[1.5px] border-line/15 p-4">
            <div className="relative min-w-[220px] flex-1">
              <Search className="pointer-events-none absolute left-3.5 top-1/2 h-4 w-4 -translate-y-1/2 text-faint" />
              <input className="input pl-10" placeholder="Search a name or application ID…" value={q} onChange={(e) => setQ(e.target.value)} />
            </div>
            <select className="input w-auto py-2" value={status} onChange={(e) => setStatus(e.target.value)}>
              <option value="">Any payment status</option>
              {Object.entries(PAY_STATUS_LABEL).map(([k, v]) => (
                <option key={k} value={k}>
                  {v}
                </option>
              ))}
            </select>
          </div>
          {list.isLoading ? (
            <TableSkeleton rows={8} cols={6} />
          ) : list.error ? (
            <div className="p-4"><ErrorBox error={list.error} /></div>
          ) : list.data!.items.length === 0 ? (
            <EmptyState title="No participants here" body={month ? 'Nobody in this month for these filters.' : 'GIS has not sent anyone for these filters yet.'} />
          ) : (
            <>
              <Table
                head={
                  <>
                    <th className="px-5 py-3">Participant</th>
                    <th className="px-3 py-3">Product</th>
                    <th className="hidden px-3 py-3 lg:table-cell">{direction === 'OGX' ? 'Approved' : 'Realized'}</th>
                    <th className="px-3 py-3">Status</th>
                    <th className="hidden px-3 py-3 text-right md:table-cell">Paid</th>
                    <th className="px-5 py-3 text-right">Still due</th>
                  </>
                }
              >
                {list.data!.items.map((p) => (
                  <tr key={p.id} className="cursor-pointer hover:bg-sunken" onClick={() => nav(`/operations/participants/${p.id}`)}>
                    <td className="px-5 py-3">
                      <div className="font-bold">{p.fullName}</div>
                      <div className="text-xs text-muted">
                        #{p.applicationId}
                        {p.needsReview && <span className="ml-2 font-bold text-warn">Needs review</span>}
                      </div>
                    </td>
                    <td className="px-3 py-3">
                      {p.category ? <Chip tone="brand">{CATEGORY_LABEL[p.category]}</Chip> : <Chip>?</Chip>}
                      {p.duration && <span className="ml-1.5 text-xs text-muted">{DURATION_LABEL[p.duration]}</span>}
                    </td>
                    <td className="hidden whitespace-nowrap px-3 py-3 text-muted lg:table-cell">{fmtDay(direction === 'OGX' ? p.dateApproved : p.dateRealized)}</td>
                    <td className="px-3 py-3">
                      <StatusChip status={p.status} label={PAY_STATUS_LABEL[p.status]} />
                    </td>
                    <td className="hidden px-3 py-3 text-right md:table-cell">
                      <Money value={p.paid} unit={false} />
                    </td>
                    <td className="px-5 py-3 text-right font-black">{p.outstanding == null ? <span className="text-muted">—</span> : <Money value={p.outstanding} unit={false} />}</td>
                  </tr>
                ))}
              </Table>
              <Pager page={page} pageSize={30} total={list.data!.total} onPage={setPage} />
            </>
          )}
        </Tile>

        <div className="space-y-5">
          {list.data && (
            <Tile className="p-5">
              <div className="eyebrow mb-3">Totals for these filters</div>
              <div className="space-y-3">
                <Row label="Expected" value={<Money value={list.data.summary.expected} className="font-black" />} />
                <Row label="Paid" value={<Money value={list.data.summary.paid} tone="income" className="font-black" />} />
                <Row label="Still due" value={<Money value={list.data.summary.outstanding} tone="expense" className="font-black" />} />
              </div>
            </Tile>
          )}
          {direction === 'OGX' && (
            <Link to="/operations/accepted" className="tile group block overflow-hidden transition hover:-translate-y-0.5">
              <div className="h-2.5 border-b-[1.5px] border-line bg-sky" />
              <div className="p-5">
                <div className="flex items-center gap-2 font-black">
                  <Hourglass className="h-5 w-5 text-sky" /> Accepted this month · forecast
                </div>
                <div className="mt-1 text-sm text-muted">{accepted.data ? `${accepted.data.summary.count} accepted` : 'Accepted in GIS, not yet approved'}</div>
                {accepted.data && accepted.data.summary.count > 0 && <Money value={accepted.data.summary.expected} className="mt-2 block text-xl font-black" />}
                <div className="mt-2 flex items-center gap-1 text-sm font-bold text-primary">
                  Open <ArrowRight className="h-4 w-4" />
                </div>
              </div>
            </Link>
          )}
          <Link to="/national-committee" className="tile block p-5 hover:bg-sunken">
            <div className="font-black">National Committee</div>
            <div className="text-sm text-muted">What the LC owes AIESEC in Tunisia each month.</div>
          </Link>
        </div>
      </div>
    </>
  );
}

function Row({ label, value }: { label: string; value: React.ReactNode }) {
  return (
    <div className="flex items-center justify-between gap-3">
      <span className="text-sm font-bold text-muted">{label}</span>
      {value}
    </div>
  );
}
