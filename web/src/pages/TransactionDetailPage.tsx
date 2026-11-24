import { useQuery, useQueryClient } from '@tanstack/react-query';
import { ArrowLeft, CheckCircle2, Pencil, RotateCcw, Trash2, Wrench } from 'lucide-react';
import { useState } from 'react';
import { Link, useNavigate, useParams } from 'react-router-dom';
import { api } from '../api/client';
import Attachments from '../components/Attachments';
import TransactionForm from '../components/TransactionForm';
import { ErrorBox, PageSkeleton, Money, Notice, SectionTitle, StatusChip, Table, Tile, clsx, errorText, useConfirm, useToast } from '../components/ui';
import { usePageTitle } from '../hooks/usePageTitle';
import { useAuth } from '../lib/auth';
import { fmtDay, fmtTime } from '../lib/dates';
import { counterpartyLabel, memberOf, methodText, shortAccount, type TransactionDetail } from '../lib/domain';
import { fmt } from '../lib/money';

const ACTION_LABEL: Record<string, string> = {
  'transaction.created': 'Created',
  'transaction.updated': 'Edited',
  'transaction.status_changed': 'Status changed',
  'transaction.reversed': 'Reversed',
  'transaction.corrected': 'Corrected',
  'transaction.deleted': 'Deleted',
};

export default function TransactionDetailPage() {
  const { id } = useParams();
  return (
    <>
      <Link to="/transactions" className="btn-ghost -ml-3 mb-3">
        <ArrowLeft className="h-4 w-4" /> Transactions
      </Link>
      <TransactionDetail id={id!} />
    </>
  );
}

/**
 * One transaction: facts, actions, the journal lines, receipts and history. Used as a page and,
 * with [panel], inside the side panel of the Transactions list (one column).
 */
export function TransactionDetail({ id, panel, onGone }: { id: string; panel?: boolean; onGone?: () => void }) {
  const nav = useNavigate();
  const qc = useQueryClient();
  const toast = useToast();
  const confirm = useConfirm();
  const { canEdit, isVp } = useAuth();
  const [editing, setEditing] = useState<false | 'edit' | 'correct'>(false);
  const [busy, setBusy] = useState(false);
  const q = useQuery({ queryKey: ['transaction', id], queryFn: () => api<TransactionDetail>(`/transactions/${id}`) });

  usePageTitle(q.data ? q.data.description || shortAccount(q.data.account.name) : undefined, 'Transactions');
  if (q.isLoading) return <PageSkeleton />;
  if (q.error) return <ErrorBox error={q.error} onRetry={() => q.refetch()} />;
  const t = q.data!;
  const income = t.type === 'INCOME';
  const open = t.status === 'DRAFT' || t.status === 'PENDING';
  const waiting = t.pendingApprovals.length > 0;
  const refresh = () => {
    qc.invalidateQueries({ queryKey: ['transaction', id] });
    qc.invalidateQueries({ queryKey: ['transactions'] });
    qc.invalidateQueries({ queryKey: ['dashboard'] });
    qc.invalidateQueries({ queryKey: ['treasury'] });
    qc.invalidateQueries({ queryKey: ['approvals'] });
  };
  const run = async (fn: () => Promise<unknown>, done: string) => {
    setBusy(true);
    try {
      await fn();
      toast(done);
      refresh();
    } catch (e) {
      toast(errorText(e), 'error');
    } finally {
      setBusy(false);
    }
  };

  const markDone = async () => {
    const { ok } = await confirm({
      title: 'Mark as Done?',
      body: isVp ? 'It posts to the books: balances and the P&L change.' : 'It goes to VP Finance for approval before it posts.',
      confirm: 'Mark as Done',
    });
    if (ok) run(() => api(`/transactions/${t.id}`, { method: 'PATCH', body: { status: 'DONE' }, ifMatch: t.updatedAt }), isVp ? 'Done: posted to the books.' : 'Sent to VP Finance for approval.');
  };
  const reverse = async () => {
    const { ok, reason } = await confirm({
      title: 'Reverse this transaction?',
      body: 'A reversal entry cancels it in the books. The original stays in the history.',
      confirm: 'Reverse',
      danger: true,
      reason: 'Why reverse it?',
    });
    if (ok) run(() => api(`/transactions/${t.id}/reverse`, { method: 'POST', body: { reason } }), isVp ? 'Reversed.' : 'Reversal sent to VP Finance for approval.');
  };
  const remove = async () => {
    const posted = t.status === 'DONE' || t.status === 'VOIDED';
    const { ok, reason } = await confirm({
      title: 'Delete this transaction?',
      body: posted ? 'It is reversed first, then removed. Balances and the P&L will be as if it never existed.' : 'It never counted anywhere. This cannot be undone.',
      confirm: 'Delete',
      danger: true,
      reason: posted ? 'Why delete it?' : undefined,
    });
    if (!ok) return;
    setBusy(true);
    try {
      await api(`/transactions/${t.id}`, { method: 'DELETE', body: posted ? { reason } : {} });
      toast('Transaction deleted.');
      refresh();
      if (onGone) onGone();
      else nav('/transactions');
    } catch (e) {
      toast(errorText(e), 'error');
    } finally {
      setBusy(false);
    }
  };

  const who = counterpartyLabel(t);
  const member = memberOf(t);
  const canDelete = canEdit && (open ? true : isVp);

  return (
    <>
      <div className={clsx('grid gap-5', !panel && 'xl:grid-cols-[1.5fr_1fr]')}>
        <div className="space-y-5">
          <Tile className="overflow-hidden animate-rise">
            <div className={clsx('h-3 border-b-[1.5px] border-line', income !== t.isRefund ? 'bg-mint' : 'bg-brand')} />
            <div className="p-6">
              <div className="flex flex-wrap items-start justify-between gap-4">
                <div className="min-w-0">
                  <div className="eyebrow">{t.isRefund ? 'Refund' : income ? 'Income' : 'Expense'} · {fmtDay(t.date)}</div>
                  <h1 className="mt-1 text-2xl font-black tracking-tight md:text-3xl">{t.description || shortAccount(t.account.name)}</h1>
                  <div className="mt-1 text-muted">{t.account.name}</div>
                </div>
                <div className="text-right">
                  <Money value={`${income !== t.isRefund ? '' : '-'}${t.amount}`} sign tone={income !== t.isRefund ? 'income' : 'expense'} className="text-3xl font-black md:text-4xl" />
                  <div className="mt-2">
                    <StatusChip status={t.status} />
                  </div>
                </div>
              </div>

              <dl className="mt-6 grid gap-x-6 gap-y-4 border-t-[1.5px] border-line/10 pt-5 sm:grid-cols-2 lg:grid-cols-3">
                <Fact label={income ? (t.isRefund ? 'Refunded to' : 'Paid by') : 'Paid to'}>{who ? <Link className="font-bold hover:underline" to={`/people/${who.id}`}>{who.fullName}</Link> : '—'}</Fact>
                <Fact label="Paid with">{methodText(t, member)}</Fact>
                {member && <Fact label={income ? 'Received by' : 'Member'}><Link className="font-bold hover:underline" to={`/people/${member.id}`}>{member.fullName}</Link></Fact>}
                <Fact label="Responsible">{t.responsibleUser.fullName}</Fact>
                <Fact label="Created">{fmtTime(t.createdAt)}</Fact>
                <Fact label="Last change">{fmtTime(t.updatedAt)}</Fact>
              </dl>

              {waiting && (
                <div className="mt-5">
                  <Notice tone="warn" title="Waiting for VP Finance">
                    A change to this record is waiting for approval. {isVp && <Link className="font-bold text-primary" to="/approvals">Review it →</Link>}
                  </Notice>
                </div>
              )}

              {canEdit && (
                <div className="mt-6 flex flex-wrap gap-2">
                  {open && (
                    <button className="btn-primary" disabled={busy} onClick={markDone}>
                      <CheckCircle2 className="h-4 w-4" /> Mark as Done
                    </button>
                  )}
                  {open && (
                    <button className="btn-secondary" disabled={busy} onClick={() => setEditing('edit')}>
                      <Pencil className="h-4 w-4" /> Edit
                    </button>
                  )}
                  {t.status === 'DONE' && isVp && (
                    <button className="btn-secondary" disabled={busy} onClick={() => setEditing('correct')}>
                      <Wrench className="h-4 w-4" /> Correct
                    </button>
                  )}
                  {t.status === 'DONE' && (
                    <button className="btn-secondary" disabled={busy} onClick={reverse}>
                      <RotateCcw className="h-4 w-4" /> Reverse
                    </button>
                  )}
                  {canDelete && (
                    <button className="btn-secondary text-expense" disabled={busy} onClick={remove}>
                      <Trash2 className="h-4 w-4" /> Delete
                    </button>
                  )}
                </div>
              )}
            </div>
          </Tile>

          <Tile className="p-6">
            <SectionTitle>In the books</SectionTitle>
            {t.journalEntries.length === 0 ? (
              <p className="text-sm text-muted">Nothing posted: only Done records reach the books.</p>
            ) : (
              <div className="space-y-5">
                {t.journalEntries.map((e) => (
                  <div key={e.id}>
                    <div className="mb-2 flex flex-wrap items-center gap-2 text-sm">
                      <span className="font-bold">{fmtDay(e.entryDate)}</span>
                      <span className="text-muted">{e.description}</span>
                      {e.reversesEntryId && <span className="chip border-expense/40 text-expense">Reversal{e.reversalReason ? `: ${e.reversalReason}` : ''}</span>}
                    </div>
                    <Table
                      head={
                        <>
                          <th className="py-2 pr-3">Account</th>
                          <th className="px-3 py-2 text-right">Debit</th>
                          <th className="py-2 pl-3 text-right">Credit</th>
                        </>
                      }
                    >
                      {e.lines.map((l, i) => (
                        <tr key={i}>
                          <td className="py-2 pr-3">
                            {l.account}
                            {l.person && <span className="text-muted"> · {l.person}</span>}
                          </td>
                          <td className="num px-3 py-2 text-right">{l.debit !== '0.000' ? fmt(l.debit) : ''}</td>
                          <td className="num py-2 pl-3 text-right">{l.credit !== '0.000' ? fmt(l.credit) : ''}</td>
                        </tr>
                      ))}
                    </Table>
                  </div>
                ))}
              </div>
            )}
          </Tile>
        </div>

        <div className="space-y-5">
          <Tile className="p-6">
            <SectionTitle>Receipts and proof</SectionTitle>
            <Attachments listPath={`/transactions/${t.id}/attachments`} canAdd={canEdit && t.status !== 'VOIDED'} canRemove={canEdit && open} />
          </Tile>
          <Tile className="p-6">
            <SectionTitle>History</SectionTitle>
            <ol className="relative space-y-4 border-l-2 border-dashed border-line/25 pl-5">
              {t.auditHistory.map((h, i) => (
                <li key={i} className="relative">
                  <span className="absolute -left-[27px] top-1 h-3 w-3 rounded-full border-[1.5px] border-line bg-gold" />
                  <div className="text-sm font-bold">{ACTION_LABEL[h.action] ?? h.action.replace(/^transaction\./, '').replace(/_/g, ' ')}</div>
                  <div className="text-xs text-muted">
                    {h.actor?.fullName ?? 'System'} · {fmtTime(h.at)}
                  </div>
                </li>
              ))}
            </ol>
          </Tile>
        </div>
      </div>

      {editing && <TransactionForm open onClose={() => setEditing(false)} initial={t} correction={editing === 'correct'} onSaved={refresh} />}
    </>
  );
}

function Fact({ label, children }: { label: string; children: React.ReactNode }) {
  return (
    <div>
      <dt className="text-xs font-bold uppercase tracking-wider text-muted">{label}</dt>
      <dd className="mt-0.5">{children}</dd>
    </div>
  );
}
