import { useQuery, useQueryClient } from '@tanstack/react-query';
import { ArrowLeft, Gift, HandCoins, Pencil, Trash2, Undo2, Wallet } from 'lucide-react';
import { useState } from 'react';
import { Link, useNavigate, useParams } from 'react-router-dom';
import { api } from '../api/client';
import { Avatar } from '../components/Layout';
import TreasuryOperationForm, { type OperationKind } from '../components/TreasuryOperationForm';
import { Chip, ErrorBox, Money, SectionTitle, Segmented, Table, Tile, clsx, errorText, useConfirm, useToast, PageSkeleton } from '../components/ui';
import { usePageTitle } from '../hooks/usePageTitle';
import { useAuth } from '../lib/auth';
import { fmtDay } from '../lib/dates';
import { D } from '../lib/money';
import { PersonForm, type PersonRow } from './PeoplePage';

interface PersonDetail extends PersonRow {
  summary: {
    memberHeldFunds: string;
    advancesOutstanding: string;
    owedToLc: { total: string };
    owedByLc: { total: string; personalExpenses: string; loans: string };
  };
}
interface Statement {
  paidToLc: { total: string };
  receivedFromLc: { total: string };
  paidPersonally: string;
  collectedForLc: string;
  handedOver: string;
  history: {
    date: string;
    entryId: string;
    sourceType: string;
    sourceId: string;
    participantId: string | null;
    isReversal: boolean;
    description: string;
    kind: string;
    category: string | null;
    amount: string;
    settlement: string;
    hasProof: boolean;
  }[];
}

const KIND: Record<string, string> = {
  PAID_TO_LC: 'Paid the LC',
  REFUNDED_BY_LC: 'Refunded by the LC',
  PAID_BY_LC: 'Paid by the LC',
  COLLECTED_FOR_LC: 'Collected for the LC',
  PAID_PERSONALLY: 'Paid with their own money',
  SPENT_FROM_HELD_FUNDS: 'Spent LC money they held',
  SPENT_FROM_ADVANCE: 'Spent LC money given to them',
  HANDED_OVER: 'Handed over',
  REIMBURSED: 'Reimbursed',
  ADVANCE_RECEIVED: 'Given LC money',
  ADVANCE_RETURNED: 'Returned LC money',
  LOAN_GIVEN: 'Lent the LC money',
  LOAN_REPAID: 'Loan repaid',
  OTHER: 'Other',
};

export default function PersonPage() {
  const { id } = useParams();
  const nav = useNavigate();
  const qc = useQueryClient();
  const toast = useToast();
  const confirm = useConfirm();
  const { canEdit } = useAuth();
  const [editing, setEditing] = useState(false);
  const [op, setOp] = useState<OperationKind | null>(null);
  const [period, setPeriod] = useState<'all' | 'year'>('all');
  const p = useQuery({ queryKey: ['person', id], queryFn: () => api<PersonDetail>(`/people/${id}`) });
  const s = useQuery({
    queryKey: ['person', id, 'statement', period],
    queryFn: () => api<Statement>(`/people/${id}/statement`, { query: { dateFrom: period === 'year' ? `${new Date().getFullYear()}-01-01` : undefined } }),
  });
  usePageTitle(p.data?.fullName, 'People');
  if (p.isLoading) return <PageSkeleton />;
  if (p.error) return <ErrorBox error={p.error} onRetry={() => p.refetch()} />;
  const person = p.data!;
  const sm = person.summary;
  const member = person.type === 'LC_MEMBER';

  const remove = async () => {
    const { ok } = await confirm({ title: `Delete ${person.fullName}?`, body: 'Only possible when nothing in the books refers to them.', confirm: 'Delete', danger: true });
    if (!ok) return;
    try {
      await api(`/people/${person.id}`, { method: 'DELETE' });
      toast('Deleted.');
      qc.invalidateQueries({ queryKey: ['people'] });
      nav('/people');
    } catch (e) {
      toast(errorText(e), 'error');
    }
  };

  return (
    <>
      <Link to="/people" className="btn-ghost -ml-3 mb-3"><ArrowLeft className="h-4 w-4" /> People</Link>
      <Tile className="overflow-hidden">
        <div className="relative border-b-[1.5px] border-line bg-gradient-to-br from-hero to-hero-2 px-6 py-6 text-white">
          <div className="halftone absolute inset-0" />
          <div className="relative flex flex-wrap items-center gap-4">
            <Avatar name={person.fullName} size={64} />
            <div className="min-w-0 flex-1">
              <div className="text-[11px] font-black uppercase tracking-[0.22em] text-white/80">{member ? 'LC member' : 'Contact'}{!person.isActive && ' · inactive'}</div>
              <h1 className="text-3xl font-black tracking-tight">{person.fullName}</h1>
              <div className="text-sm text-white/80">{[person.email, person.phone].filter(Boolean).join(' · ') || 'No contact details'}</div>
            </div>
            {canEdit && (
              <div className="flex gap-2">
                <button className="inline-flex items-center gap-1.5 rounded-xl border-2 border-white/80 px-3 py-1.5 text-sm font-black hover:bg-white/10" onClick={() => setEditing(true)}><Pencil className="h-4 w-4" /> Edit</button>
                <button className="inline-flex items-center gap-1.5 rounded-xl border-2 border-white/80 px-3 py-1.5 text-sm font-black hover:bg-white/10" onClick={remove}><Trash2 className="h-4 w-4" /></button>
              </div>
            )}
          </div>
        </div>
        <div className="grid gap-5 p-6 sm:grid-cols-2 lg:grid-cols-4">
          <Balance label="LC money they hold" value={sm.memberHeldFunds} tone="gold" />
          <Balance label="Given to them, not spent" value={sm.advancesOutstanding} tone="sky" />
          <Balance label="They owe the LC" value={sm.owedToLc.total} />
          <Balance label="The LC owes them" value={sm.owedByLc.total} tone="expense" />
        </div>
        {canEdit && member && (
          <div className="flex flex-wrap gap-2 border-t-[1.5px] border-line/10 px-6 py-4">
            <button className="btn-secondary" onClick={() => setOp('advance')}><Gift className="h-4 w-4 text-brand" /> Give money</button>
            {D(sm.advancesOutstanding).gt(0) && <button className="btn-secondary" onClick={() => setOp('advanceReturn')}><Undo2 className="h-4 w-4 text-brand" /> Returns money</button>}
            {D(sm.memberHeldFunds).gt(0) && <button className="btn-secondary" onClick={() => setOp('handover')}><HandCoins className="h-4 w-4 text-brand" /> Hands over</button>}
            {D(sm.owedByLc.personalExpenses).gt(0) && <button className="btn-secondary" onClick={() => setOp('reimbursement')}><Wallet className="h-4 w-4 text-brand" /> Reimburse</button>}
          </div>
        )}
      </Tile>

      <Tile className="mt-5 overflow-hidden">
        <div className="flex flex-wrap items-center justify-between gap-3 p-5 pb-3">
          <SectionTitle>Statement</SectionTitle>
          <Segmented size="sm" value={period} onChange={setPeriod} options={[{ value: 'year', label: 'This year' }, { value: 'all', label: 'All time' }]} />
        </div>
        {s.data && (
          <div className="grid gap-4 border-y-[1.5px] border-line/10 bg-sunken/50 px-5 py-4 sm:grid-cols-4">
            <Mini label="Paid the LC" value={s.data.paidToLc.total} />
            <Mini label="Received from the LC" value={s.data.receivedFromLc.total} />
            <Mini label="Paid personally" value={s.data.paidPersonally} />
            <Mini label="Collected for the LC" value={s.data.collectedForLc} />
          </div>
        )}
        {s.isLoading ? (
          <PageSkeleton />
        ) : !s.data?.history.length ? (
          <p className="p-5 text-sm text-muted">Nothing with this person yet.</p>
        ) : (
          <Table head={<><th className="px-5 py-3">Date</th><th className="px-3 py-3">What</th><th className="px-3 py-3">Kind</th><th className="px-3 py-3">Settled</th><th className="px-5 py-3 text-right">Amount</th></>}>
            {s.data.history.map((h, i) => (
              <tr key={i} className={clsx(h.isReversal && 'opacity-60')}>
                <td className="whitespace-nowrap px-5 py-3 text-muted">{fmtDay(h.date)}</td>
                <td className="px-3 py-3">
                  {h.sourceType === 'FINANCIAL_EVENT' ? <Link className="font-bold hover:underline" to={`/transactions/${h.sourceId}`}>{h.description}</Link> : h.participantId ? <Link className="font-bold hover:underline" to={`/operations/participants/${h.participantId}`}>{h.description}</Link> : <span className="font-bold">{h.description}</span>}
                  {h.category && <div className="text-xs text-muted">{h.category.replace(/^LC \| /, '')}</div>}
                </td>
                <td className="px-3 py-3 text-sm">{KIND[h.kind] ?? h.kind.replace(/_/g, ' ').toLowerCase()}</td>
                <td className="px-3 py-3">{h.settlement === 'UNSETTLED' ? <Chip tone="warn">Open</Chip> : <Chip tone="ok">Settled</Chip>}</td>
                <td className="px-5 py-3 text-right font-black"><Money value={h.amount} unit={false} /></td>
              </tr>
            ))}
          </Table>
        )}
      </Tile>

      {editing && <PersonForm initial={person} onClose={() => setEditing(false)} />}
      {op && <TreasuryOperationForm kind={op} presetPerson={{ id: person.id, fullName: person.fullName, type: person.type }} onClose={() => (setOp(null), qc.invalidateQueries({ queryKey: ['person', id] }))} />}
    </>
  );
}

function Balance({ label, value, tone }: { label: string; value: string; tone?: 'gold' | 'sky' | 'expense' }) {
  const open = D(value).gt(0);
  return (
    <div className={clsx('rounded-xl border-[1.5px] p-4', open ? 'border-line/30' : 'border-line/10')}>
      <div className="text-sm font-bold text-muted">{label}</div>
      <Money value={value} tone={open && tone === 'expense' ? 'expense' : undefined} className={clsx('mt-1 block text-xl font-black', !open && 'text-faint')} />
    </div>
  );
}
function Mini({ label, value }: { label: string; value: string }) {
  return (
    <div>
      <div className="text-xs font-bold text-muted">{label}</div>
      <Money value={value} className="font-black" />
    </div>
  );
}
