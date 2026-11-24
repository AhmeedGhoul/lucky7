import { useQuery } from '@tanstack/react-query';
import { ArrowLeft, RefreshCw } from 'lucide-react';
import { useState } from 'react';
import { Link, useNavigate } from 'react-router-dom';
import { api } from '../api/client';
import { Chip, DiceLoader, EmptyState, ErrorBox, Money, Notice, PageHeader, Segmented, StatusChip, Table, Tile, clsx } from '../components/ui';
import { fmtDay, fmtMonth, fmtTime, monthIso } from '../lib/dates';
import { CATEGORY_LABEL, PAY_STATUS_LABEL, STAGE_LABEL, type Category, type ParticipantItem } from '../lib/exchange';
import { sum } from '../lib/money';

interface Forecast {
  month?: string;
  accepted: ParticipantItem[];
  left: ParticipantItem[];
  summary: { count: number; expected: string; paid: string; outstanding: string };
  refreshedAt?: string;
}

const PROGRAMMES: Category[] = ['OGV', 'OGTA', 'OGTE'];

/** V35/V37: OGX accepted in GIS this month (date marked accepted by host), not yet approved. */
export default function AcceptedPage() {
  const nav = useNavigate();
  const [programme, setProgramme] = useState<'ALL' | Category>('ALL');
  // GIS is asked each time the page opens; if it can't be reached, the last known list shows.
  const q = useQuery({
    queryKey: ['exchange', 'accepted', 'refresh'],
    queryFn: async () => {
      try {
        return { ...(await api<Forecast>('/exchange/accepted/refresh', { method: 'POST' })), reached: true };
      } catch {
        return { ...(await api<Forecast>('/exchange/accepted')), reached: false };
      }
    },
    staleTime: 0,
  });
  if (q.isLoading) return <DiceLoader label="Asking GIS…" />;
  if (q.error) return <ErrorBox error={q.error} onRetry={() => q.refetch()} />;
  const f = q.data!;
  const month = f.month ?? monthIso();
  // The server sends this month only (V37).
  const thisMonth = f.accepted;
  const rows = programme === 'ALL' ? thisMonth : thisMonth.filter((p) => p.category === programme);
  const count = (c: Category) => thisMonth.filter((p) => p.category === c).length;

  return (
    <>
      <Link to="/operations" className="btn-ghost -ml-3 mb-3">
        <ArrowLeft className="h-4 w-4" /> Operations
      </Link>
      <PageHeader
        eyebrow={fmtMonth(month)}
        title="Accepted · forecast"
        subtitle="Accepted in GIS this month (date marked accepted by host), not yet approved. Record payments and the contract here: when GIS approves them, they move to the main list with everything already linked."
        actions={
          <button className="btn-secondary" onClick={() => q.refetch()} disabled={q.isFetching}>
            <RefreshCw className={clsx('h-4 w-4', q.isFetching && 'animate-spin')} /> Ask GIS again
          </button>
        }
      />
      <div className="mb-5 flex flex-wrap items-center gap-3">
        <Segmented
          value={programme}
          onChange={setProgramme}
          options={[{ value: 'ALL' as const, label: `All · ${thisMonth.length}` }, ...PROGRAMMES.map((c) => ({ value: c, label: `${CATEGORY_LABEL[c]} · ${count(c)}` }))]}
        />
        <span className="text-sm text-muted">{f.reached && f.refreshedAt ? `Checked with GIS ${fmtTime(f.refreshedAt)}` : "Couldn't reach GIS: showing the last known list."}</span>
      </div>

      <div className="mb-5 grid gap-4 sm:grid-cols-3">
        <Tile className="p-5">
          <div className="text-sm font-bold text-muted">Accepted</div>
          <div className="num text-3xl font-black">{rows.length}</div>
        </Tile>
        <Tile className="p-5">
          <div className="text-sm font-bold text-muted">Expected fees</div>
          <Money value={sum(rows, (r) => r.expected).toFixed(3)} className="text-2xl font-black" />
        </Tile>
        <Tile className="p-5">
          <div className="text-sm font-bold text-muted">Paid already</div>
          <Money value={sum(rows, (r) => r.paid).toFixed(3)} tone="income" className="text-2xl font-black" />
        </Tile>
      </div>

      <Tile className="overflow-hidden">
        {rows.length === 0 ? (
          <EmptyState title="No one accepted in this programme this month" />
        ) : (
          <Table
            head={
              <>
                <th className="px-5 py-3">Participant</th>
                <th className="px-3 py-3">Product</th>
                <th className="px-3 py-3">GIS step</th>
                <th className="px-3 py-3">Accepted by host</th>
                <th className="px-3 py-3">Payment</th>
                <th className="px-5 py-3 text-right">Expected</th>
              </>
            }
          >
            {rows.map((p) => (
              <tr key={p.id} className="cursor-pointer hover:bg-sunken" onClick={() => nav(`/operations/participants/${p.id}`)}>
                <td className="px-5 py-3">
                  <div className="font-bold">{p.fullName}</div>
                  <div className="text-xs text-muted">#{p.applicationId}</div>
                </td>
                <td className="px-3 py-3">{p.category ? <Chip tone="brand">{CATEGORY_LABEL[p.category]}</Chip> : '—'}</td>
                <td className="px-3 py-3">
                  <Chip tone={p.gisStage === 'matched' ? 'warn' : p.gisStage === 'approved_ep_manager' ? 'sky' : 'ok'}>{STAGE_LABEL[p.gisStage ?? 'accepted'] ?? p.gisStage}</Chip>
                </td>
                <td className="whitespace-nowrap px-3 py-3 text-muted">{fmtDay(p.dateAccepted)}</td>
                <td className="px-3 py-3"><StatusChip status={p.status} label={PAY_STATUS_LABEL[p.status]} /></td>
                <td className="px-5 py-3 text-right font-black">{p.expected ? <Money value={p.expected} unit={false} /> : '—'}</td>
              </tr>
            ))}
          </Table>
        )}
      </Tile>

      {f.left.length > 0 && (
        <div className="mt-6 space-y-3">
          <Notice tone="warn" title="No longer accepted, paid something">
            They left GIS's accepted list without being approved. Check whether a refund is due.
          </Notice>
          <Tile className="divide-y divide-line/10">
            {f.left.map((p) => (
              <Link key={p.id} to={`/operations/participants/${p.id}`} className="flex items-center justify-between px-5 py-3 hover:bg-sunken">
                <span className="font-bold">{p.fullName}</span>
                <Money value={p.paid} className="font-black" />
              </Link>
            ))}
          </Tile>
        </div>
      )}
    </>
  );
}
