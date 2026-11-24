import { useQuery, useQueryClient } from '@tanstack/react-query';
import { Check, X } from 'lucide-react';
import { useState } from 'react';
import { Link } from 'react-router-dom';
import { api } from '../api/client';
import { Avatar } from '../components/Layout';
import { EmptyState, ErrorBox, Modal, Money, Notice, PageHeader, Segmented, StatusChip, Tile, errorText, useConfirm, useToast, PageSkeleton } from '../components/ui';
import { useAuth } from '../lib/auth';
import { fmtTime, relative } from '../lib/dates';

interface Approval {
  id: string;
  kind: string;
  status: 'PENDING' | 'APPROVED' | 'REJECTED' | 'CANCELLED';
  summary: string;
  amount: string | null;
  targetId: string | null;
  requestedBy: { id: string; fullName: string };
  createdAt: string;
  decidedBy: { id: string; fullName: string } | null;
  decidedAt: string | null;
  note: string | null;
  resultId: string | null;
}

const KIND: Record<string, string> = {
  TRANSACTION_DONE: 'Mark a transaction Done',
  TRANSACTION_REVERSE: 'Reverse a transaction',
  TREASURY_OPERATION: 'Treasury operation',
  MOVEMENT_REVERSE: 'Reverse a treasury operation',
  EXCHANGE_PAYMENT: 'Exchange payment',
  EXCHANGE_PAYMENT_REVERSE: 'Reverse an exchange payment',
  EXCHANGE_CONTRACT: 'Exchange contract',
  NC_PAYMENT: 'National Committee payment',
  NC_PAYMENT_REVERSE: 'Reverse a National Committee payment',
  EXCHANGE_REAPPROVAL: 'Re-approval',
};

function targetLink(a: Approval): string | null {
  if (!a.targetId) return null;
  if (a.kind.startsWith('TRANSACTION')) return `/transactions/${a.targetId}`;
  if (a.kind === 'EXCHANGE_CONTRACT' || a.kind === 'EXCHANGE_REAPPROVAL' || a.kind === 'EXCHANGE_PAYMENT') return `/operations/participants/${a.targetId}`;
  return null;
}

/** V17: Finance Manager changes waiting for VP Finance. The VP decides; a manager can cancel their own. */
export default function ApprovalsPage() {
  const qc = useQueryClient();
  const toast = useToast();
  const confirm = useConfirm();
  const { isVp, user } = useAuth();
  const [status, setStatus] = useState<'PENDING' | 'ALL'>('PENDING');
  const [notApplied, setNotApplied] = useState<string | null>(null);
  const q = useQuery({ queryKey: ['approvals', status], queryFn: () => api<Approval[] | { items: Approval[] }>('/approvals', { query: { status: status === 'PENDING' ? 'PENDING' : undefined } }) });
  const items = Array.isArray(q.data) ? q.data : (q.data?.items ?? []);
  const refresh = () => {
    for (const k of ['approvals', 'transactions', 'transaction', 'treasury', 'dashboard', 'exchange', 'nc']) qc.invalidateQueries({ queryKey: [k] });
  };
  const approve = async (a: Approval) => {
    const { ok } = await confirm({ title: 'Approve this change?', body: a.summary, confirm: 'Approve' });
    if (!ok) return;
    try {
      await api(`/approvals/${a.id}/approve`, { method: 'POST' });
      toast('Approved and applied.');
      refresh();
    } catch (e) {
      // The request stays waiting when it can't be applied (e.g. not enough money there).
      setNotApplied(errorText(e));
      refresh();
    }
  };
  const reject = async (a: Approval) => {
    const { ok, reason } = await confirm({ title: 'Reject this change?', body: a.summary, confirm: 'Reject', danger: true, reason: 'Tell them why' });
    if (!ok) return;
    try {
      await api(`/approvals/${a.id}/reject`, { method: 'POST', body: { note: reason } });
      toast('Rejected.');
      refresh();
    } catch (e) {
      toast(errorText(e), 'error');
    }
  };
  const cancel = async (a: Approval) => {
    const { ok } = await confirm({ title: 'Cancel your request?', body: a.summary, confirm: 'Cancel request', danger: true });
    if (!ok) return;
    try {
      await api(`/approvals/${a.id}/cancel`, { method: 'POST' });
      toast('Request cancelled.');
      refresh();
    } catch (e) {
      toast(errorText(e), 'error');
    }
  };

  return (
    <>
      <PageHeader
        eyebrow="VP Finance"
        title="Approvals"
        subtitle={isVp ? 'Changes Finance Managers asked for. Approving applies them at once.' : 'Your changes waiting for VP Finance.'}
        actions={<Segmented value={status} onChange={setStatus} options={[{ value: 'PENDING', label: 'Waiting' }, { value: 'ALL', label: 'All' }]} />}
      />
      {q.isLoading ? (
        <PageSkeleton />
      ) : q.error ? (
        <ErrorBox error={q.error} />
      ) : items.length === 0 ? (
        <Tile><EmptyState title="Nothing waiting" body="Every change has been decided." /></Tile>
      ) : (
        <div className="grid gap-4 lg:grid-cols-2">
          {items.map((a) => {
            const link = targetLink(a);
            return (
              <Tile key={a.id} className="flex flex-col p-5 animate-rise">
                <div className="flex items-start justify-between gap-3">
                  <div className="flex min-w-0 items-center gap-3">
                    <Avatar name={a.requestedBy.fullName} />
                    <div className="min-w-0">
                      <div className="truncate font-black">{a.requestedBy.fullName}</div>
                      <div className="text-xs text-muted">{relative(a.createdAt)}</div>
                    </div>
                  </div>
                  <StatusChip status={a.status} />
                </div>
                <div className="mt-4">
                  <div className="eyebrow">{KIND[a.kind] ?? a.kind}</div>
                  <div className="mt-1 font-bold">{link ? <Link className="hover:underline" to={link}>{a.summary}</Link> : a.summary}</div>
                  {a.amount && <Money value={a.amount} className="mt-1 block text-2xl font-black" />}
                </div>
                {a.status !== 'PENDING' && (
                  <div className="mt-3 text-sm text-muted">
                    {a.decidedBy?.fullName} · {fmtTime(a.decidedAt)}
                    {a.note && <> · “{a.note}”</>}
                  </div>
                )}
                {a.status === 'PENDING' && (
                  <div className="mt-auto flex flex-wrap gap-2 pt-5">
                    {isVp && (
                      <>
                        <button className="btn-primary" onClick={() => approve(a)}><Check className="h-4 w-4" /> Approve</button>
                        <button className="btn-secondary text-expense" onClick={() => reject(a)}><X className="h-4 w-4" /> Reject</button>
                      </>
                    )}
                    {a.requestedBy.id === user?.id && <button className="btn-ghost" onClick={() => cancel(a)}>Cancel request</button>}
                  </div>
                )}
              </Tile>
            );
          })}
        </div>
      )}
      <Modal open={!!notApplied} onClose={() => setNotApplied(null)} title="Not applied" footer={<button className="btn-primary" onClick={() => setNotApplied(null)}>OK</button>}>
        <Notice tone="warn" title={notApplied ?? ''}>The request is still waiting: fix the cause (for example set the opening balances in Treasury), then approve again, or reject it.</Notice>
      </Modal>
    </>
  );
}
