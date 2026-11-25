import { useQuery, useQueryClient } from '@tanstack/react-query';
import { ArrowLeft, FileSignature, Plus, RotateCcw } from 'lucide-react';
import { useState } from 'react';
import { Link, useParams } from 'react-router-dom';
import { api } from '../api/client';
import Attachments from '../components/Attachments';
import { PersonPicker } from '../components/pickers';
import { Chip, ErrorBox, Field, Modal, Money, Notice, SectionTitle, Spinner, StatusChip, Tile, clsx, errorText, useConfirm, useToast, PageSkeleton } from '../components/ui';
import { usePageTitle } from '../hooks/usePageTitle';
import { useAuth } from '../lib/auth';
import { fmtDay, todayIso } from '../lib/dates';
import { METHOD_LABEL, type PaymentMethod, type PersonRef } from '../lib/domain';
import { CATEGORY_LABEL, DURATION_LABEL, PAY_STATUS_LABEL, REVIEW_LABEL, STAGE_LABEL, type ParticipantDetail } from '../lib/exchange';
import { D, fmt, parseAmount, parseAmountOrZero } from '../lib/money';

export default function ParticipantPage() {
  const { id } = useParams();
  const qc = useQueryClient();
  const toast = useToast();
  const confirm = useConfirm();
  const { canEdit, isVp } = useAuth();
  const [paying, setPaying] = useState(false);
  const [settingDue, setSettingDue] = useState(false);
  const [contract, setContract] = useState(false);
  const [proofFor, setProofFor] = useState<string | null>(null);
  const q = useQuery({ queryKey: ['exchange', 'participant', id], queryFn: () => api<ParticipantDetail>(`/exchange/participants/${id}`) });
  usePageTitle(q.data?.fullName, 'Operations');
  if (q.isLoading) return <PageSkeleton />;
  if (q.error) return <ErrorBox error={q.error} onRetry={() => q.refetch()} />;
  const p = q.data!;
  const c = p.collection;
  const refresh = () => {
    for (const k of ['exchange', 'treasury', 'dashboard', 'approvals']) qc.invalidateQueries({ queryKey: [k] });
  };

  const reversePayment = async (paymentId: string, amount: string) => {
    const { ok, reason } = await confirm({ title: 'Reverse this payment?', body: `${fmt(amount)} TND. The money leaves where it went, and what is still due goes back up.`, confirm: 'Reverse', danger: true, reason: 'Why reverse it?' });
    if (!ok) return;
    try {
      const res = await api<{ approval?: unknown }>(`/exchange/payments/${paymentId}/reverse`, { method: 'POST', body: { reason } });
      toast(res?.approval ? 'Reversal sent to VP Finance for approval.' : 'Payment reversed.');
      refresh();
    } catch (e) {
      toast(errorText(e), 'error');
    }
  };
  const reapprove = async (value: boolean) => {
    const { ok } = await confirm({
      title: value ? 'Mark as re-approved?' : 'Undo re-approved?',
      body: value ? 'A re-approved participant owes nothing and is not counted by the National Committee (V22).' : 'They owe the normal amount again.',
      confirm: value ? 'Mark re-approved' : 'Undo',
    });
    if (!ok) return;
    try {
      const res = await api<{ approval?: unknown }>(`/exchange/participants/${p.id}/reapproval`, { method: 'PATCH', body: { reapproved: value } });
      toast(res?.approval ? 'Sent to VP Finance for approval.' : 'Saved.');
      refresh();
    } catch (e) {
      toast(errorText(e), 'error');
    }
  };

  const activePayments = c?.payments.filter((x) => !x.reversedAt) ?? [];
  return (
    <>
      <Link to={p.accepted ? '/operations/accepted' : '/operations'} className="btn-ghost -ml-3 mb-3">
        <ArrowLeft className="h-4 w-4" /> {p.accepted ? 'Accepted forecast' : 'Operations'}
      </Link>

      <div className="grid gap-5 xl:grid-cols-[1.4fr_1fr]">
        <div className="space-y-5">
          <Tile className="overflow-hidden">
            <div className="relative border-b-[1.5px] border-line bg-gradient-to-br from-hero to-hero-2 px-6 py-5 text-white">
              <div className="halftone absolute inset-0" />
              <div className="relative flex flex-wrap items-end justify-between gap-3">
                <div>
                  <div className="text-[11px] font-black uppercase tracking-[0.22em] text-white/80">
                    {p.direction} · {p.category ? CATEGORY_LABEL[p.category] : 'Unknown product'} {p.duration && `· ${DURATION_LABEL[p.duration]}`}
                  </div>
                  <h1 className="mt-1 text-3xl font-black tracking-tight">{p.fullName}</h1>
                  <div className="text-sm text-white/80">Application #{p.applicationId}</div>
                </div>
                <div className="rounded-xl border-2 border-white/80 bg-white/10 px-3 py-1.5 text-sm font-black">{p.gisStage ? STAGE_LABEL[p.gisStage] ?? p.gisStage : p.gisStatus}</div>
              </div>
            </div>
            <div className="grid gap-5 p-6 sm:grid-cols-3">
              <div>
                <div className="text-sm font-bold text-muted">Amount due</div>
                {c && (p.expected ?? null) !== null ? <Money value={p.expected} className="text-2xl font-black" /> : <span className="text-2xl font-black text-muted">To be set</span>}
              </div>
              <div>
                <div className="text-sm font-bold text-muted">Paid</div>
                <Money value={p.paid} tone="income" className="text-2xl font-black" />
              </div>
              <div>
                <div className="text-sm font-bold text-muted">Still due</div>
                {p.outstanding === null ? <span className="text-2xl font-black text-muted">—</span> : <Money value={p.outstanding} tone={D(p.outstanding).gt(0) ? 'expense' : undefined} className="text-2xl font-black" />}
                <div className="mt-1"><StatusChip status={p.status} label={PAY_STATUS_LABEL[p.status]} /></div>
              </div>
            </div>
            {canEdit && (
              <div className="flex flex-wrap gap-2 border-t-[1.5px] border-line/10 px-6 py-4">
                <button className="btn-primary" onClick={() => setPaying(true)} disabled={p.status === 'REAPPROVED'}>
                  <Plus className="h-4 w-4" /> Record a payment
                </button>
                <button className="btn-secondary" onClick={() => setContract(true)}>
                  <FileSignature className="h-4 w-4" /> Contract
                </button>
                {isVp && (
                  <button className="btn-secondary" onClick={() => setSettingDue(true)}>
                    Set amount due
                  </button>
                )}
                {p.direction === 'OGX' && !p.accepted && (p.reapproved ? (
                  <button className="btn-ghost" onClick={() => reapprove(false)}>Undo re-approved</button>
                ) : (
                  activePayments.length === 0 && <button className="btn-ghost" onClick={() => reapprove(true)}>Mark re-approved</button>
                ))}
              </div>
            )}
          </Tile>

          {p.accepted && (
            <Notice tone="info" title="Accepted in GIS, not yet approved">
              Payments and the contract you record now stay with them when GIS approves them.
            </Notice>
          )}
          {p.needsReview && (
            <Notice tone="warn" title="Needs review">
              {p.reviewReasons.map((r) => REVIEW_LABEL[r] ?? r).join(' ')}
            </Notice>
          )}

          <Tile className="p-6">
            <SectionTitle>Payments</SectionTitle>
            {!c?.payments.length ? (
              <p className="text-sm text-muted">No payment yet.</p>
            ) : (
              <ul className="divide-y divide-line/10">
                {c.payments.map((x) => (
                  <li key={x.id} className={clsx('py-3', x.reversedAt && 'opacity-60')}>
                    <div className="flex flex-wrap items-center justify-between gap-3">
                      <div>
                        <div className="font-bold">
                          {fmtDay(x.date)} · {METHOD_LABEL[x.method]}
                          {x.collectedByMember && <span className="text-muted"> · collected by {x.collectedByMember.fullName}</span>}
                        </div>
                        {x.description && <div className="text-sm text-muted">{x.description}</div>}
                        {x.reversedAt && <div className="text-xs font-bold text-expense">Reversed: {x.reversalReason}</div>}
                      </div>
                      <div className="flex items-center gap-2">
                        <Money value={x.amount} className="font-black" />
                        <button className="btn-ghost px-2 py-1 text-xs" onClick={() => setProofFor(x.id)}>
                          Proof {x.attachmentCount > 0 && `(${x.attachmentCount})`}
                        </button>
                        {canEdit && !x.reversedAt && (
                          <button className="btn-ghost px-2 py-1 text-xs" onClick={() => reversePayment(x.id, x.amount)}>
                            <RotateCcw className="h-3.5 w-3.5" /> Reverse
                          </button>
                        )}
                      </div>
                    </div>
                  </li>
                ))}
              </ul>
            )}
          </Tile>
        </div>

        <div className="space-y-5">
          <Tile className="p-6">
            <SectionTitle>Contract</SectionTitle>
            <div className="flex items-center gap-2">
              {c?.contractSigned === true ? <Chip tone="ok">Signed</Chip> : c?.contractSigned === false ? <Chip tone="expense">Not signed</Chip> : <Chip>No answer yet</Chip>}
              {c?.contractHolder && <span className="text-sm text-muted">kept by {c.contractHolder.fullName}</span>}
            </div>
            {c?.reapprovedAt && (
              <div className="mt-4">
                <Chip tone="gold">Re-approved {fmtDay(c.reapprovedAt)}</Chip>
              </div>
            )}
          </Tile>
          <Tile className="p-6">
            <SectionTitle>From GIS</SectionTitle>
            <dl className="grid grid-cols-2 gap-x-4 gap-y-3 text-sm">
              <Fact label="Opportunity">{p.opportunityTitle ?? '—'}</Fact>
              <Fact label="Host LC">{p.hostLc ?? '—'}</Fact>
              <Fact label="Home LC">{p.homeLc ?? '—'}</Fact>
              <Fact label="Accepted">{fmtDay(p.dateAccepted)}</Fact>
              <Fact label="Approved">{fmtDay(p.dateApproved)}</Fact>
              <Fact label="Realized">{fmtDay(p.dateRealized)}</Fact>
              <Fact label="Slot">{p.slotStart ? `${fmtDay(p.slotStart)} → ${fmtDay(p.slotEnd)}` : '—'}</Fact>
              <Fact label="Revenue account">{c?.revenueAccount?.name.replace(/^LC \| /, '') ?? '—'}</Fact>
            </dl>
          </Tile>
        </div>
      </div>

      {paying && <PaymentForm participant={p} onClose={() => setPaying(false)} onSaved={refresh} />}
      {settingDue && <AmountDueForm participant={p} onClose={() => setSettingDue(false)} onSaved={refresh} />}
      {contract && <ContractForm participant={p} onClose={() => setContract(false)} onSaved={refresh} />}
      <Modal open={!!proofFor} onClose={() => setProofFor(null)} title="Payment proof">
        {proofFor && <Attachments listPath={`/exchange/payments/${proofFor}/attachments`} canAdd={canEdit} canRemove={canEdit} />}
      </Modal>
    </>
  );
}

function Fact({ label, children }: { label: string; children: React.ReactNode }) {
  return (
    <div>
      <dt className="text-xs font-bold uppercase tracking-wider text-muted">{label}</dt>
      <dd className="mt-0.5 font-bold">{children}</dd>
    </div>
  );
}

function PaymentForm({ participant, onClose, onSaved }: { participant: ParticipantDetail; onClose: () => void; onSaved: () => void }) {
  const toast = useToast();
  const [amount, setAmount] = useState('');
  const [date, setDate] = useState(todayIso());
  const [method, setMethod] = useState<PaymentMethod>('BANK_1');
  const [member, setMember] = useState<PersonRef | null>(null);
  const [description, setDescription] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<unknown>(null);
  // V41: 0 is allowed (they paid nothing: recorded, nothing posts).
  const amountApi = parseAmountOrZero(amount);
  const tooMuch = amountApi && participant.outstanding !== null && D(amountApi).gt(D(participant.outstanding));
  const save = async () => {
    if (!amountApi || tooMuch) return;
    setBusy(true);
    setError(null);
    try {
      const res = await api<{ approval?: unknown }>(`/exchange/participants/${participant.id}/payments`, {
        method: 'POST',
        body: { amount: amountApi, date, method, ...(method === 'CASH' && member ? { collectedByMemberId: member.id } : {}), ...(description.trim() ? { description: description.trim() } : {}) },
      });
      toast(res?.approval ? 'Sent to VP Finance for approval.' : D(amountApi).isZero() ? 'Recorded: nothing paid.' : 'Collect! Payment recorded.');
      onSaved();
      onClose();
    } catch (e) {
      setError(e);
    } finally {
      setBusy(false);
    }
  };
  return (
    <Modal
      open
      onClose={onClose}
      title={`Payment from ${participant.fullName}`}
      side
      footer={
        <>
          <button className="btn-secondary" onClick={onClose}>Cancel</button>
          <button className="btn-primary" disabled={busy || !amountApi || !!tooMuch} onClick={save}>{busy && <Spinner />} Record payment</button>
        </>
      }
    >
      <div className="space-y-4">
        {error ? <ErrorBox error={error} /> : null}
        <div className="grid gap-4 sm:grid-cols-2">
          <Field label="Amount (TND)" error={tooMuch ? `More than what is still due (${fmt(participant.outstanding)} TND).` : undefined} hint={participant.outstanding !== null ? `Still due: ${fmt(participant.outstanding)} TND` : undefined}>
            <input className="input num text-lg font-black" inputMode="decimal" placeholder="0.000" value={amount} onChange={(e) => setAmount(e.target.value)} autoFocus />
          </Field>
          <Field label="Date">
            <input className="input" type="date" value={date} onChange={(e) => setDate(e.target.value)} />
          </Field>
        </div>
        <Field label="Paid with" hint={method === 'CASH' ? 'Cash: paid in cash.' : 'A bank transfer, or virement.'}>
          <div className="flex gap-2">
            {(['BANK_1', 'BANK_2', 'CASH'] as PaymentMethod[]).map((m) => (
              <button key={m} type="button" onClick={() => setMethod(m)} className={clsx('rounded-xl border-[1.5px] px-4 py-2 text-sm font-bold', method === m ? 'border-line bg-ink text-paper shadow-tile-sm' : 'border-line/25 bg-card')}>
                {METHOD_LABEL[m]}
              </button>
            ))}
          </div>
        </Field>
        {method === 'CASH' && (
          <Field label="Collected by (member)" hint="Empty: it went straight into Petty Cash.">
            <PersonPicker value={member} onChange={setMember} membersOnly />
          </Field>
        )}
        <Field label="Description" hint="Optional">
          <input className="input" value={description} onChange={(e) => setDescription(e.target.value)} />
        </Field>
      </div>
    </Modal>
  );
}

function AmountDueForm({ participant, onClose, onSaved }: { participant: ParticipantDetail; onClose: () => void; onSaved: () => void }) {
  const toast = useToast();
  const [amount, setAmount] = useState(participant.expected ?? '');
  const [reason, setReason] = useState('');
  const [error, setError] = useState<unknown>(null);
  const amountApi = parseAmount(amount) ?? (amount.trim() === '0' ? '0.000' : null);
  const save = async () => {
    try {
      await api(`/exchange/participants/${participant.id}/collection`, { method: 'PATCH', body: { expectedAmount: amountApi, reason: reason.trim() } });
      toast('Amount due saved.');
      onSaved();
      onClose();
    } catch (e) {
      setError(e);
    }
  };
  return (
    <Modal
      open
      onClose={onClose}
      title="Set amount due"
      footer={
        <>
          <button className="btn-secondary" onClick={onClose}>Cancel</button>
          <button className="btn-primary" disabled={!amountApi || reason.trim().length < 3} onClick={save}>Save</button>
        </>
      }
    >
      <div className="space-y-4">
        {error ? <ErrorBox error={error} /> : null}
        <Field label="Amount due (TND)">
          <input className="input num" value={amount} onChange={(e) => setAmount(e.target.value)} />
        </Field>
        <Field label="Why?">
          <textarea className="input min-h-[80px]" value={reason} onChange={(e) => setReason(e.target.value)} />
        </Field>
      </div>
    </Modal>
  );
}

function ContractForm({ participant, onClose, onSaved }: { participant: ParticipantDetail; onClose: () => void; onSaved: () => void }) {
  const toast = useToast();
  const c = participant.collection;
  const [signed, setSigned] = useState<boolean | null>(c?.contractSigned ?? null);
  const [holder, setHolder] = useState<PersonRef | null>(c?.contractHolder ?? null);
  const [error, setError] = useState<unknown>(null);
  const save = async () => {
    try {
      const res = await api<{ approval?: unknown }>(`/exchange/participants/${participant.id}/collection`, {
        method: 'PATCH',
        body: { contractSigned: signed, contractHolderId: signed ? (holder?.id ?? null) : null },
      });
      toast(res?.approval ? 'Sent to VP Finance for approval.' : 'Contract saved.');
      onSaved();
      onClose();
    } catch (e) {
      setError(e);
    }
  };
  return (
    <Modal
      open
      onClose={onClose}
      title="Contract"
      footer={
        <>
          <button className="btn-secondary" onClick={onClose}>Cancel</button>
          <button className="btn-primary" onClick={save}>Save</button>
        </>
      }
    >
      <div className="space-y-4">
        {error ? <ErrorBox error={error} /> : null}
        <Field label="Contract signed?">
          <div className="flex gap-2">
            {[
              { v: true, l: 'Yes' },
              { v: false, l: 'No' },
              { v: null, l: 'No answer' },
            ].map((o) => (
              <button key={String(o.v)} type="button" onClick={() => setSigned(o.v)} className={clsx('rounded-xl border-[1.5px] px-4 py-2 text-sm font-bold', signed === o.v ? 'border-line bg-ink text-paper shadow-tile-sm' : 'border-line/25 bg-card')}>
                {o.l}
              </button>
            ))}
          </div>
        </Field>
        {signed && (
          <Field label="Who keeps the contract?" hint="Optional">
            <PersonPicker value={holder} onChange={setHolder} membersOnly />
          </Field>
        )}
      </div>
    </Modal>
  );
}
