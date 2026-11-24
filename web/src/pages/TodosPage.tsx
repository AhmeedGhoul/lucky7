import { useQuery, useQueryClient } from '@tanstack/react-query';
import { Check, Circle, CircleDot, Plus, Trash2 } from 'lucide-react';
import { useState } from 'react';
import { api } from '../api/client';
import { AccountPicker, PersonPicker } from '../components/pickers';
import { Chip, EmptyState, ErrorBox, Field, Modal, Money, PageHeader, Segmented, Spinner, Tile, clsx, errorText, useConfirm, useToast, PageSkeleton } from '../components/ui';
import { useAuth } from '../lib/auth';
import { fmtDay } from '../lib/dates';
import { shortAccount, type AccountRef, type PersonRef } from '../lib/domain';
import { parseAmount } from '../lib/money';

interface Todo {
  id: string;
  title: string;
  description: string | null;
  dueDate: string | null;
  priority: 'LOW' | 'MEDIUM' | 'HIGH';
  status: 'TODO' | 'IN_PROGRESS' | 'DONE';
  responsibleUser: { id: string; fullName: string };
  expectedAmount: string | null;
  suggestedAccount: AccountRef | null;
  person: PersonRef | null;
  completedAt: string | null;
  overdue: boolean;
  dueToday: boolean;
  updatedAt: string;
}

const PRIORITY = { HIGH: { label: 'High', tone: 'expense' }, MEDIUM: { label: 'Medium', tone: 'warn' }, LOW: { label: 'Low', tone: 'muted' } } as const;

/** Spec §12: reminders (planned purchases, money to collect, actions). They never post. */
export default function TodosPage() {
  const qc = useQueryClient();
  const toast = useToast();
  const confirm = useConfirm();
  const { canEdit } = useAuth();
  const [scope, setScope] = useState<'mine' | 'all'>('mine');
  const [show, setShow] = useState<'open' | 'done'>('open');
  const [editing, setEditing] = useState<Todo | 'new' | null>(null);
  const q = useQuery({
    queryKey: ['todos', scope, show],
    queryFn: () => api<{ items: Todo[] }>('/todos', { query: { mine: scope === 'mine' ? true : undefined, status: show === 'done' ? 'DONE' : undefined } }),
  });
  const items = (q.data?.items ?? []).filter((t) => (show === 'done' ? t.status === 'DONE' : t.status !== 'DONE'));
  const setStatus = async (t: Todo, status: Todo['status']) => {
    try {
      await api(`/todos/${t.id}`, { method: 'PATCH', body: { status } });
      qc.invalidateQueries({ queryKey: ['todos'] });
      qc.invalidateQueries({ queryKey: ['dashboard'] });
      if (status === 'DONE') toast('Done. Nice roll!');
    } catch (e) {
      toast(errorText(e), 'error');
    }
  };
  const remove = async (t: Todo) => {
    const { ok } = await confirm({ title: 'Delete this To-Do?', body: t.title, confirm: 'Delete', danger: true });
    if (!ok) return;
    await api(`/todos/${t.id}`, { method: 'DELETE' }).catch((e) => toast(errorText(e), 'error'));
    qc.invalidateQueries({ queryKey: ['todos'] });
  };

  return (
    <>
      <PageHeader
        eyebrow="Planner"
        title="To-Dos"
        subtitle="Planned purchases, money to collect, things not to forget. They never count in the books."
        actions={canEdit && <button className="btn-primary" onClick={() => setEditing('new')}><Plus className="h-4 w-4" /> New To-Do</button>}
      />
      <div className="mb-5 flex flex-wrap gap-3">
        <Segmented value={scope} onChange={setScope} options={[{ value: 'mine', label: 'Mine' }, { value: 'all', label: 'Everyone' }]} />
        <Segmented value={show} onChange={setShow} options={[{ value: 'open', label: 'Open' }, { value: 'done', label: 'Done' }]} />
      </div>
      {q.isLoading ? (
        <PageSkeleton />
      ) : q.error ? (
        <ErrorBox error={q.error} />
      ) : items.length === 0 ? (
        <Tile><EmptyState title={show === 'open' ? 'Nothing to do' : 'Nothing done yet'} body={show === 'open' ? 'Add a reminder for a purchase or money to collect.' : undefined} /></Tile>
      ) : (
        <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-3">
          {items.map((t) => (
            <Tile key={t.id} className={clsx('flex flex-col p-4', t.status === 'DONE' && 'opacity-70')}>
              <div className="flex items-start gap-3">
                <button
                  disabled={!canEdit}
                  className={clsx('mt-0.5 flex h-6 w-6 shrink-0 items-center justify-center rounded-lg border-[1.5px] border-line', t.status === 'DONE' ? 'bg-ok text-white' : 'bg-card hover:bg-sunken')}
                  onClick={() => setStatus(t, t.status === 'DONE' ? 'TODO' : 'DONE')}
                  aria-label={t.status === 'DONE' ? 'Mark as not done' : 'Mark as done'}
                >
                  {t.status === 'DONE' && <Check className="h-4 w-4" />}
                </button>
                <button className="min-w-0 flex-1 text-left" onClick={() => canEdit && setEditing(t)}>
                  <div className={clsx('font-black', t.status === 'DONE' && 'line-through')}>{t.title}</div>
                  {t.description && <div className="mt-0.5 line-clamp-2 text-sm text-muted">{t.description}</div>}
                </button>
                {canEdit && <button className="rounded-lg p-1 text-faint hover:text-expense" onClick={() => remove(t)} aria-label="Delete"><Trash2 className="h-4 w-4" /></button>}
              </div>
              <div className="mt-3 flex flex-wrap items-center gap-1.5">
                <Chip tone={PRIORITY[t.priority].tone}>{PRIORITY[t.priority].label}</Chip>
                {t.dueDate && <Chip tone={t.overdue ? 'expense' : t.dueToday ? 'warn' : 'muted'}>{t.overdue ? 'Overdue · ' : t.dueToday ? 'Today · ' : ''}{fmtDay(t.dueDate)}</Chip>}
                {t.status === 'IN_PROGRESS' && <Chip tone="sky"><CircleDot className="h-3 w-3" /> In progress</Chip>}
                {t.expectedAmount && <Chip><Money value={t.expectedAmount} /></Chip>}
              </div>
              <div className="mt-auto flex items-center justify-between pt-3 text-xs text-muted">
                <span>{t.responsibleUser.fullName}{t.person && ` · ${t.person.fullName}`}</span>
                {canEdit && t.status === 'TODO' && <button className="font-bold text-primary" onClick={() => setStatus(t, 'IN_PROGRESS')}><Circle className="mr-1 inline h-3 w-3" />Start</button>}
              </div>
            </Tile>
          ))}
        </div>
      )}
      {editing && <TodoForm initial={editing === 'new' ? null : editing} onClose={() => setEditing(null)} />}
    </>
  );
}

function TodoForm({ initial, onClose }: { initial: Todo | null; onClose: () => void }) {
  const qc = useQueryClient();
  const toast = useToast();
  const [title, setTitle] = useState(initial?.title ?? '');
  const [description, setDescription] = useState(initial?.description ?? '');
  const [dueDate, setDueDate] = useState(initial?.dueDate ?? '');
  const [priority, setPriority] = useState<Todo['priority']>(initial?.priority ?? 'MEDIUM');
  const [amount, setAmount] = useState(initial?.expectedAmount ?? '');
  const [account, setAccount] = useState<AccountRef | null>(initial?.suggestedAccount ?? null);
  const [person, setPerson] = useState<PersonRef | null>(initial?.person ?? null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<unknown>(null);
  const save = async () => {
    if (!title.trim()) return;
    setBusy(true);
    try {
      const body = {
        title: title.trim(),
        description: description.trim() || (initial ? null : undefined),
        dueDate: dueDate || (initial ? null : undefined),
        priority,
        expectedAmount: parseAmount(amount) ?? (initial ? null : undefined),
        suggestedAccountId: account?.id ?? (initial ? null : undefined),
        personId: person?.id ?? (initial ? null : undefined),
      };
      if (initial) await api(`/todos/${initial.id}`, { method: 'PATCH', body });
      else await api('/todos', { method: 'POST', body });
      qc.invalidateQueries({ queryKey: ['todos'] });
      qc.invalidateQueries({ queryKey: ['dashboard'] });
      toast(initial ? 'Saved.' : 'To-Do added.');
      onClose();
    } catch (e) {
      setError(e);
    } finally {
      setBusy(false);
    }
  };
  return (
    <Modal open side onClose={onClose} title={initial ? 'Edit To-Do' : 'New To-Do'} footer={<><button className="btn-secondary" onClick={onClose}>Cancel</button><button className="btn-primary" disabled={busy || !title.trim()} onClick={save}>{busy && <Spinner />} Save</button></>}>
      <div className="space-y-4">
        {error ? <ErrorBox error={error} /> : null}
        <Field label="Title"><input className="input" value={title} onChange={(e) => setTitle(e.target.value)} autoFocus /></Field>
        <Field label="Details" hint="Optional"><textarea className="input min-h-[70px]" value={description} onChange={(e) => setDescription(e.target.value)} /></Field>
        <div className="grid gap-4 sm:grid-cols-2">
          <Field label="Due" hint="Optional"><input className="input" type="date" value={dueDate} onChange={(e) => setDueDate(e.target.value)} /></Field>
          <Field label="Priority"><Segmented value={priority} onChange={setPriority} options={[{ value: 'LOW', label: 'Low' }, { value: 'MEDIUM', label: 'Medium' }, { value: 'HIGH', label: 'High' }]} /></Field>
        </div>
        <div className="grid gap-4 sm:grid-cols-2">
          <Field label="Expected amount" hint="A hint only: it never posts"><input className="input num" value={amount} onChange={(e) => setAmount(e.target.value)} placeholder="0.000" /></Field>
          <Field label="Person" hint="Optional"><PersonPicker value={person} onChange={setPerson} /></Field>
        </div>
        <Field label="Suggested account" hint={account ? shortAccount(account.name) : 'Optional'}><AccountPicker direction="expense" value={account} onChange={setAccount} /></Field>
      </div>
    </Modal>
  );
}
