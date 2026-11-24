import { useQuery, useQueryClient } from '@tanstack/react-query';
import { ArrowRight } from 'lucide-react';
import { useMemo, useState } from 'react';
import { api } from '../api/client';
import { todayIso } from '../lib/dates';
import { BANKS, LOCATION_LABEL, LOCATIONS, type Location, type PersonRef } from '../lib/domain';
import { D, fmt, parseAmount } from '../lib/money';
import { PersonPicker } from './pickers';
import { ErrorBox, Field, Modal, Notice, Spinner, clsx, useToast } from './ui';

export type OperationKind = 'transfer' | 'deposit' | 'withdrawal' | 'handover' | 'advance' | 'advanceReturn' | 'reimbursement' | 'openingBalance';

export const OPERATIONS: Record<OperationKind, { title: string; intro: string; path: string }> = {
  transfer: { title: 'Transfer', intro: 'Move money between UIB and Attijari. No P&L effect.', path: '/treasury/transfers' },
  deposit: { title: 'Deposit', intro: 'Cash from Petty Cash goes into a bank (V14). No P&L effect.', path: '/treasury/deposits' },
  withdrawal: { title: 'Withdrawal', intro: 'Cash comes out of a bank into Petty Cash (V14). No P&L effect.', path: '/treasury/withdrawals' },
  handover: { title: 'Member hands over', intro: 'A member hands over LC money they collected. It was already counted as income.', path: '/treasury/handovers' },
  advance: {
    title: 'Give to a member',
    intro: 'Give LC money to a member who will spend it for the LC. It is not an expense yet: when they pay, record the expense with Cash, the member, and "LC money given to them". Money left over comes back with "Member returns money".',
    path: '/treasury/advances',
  },
  advanceReturn: { title: 'Member returns money', intro: 'The member gives back LC money they did not spend.', path: '/treasury/advance-returns' },
  reimbursement: { title: 'Reimburse a member', intro: 'Pay back a member who spent their own money for the LC. Choose the expenses being paid back.', path: '/treasury/reimbursements' },
  openingBalance: { title: 'Opening balance', intro: 'The starting balance of a location. VP Finance sets it once per location.', path: '/treasury/opening-balances' },
};

interface MemberBalances {
  memberHeldFunds: string;
  owedByLc: string;
  openAdvance: string;
  unreimbursedExpenses: { transactionId: string; date: string; account: string; description: string | null; amount: string; remaining: string }[];
}

export default function TreasuryOperationForm({ kind, onClose, presetPerson, openingSet }: { kind: OperationKind; onClose: () => void; presetPerson?: PersonRef | null; openingSet?: Record<Location, boolean> }) {
  const qc = useQueryClient();
  const toast = useToast();
  const op = OPERATIONS[kind];
  const [amount, setAmount] = useState('');
  const [date, setDate] = useState(todayIso());
  const [description, setDescription] = useState('');
  const [from, setFrom] = useState<Location>(kind === 'withdrawal' || kind === 'transfer' ? 'BANK_1' : 'PETTY_CASH');
  const [to, setTo] = useState<Location>(kind === 'transfer' ? 'BANK_2' : kind === 'deposit' ? 'BANK_1' : 'PETTY_CASH');
  const [location, setLocation] = useState<Location>(LOCATIONS.find((l) => !openingSet?.[l]) ?? 'BANK_1');
  const [person, setPerson] = useState<PersonRef | null>(presetPerson ?? null);
  const [picked, setPicked] = useState<Record<string, string>>({});
  const [touched, setTouched] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<unknown>(null);

  const needsPerson = ['handover', 'advance', 'advanceReturn', 'reimbursement'].includes(kind);
  const balances = useQuery({
    queryKey: ['treasury', 'member', person?.id],
    queryFn: () => api<MemberBalances>(`/treasury/members/${person!.id}/balances`),
    enabled: needsPerson && !!person,
  });
  const limit = useMemo(() => {
    const b = balances.data;
    if (!b) return null;
    if (kind === 'handover') return { value: b.memberHeldFunds, text: 'LC money they hold' };
    if (kind === 'advanceReturn') return { value: b.openAdvance, text: 'LC money given to them, not spent' };
    return null;
  }, [balances.data, kind]);

  const reimbTotal = Object.values(picked).reduce((s, v) => s.plus(D(parseAmount(v) ?? 0)), D(0));
  const amountApi = kind === 'reimbursement' ? (reimbTotal.gt(0) ? reimbTotal.toFixed(3) : null) : parseAmount(amount);
  const errors = {
    amount: !amountApi ? (kind === 'reimbursement' ? 'Choose at least one expense.' : 'Enter an amount above 0.') : limit && D(amountApi).gt(D(limit.value)) ? `At most ${fmt(limit.value)} TND: ${limit.text}.` : null,
    person: needsPerson && !person ? 'Choose the member.' : null,
    same: kind === 'transfer' && from === to ? 'Choose two different banks.' : null,
  };
  const valid = Object.values(errors).every((e) => !e);

  const body = (): Record<string, unknown> => {
    const base = { date, ...(description.trim() ? { description: description.trim() } : {}) };
    switch (kind) {
      case 'transfer':
        return { ...base, amount: amountApi, fromLocation: from, toLocation: to };
      case 'deposit':
        return { ...base, amount: amountApi, location: to, nature: 'TRANSFER', counterLocation: 'PETTY_CASH' };
      case 'withdrawal':
        return { ...base, amount: amountApi, location: from, nature: 'TRANSFER', counterLocation: 'PETTY_CASH' };
      case 'handover':
      case 'advanceReturn':
        return { ...base, amount: amountApi, memberId: person!.id, toLocation: to };
      case 'advance':
        return { ...base, amount: amountApi, memberId: person!.id, fromLocation: from };
      case 'reimbursement':
        return {
          ...base,
          memberId: person!.id,
          fromLocation: from,
          expenses: Object.entries(picked)
            .filter(([, v]) => parseAmount(v))
            .map(([transactionId, v]) => ({ transactionId, amount: parseAmount(v) })),
        };
      case 'openingBalance':
        return { ...base, amount: amountApi, location };
    }
  };

  const submit = async () => {
    setTouched(true);
    if (!valid) return;
    setBusy(true);
    setError(null);
    try {
      const res = await api<{ approval?: unknown }>(op.path, { method: 'POST', body: body() });
      for (const k of ['treasury', 'dashboard', 'people', 'approvals', 'transactions']) qc.invalidateQueries({ queryKey: [k] });
      toast(res?.approval ? 'Sent to VP Finance for approval.' : `${op.title}: saved.`);
      onClose();
    } catch (e) {
      setError(e);
    } finally {
      setBusy(false);
    }
  };

  const LocButtons = ({ value, onChange, options }: { value: Location; onChange: (l: Location) => void; options: Location[] }) => (
    <div className="flex flex-wrap gap-2">
      {options.map((l) => (
        <button
          type="button"
          key={l}
          onClick={() => onChange(l)}
          className={clsx('rounded-xl border-[1.5px] px-4 py-2 text-sm font-bold', value === l ? 'border-line bg-ink text-paper shadow-tile-sm' : 'border-line/25 bg-card hover:border-line/60')}
        >
          {LOCATION_LABEL[l]}
        </button>
      ))}
    </div>
  );

  const flowFrom = kind === 'handover' || kind === 'advanceReturn' ? person?.fullName ?? 'Member' : kind === 'deposit' ? 'Petty Cash' : kind === 'openingBalance' ? 'Opening' : LOCATION_LABEL[from];
  const flowTo = kind === 'advance' || kind === 'reimbursement' ? person?.fullName ?? 'Member' : kind === 'withdrawal' ? 'Petty Cash' : kind === 'openingBalance' ? LOCATION_LABEL[location] : LOCATION_LABEL[to];

  return (
    <Modal
      open
      onClose={onClose}
      title={op.title}
      side
      wide={kind === 'reimbursement'}
      footer={
        <>
          <button className="btn-secondary" onClick={onClose}>
            Cancel
          </button>
          <button className="btn-primary" onClick={submit} disabled={busy}>
            {busy && <Spinner />} Save
          </button>
        </>
      }
    >
      <div className="space-y-5">
        <p className="text-sm text-muted">{op.intro}</p>
        {error ? <ErrorBox error={error} /> : null}

        <div className="flex items-center justify-center gap-3 rounded-tile border-[1.5px] border-dashed border-line/30 bg-sunken px-4 py-3 text-sm font-black">
          <span className="truncate">{flowFrom}</span>
          <ArrowRight className="h-4 w-4 shrink-0 text-brand" />
          <span className="truncate">{flowTo}</span>
          {amountApi && <span className="num ml-2 rounded-lg border-[1.5px] border-line bg-card px-2 py-0.5">{fmt(amountApi)} TND</span>}
        </div>

        {needsPerson && (
          <Field label="Member" error={touched && errors.person}>
            <PersonPicker value={person} onChange={(p) => (setPerson(p), setPicked({}))} membersOnly invalid={touched && !!errors.person} />
          </Field>
        )}
        {needsPerson && balances.data && (
          <div className="flex flex-wrap gap-2 text-xs">
            <span className="chip border-line/20 text-muted">Holds {fmt(balances.data.memberHeldFunds)} TND</span>
            <span className="chip border-line/20 text-muted">Given, not spent {fmt(balances.data.openAdvance)} TND</span>
            <span className="chip border-line/20 text-muted">LC owes them {fmt(balances.data.owedByLc)} TND</span>
          </div>
        )}

        {(kind === 'transfer' || kind === 'withdrawal' || kind === 'advance' || kind === 'reimbursement') && (
          <Field label="From" error={touched && errors.same}>
            <LocButtons value={from} onChange={setFrom} options={kind === 'transfer' || kind === 'withdrawal' ? BANKS : LOCATIONS} />
          </Field>
        )}
        {(kind === 'transfer' || kind === 'deposit' || kind === 'handover' || kind === 'advanceReturn') && (
          <Field label="Into">
            <LocButtons value={to} onChange={setTo} options={kind === 'transfer' || kind === 'deposit' ? BANKS : LOCATIONS} />
          </Field>
        )}
        {kind === 'openingBalance' && (
          <Field label="Location">
            <LocButtons value={location} onChange={setLocation} options={LOCATIONS.filter((l) => !openingSet?.[l])} />
          </Field>
        )}

        {kind === 'reimbursement' ? (
          <Field label="Expenses paid back" error={touched && errors.amount}>
            {!person ? (
              <p className="text-sm text-muted">Choose the member first.</p>
            ) : balances.data?.unreimbursedExpenses.length === 0 ? (
              <Notice tone="ok" title="Nothing to pay back">This member has no expense waiting to be reimbursed.</Notice>
            ) : (
              <div className="space-y-2">
                {balances.data?.unreimbursedExpenses.map((e) => (
                  <div key={e.transactionId} className="flex flex-wrap items-center gap-3 rounded-xl border-[1.5px] border-line/15 px-3 py-2.5">
                    <input
                      type="checkbox"
                      className="h-4 w-4 accent-[rgb(var(--primary))]"
                      checked={picked[e.transactionId] !== undefined}
                      onChange={(ev) =>
                        setPicked((p) => {
                          const n = { ...p };
                          if (ev.target.checked) n[e.transactionId] = e.remaining;
                          else delete n[e.transactionId];
                          return n;
                        })
                      }
                    />
                    <div className="min-w-0 flex-1">
                      <div className="truncate text-sm font-bold">{e.description || e.account}</div>
                      <div className="text-xs text-muted">
                        {e.date} · still owed {fmt(e.remaining)} of {fmt(e.amount)} TND
                      </div>
                    </div>
                    {picked[e.transactionId] !== undefined && (
                      <input className="input num w-32 py-1.5" value={picked[e.transactionId]} onChange={(ev) => setPicked((p) => ({ ...p, [e.transactionId]: ev.target.value }))} />
                    )}
                  </div>
                ))}
              </div>
            )}
          </Field>
        ) : (
          <div className="grid gap-4 sm:grid-cols-2">
            <Field label="Amount (TND)" error={touched && errors.amount} hint={limit ? `Up to ${fmt(limit.value)} TND` : undefined}>
              <input className={clsx('input num text-lg font-black', touched && errors.amount && 'border-expense')} inputMode="decimal" placeholder="0.000" value={amount} onChange={(e) => setAmount(e.target.value)} />
            </Field>
            <Field label="Date">
              <input className="input" type="date" value={date} onChange={(e) => setDate(e.target.value)} />
            </Field>
          </div>
        )}
        {kind === 'reimbursement' && (
          <Field label="Date">
            <input className="input" type="date" value={date} onChange={(e) => setDate(e.target.value)} />
          </Field>
        )}

        <Field label="Description" hint="Optional">
          <input className="input" value={description} onChange={(e) => setDescription(e.target.value)} />
        </Field>
      </div>
    </Modal>
  );
}
