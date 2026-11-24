import { useQuery, useQueryClient } from '@tanstack/react-query';
import { useMemo, useState } from 'react';
import { api } from '../api/client';
import { useAuth } from '../lib/auth';
import { todayIso } from '../lib/dates';
import { METHOD_LABEL, type AccountRef, type PaymentMethod, type PersonRef, type Transaction, type TxStatus, type TxType } from '../lib/domain';
import { D, fmt, parseAmount } from '../lib/money';
import { AccountPicker, PersonPicker } from './pickers';
import { ErrorBox, Field, Modal, Notice, Segmented, Spinner, clsx, useToast } from './ui';

interface Positions {
  memberAdvances: { person: PersonRef; amount: string }[];
}

/**
 * Create, edit or (VP Finance) correct a transaction. The same rules as the app:
 * UIB / Attijari / Cash plus an optional member (V1); Done needs a method and the person;
 * a cash expense paid by a member who holds LC money given to them asks whose money paid (V39).
 */
export default function TransactionForm({ open, onClose, initial, correction, onSaved }: { open: boolean; onClose: () => void; initial?: Transaction | null; correction?: boolean; onSaved?: (t: Transaction) => void }) {
  const qc = useQueryClient();
  const toast = useToast();
  const { isVp, user } = useAuth();
  const editing = !!initial && !correction;

  const [type, setType] = useState<TxType>(initial?.type ?? 'EXPENSE');
  const [amount, setAmount] = useState(initial ? initial.amount : '');
  const [date, setDate] = useState(initial?.date ?? todayIso());
  const [account, setAccount] = useState<AccountRef | null>(initial?.account ?? null);
  const [description, setDescription] = useState(initial?.description ?? '');
  const [method, setMethod] = useState<PaymentMethod | null>(initial?.paymentMethod ?? null);
  const [member, setMember] = useState<PersonRef | null>((initial?.type === 'INCOME' ? initial?.receivedBy : initial?.paidBy) ?? null);
  const [counterparty, setCounterparty] = useState<PersonRef | null>((initial?.type === 'INCOME' ? initial?.payer : initial?.payee) ?? null);
  const [status, setStatus] = useState<Exclude<TxStatus, 'VOIDED'>>(correction ? 'DONE' : initial && initial.status !== 'VOIDED' ? initial.status : 'DRAFT');
  const [fromGiven, setFromGiven] = useState(initial?.paymentSource === 'MEMBER_ADVANCE');
  const [touched, setTouched] = useState(false);
  const [paymentTouched, setPaymentTouched] = useState(false);
  const [reason, setReason] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<unknown>(null);

  const positions = useQuery({ queryKey: ['treasury', 'positions'], queryFn: () => api<Positions>('/treasury/member-positions'), enabled: open });
  const given = useMemo(() => D(positions.data?.memberAdvances.find((p) => p.person.id === member?.id)?.amount ?? 0), [positions.data, member]);

  const isRefund = type === 'INCOME' && !!(account as { isRefund?: boolean } | null)?.isRefund;
  // An old expense paid from member-held cash keeps its source until the payment is changed.
  const keepsLegacy = !paymentTouched && initial?.type === 'EXPENSE' && initial?.paymentSource === 'MEMBER_HELD';
  const asksWhoseMoney = !keepsLegacy && type === 'EXPENSE' && method === 'CASH' && !!member && (given.gt(0) || initial?.paymentSource === 'MEMBER_ADVANCE');
  const paysFromGiven = asksWhoseMoney && fromGiven;
  const done = status === 'DONE';
  const amountApi = parseAmount(amount);
  const errors = {
    amount: !amountApi ? 'Enter an amount above 0 (up to 3 decimals).' : null,
    account: !account ? 'Choose an account.' : null,
    method: done && !method && !keepsLegacy ? 'Done needs how it was paid.' : null,
    counterparty: done && !counterparty ? (type === 'INCOME' ? 'Done needs who paid.' : 'Done needs who was paid.') : null,
    reason: correction && reason.trim().length < 3 ? 'Say why it is corrected.' : null,
  };
  const valid = Object.values(errors).every((e) => !e);

  const reset = () => {
    setTouched(false);
    setError(null);
  };

  const submit = async () => {
    setTouched(true);
    if (!valid) return;
    setBusy(true);
    setError(null);
    const income = type === 'INCOME';
    const body: Record<string, unknown> = {
      ...(!editing ? { type } : {}),
      amount: amountApi,
      date,
      accountId: account!.id,
      description: description.trim() || null,
      [income ? 'payerId' : 'payeeId']: counterparty?.id ?? null,
    };
    if (paysFromGiven) {
      body.paymentSource = 'MEMBER_ADVANCE';
      body.paidByMemberId = member!.id;
    } else if (!keepsLegacy) {
      body.paymentMethod = method;
      body[income ? 'receivedByMemberId' : 'paidByMemberId'] = method === 'CASH' ? (member?.id ?? null) : null;
    }
    if (!correction) body.status = status;
    try {
      let saved: Transaction & { approval?: unknown };
      if (correction && initial) {
        saved = await api(`/transactions/${initial.id}/correct`, { method: 'POST', body: { ...body, type, reason: reason.trim() } });
      } else if (editing && initial) {
        saved = await api(`/transactions/${initial.id}`, { method: 'PATCH', body, ifMatch: initial.updatedAt });
      } else {
        saved = await api('/transactions', { method: 'POST', body });
      }
      qc.invalidateQueries({ queryKey: ['transactions'] });
      qc.invalidateQueries({ queryKey: ['transaction'] });
      qc.invalidateQueries({ queryKey: ['dashboard'] });
      qc.invalidateQueries({ queryKey: ['treasury'] });
      qc.invalidateQueries({ queryKey: ['approvals'] });
      toast(
        saved.approval
          ? 'Saved. Marking it Done waits for VP Finance.'
          : correction
            ? 'Corrected: reversed and posted again.'
            : editing
              ? 'Transaction saved.'
              : status === 'DONE'
                ? 'Collect! Transaction recorded.'
                : 'Transaction saved.',
      );
      // Close first: a page that clears its "?new=1" on close must not undo onSaved's navigation.
      onClose();
      onSaved?.(saved);
    } catch (e) {
      setError(e);
    } finally {
      setBusy(false);
    }
  };

  const title = correction ? 'Correct transaction' : editing ? 'Edit transaction' : 'New transaction';
  const counterLabel = type === 'INCOME' ? (isRefund ? 'Refunded to' : 'Paid by (payer)') : 'Paid to (payee)';
  const memberLabel = type === 'INCOME' ? 'Received by (member)' : 'Paid by (member)';

  return (
    <Modal
      open={open}
      onClose={() => (reset(), onClose())}
      title={title}
      side
      wide
      footer={
        <>
          <button className="btn-secondary" onClick={onClose}>
            Cancel
          </button>
          <button className="btn-primary" onClick={submit} disabled={busy}>
            {busy && <Spinner />}
            {correction ? 'Reverse and post again' : 'Save'}
          </button>
        </>
      }
    >
      <div className="space-y-5">
        {error ? <ErrorBox error={error} /> : null}
        {correction && (
          <Notice tone="info" title="How a correction works">
            The current version is reversed and the corrected one is posted, in one step. Balances and the P&amp;L show only the corrected figures; the history keeps both.
          </Notice>
        )}
        {!editing && !correction && (
          <Segmented
            value={type}
            onChange={(t) => {
              setType(t);
              setAccount(null);
              setCounterparty(null);
              setMember(null);
            }}
            options={[
              { value: 'EXPENSE', label: 'Expense' },
              { value: 'INCOME', label: 'Income' },
            ]}
          />
        )}

        <div className="grid gap-4 sm:grid-cols-2">
          <Field label="Amount (TND)" error={touched && errors.amount}>
            <input className={clsx('input num text-lg font-black', touched && errors.amount && 'border-expense')} inputMode="decimal" placeholder="0.000" value={amount} onChange={(e) => setAmount(e.target.value)} autoFocus />
          </Field>
          <Field label="Date">
            <input className="input" type="date" value={date} onChange={(e) => setDate(e.target.value)} />
          </Field>
        </div>

        <Field label="Account" error={touched && errors.account}>
          <AccountPicker direction={type === 'INCOME' ? 'income' : 'expense'} value={account} onChange={setAccount} invalid={touched && !!errors.account} />
        </Field>

        <Field label="Description" hint="Optional">
          <input className="input" value={description} onChange={(e) => setDescription(e.target.value)} placeholder="What was it for?" />
        </Field>

        <div className="grid gap-4 sm:grid-cols-2">
          <Field label="How it was paid" error={touched && errors.method}>
            <div className="flex flex-wrap gap-2">
              {(['BANK_1', 'BANK_2', 'CASH'] as PaymentMethod[]).map((m) => (
                <button
                  key={m}
                  type="button"
                  onClick={() => {
                    setMethod(m);
                    setPaymentTouched(true);
                    if (m !== 'CASH') setMember(null);
                  }}
                  className={clsx(
                    'rounded-xl border-[1.5px] px-4 py-2 text-sm font-bold transition',
                    method === m ? 'border-line bg-ink text-paper shadow-tile-sm' : 'border-line/25 bg-card hover:border-line/60',
                  )}
                >
                  {METHOD_LABEL[m]}
                </button>
              ))}
            </div>
            {keepsLegacy && <span className="mt-1 block text-xs text-muted">Kept as recorded (cash a member held) until you change it.</span>}
          </Field>
          <Field label={counterLabel} error={touched && errors.counterparty} hint={done ? undefined : 'Needed to mark it Done'}>
            <PersonPicker value={counterparty} onChange={setCounterparty} invalid={touched && !!errors.counterparty} allowCreate />
          </Field>
        </div>

        {method === 'CASH' && (
          <div className="grid gap-4 sm:grid-cols-2">
            <Field label={memberLabel} hint={type === 'INCOME' ? 'Empty: it went into Petty Cash.' : 'Empty: paid from Petty Cash.'}>
              <PersonPicker
                value={member}
                onChange={(p) => {
                  setMember(p);
                  setPaymentTouched(true);
                  setFromGiven(true);
                }}
                membersOnly
              />
            </Field>
            {asksWhoseMoney && (
              <Field label="Whose money paid it?">
                <Segmented
                  value={fromGiven ? 'given' : 'own'}
                  onChange={(v) => {
                    setFromGiven(v === 'given');
                    setPaymentTouched(true);
                  }}
                  options={[
                    { value: 'given', label: 'LC money given to them' },
                    { value: 'own', label: 'Their own money' },
                  ]}
                />
                <span className="mt-1.5 block text-xs text-muted">
                  {fromGiven ? `Paid out of the LC money ${member!.fullName} holds (${fmt(given)} TND). The LC owes them nothing.` : `${member!.fullName} paid personally: the LC owes it back to them.`}
                </span>
              </Field>
            )}
          </div>
        )}

        {!correction && (
          <Field label="Status" hint={done ? (user?.role === 'FINANCE_MANAGER' ? 'Done waits for VP Finance to approve it.' : 'Done posts it to the books.') : 'Draft and Pending never count in balances or the P&L.'}>
            <Segmented
              value={status}
              onChange={setStatus}
              options={[
                { value: 'DRAFT', label: 'Draft' },
                { value: 'PENDING', label: 'Pending' },
                { value: 'DONE', label: 'Done' },
              ]}
            />
          </Field>
        )}

        {correction && (
          <Field label="Why correct it?" error={touched && errors.reason}>
            <textarea className="input min-h-[80px]" value={reason} onChange={(e) => setReason(e.target.value)} />
          </Field>
        )}
        {!isVp && editing && <p className="text-xs text-muted">Only VP Finance can change who is responsible for a record.</p>}
      </div>
    </Modal>
  );
}
