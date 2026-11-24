import { keepPreviousData, useQuery, useQueryClient } from '@tanstack/react-query';
import { Plus, Search } from 'lucide-react';
import { useEffect, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { api } from '../api/client';
import { Avatar } from '../components/Layout';
import { Chip, TableSkeleton, EmptyState, ErrorBox, Field, Modal, PageHeader, Pager, Segmented, Spinner, Table, Tile, useToast } from '../components/ui';
import { useUrlState } from '../hooks/useUrlState';
import { useAuth } from '../lib/auth';
import type { Paged } from '../lib/domain';
import { D, fmt } from '../lib/money';

export interface PersonRow {
  id: string;
  type: 'LC_MEMBER' | 'OTHER';
  fullName: string;
  email: string | null;
  phone: string | null;
  isActive: boolean;
  openBalances?: { memberHeldFunds: string; advancesOutstanding: string; owedByLc: string };
}

export default function PeoplePage() {
  const nav = useNavigate();
  const { canEdit } = useAuth();
  const [u, setU] = useUrlState({ q: '', type: 'ALL', page: '1', new: '' });
  const [q, setQ] = useState(u.q);
  useEffect(() => {
    const t = setTimeout(() => q.trim() !== u.q && setU({ q: q.trim(), page: '1' }), 300);
    return () => clearTimeout(t);
  }, [q, u.q, setU]);
  const search = u.q;
  const type = u.type as 'ALL' | 'LC_MEMBER' | 'OTHER';
  const setType = (t: string) => setU({ type: t, page: '1' });
  const page = Number(u.page) || 1;
  const setPage = (p: number) => setU({ page: String(p) });
  const adding = u.new === '1' && canEdit;
  const setAdding = (v: boolean) => setU({ new: v ? '1' : '' });
  const list = useQuery({
    queryKey: ['people', 'list', search, type, page],
    queryFn: () => api<Paged<PersonRow>>('/people', { query: { q: search, type: type === 'ALL' ? undefined : type, page, pageSize: 30 } }),
    placeholderData: keepPreviousData,
  });
  return (
    <>
      <PageHeader
        eyebrow="Team and contacts"
        title="People"
        subtitle="LC members and everyone the LC pays or is paid by, with what is still open with each."
        actions={canEdit && <button className="btn-primary" onClick={() => setAdding(true)}><Plus className="h-4 w-4" /> Add a person</button>}
      />
      <Tile className="overflow-hidden">
        <div className="flex flex-wrap items-center gap-3 border-b-[1.5px] border-line/15 p-4">
          <div className="relative min-w-[220px] flex-1">
            <Search className="pointer-events-none absolute left-3.5 top-1/2 h-4 w-4 -translate-y-1/2 text-faint" />
            <input className="input pl-10" placeholder="Search a name, email or phone…" value={q} onChange={(e) => setQ(e.target.value)} />
          </div>
          <Segmented size="sm" value={type} onChange={setType} options={[{ value: 'ALL', label: 'Everyone' }, { value: 'LC_MEMBER', label: 'LC members' }, { value: 'OTHER', label: 'Others' }]} />
        </div>
        {list.isLoading ? (
          <TableSkeleton rows={10} cols={4} />
        ) : list.error ? (
          <div className="p-4"><ErrorBox error={list.error} /></div>
        ) : list.data!.items.length === 0 ? (
          <EmptyState title="Nobody found" />
        ) : (
          <>
            <Table head={<><th className="px-5 py-3">Name</th><th className="hidden px-3 py-3 md:table-cell">Type</th><th className="hidden px-3 py-3 lg:table-cell">Contact</th><th className="px-5 py-3">Open with the LC</th></>}>
              {list.data!.items.map((p) => {
                const b = p.openBalances;
                const open = b && [
                  D(b.memberHeldFunds).gt(0) && <Chip key="h" tone="gold">Holds {fmt(b.memberHeldFunds)}</Chip>,
                  D(b.advancesOutstanding).gt(0) && <Chip key="a" tone="sky">Given {fmt(b.advancesOutstanding)}</Chip>,
                  D(b.owedByLc).gt(0) && <Chip key="o" tone="expense">LC owes {fmt(b.owedByLc)}</Chip>,
                ].filter(Boolean);
                return (
                  <tr key={p.id} className="cursor-pointer hover:bg-sunken" onClick={() => nav(`/people/${p.id}`)}>
                    <td className="px-5 py-3">
                      <div className="flex items-center gap-3">
                        <Avatar name={p.fullName} size={32} />
                        <span className="font-bold">{p.fullName}</span>
                        {!p.isActive && <Chip>Inactive</Chip>}
                      </div>
                    </td>
                    <td className="hidden px-3 py-3 text-muted md:table-cell">{p.type === 'LC_MEMBER' ? 'LC member' : 'Other'}</td>
                    <td className="hidden px-3 py-3 text-sm text-muted lg:table-cell">{p.email ?? p.phone ?? '—'}</td>
                    <td className="px-5 py-3"><div className="flex flex-wrap gap-1.5">{open?.length ? open : <span className="text-sm text-faint">All settled</span>}</div></td>
                  </tr>
                );
              })}
            </Table>
            <Pager page={page} pageSize={30} total={list.data!.total} onPage={setPage} />
          </>
        )}
      </Tile>
      {adding && <PersonForm onClose={() => setAdding(false)} onSaved={(p) => nav(`/people/${p.id}`)} />}
    </>
  );
}

export function PersonForm({ initial, onClose, onSaved }: { initial?: PersonRow; onClose: () => void; onSaved?: (p: PersonRow) => void }) {
  const qc = useQueryClient();
  const toast = useToast();
  const [fullName, setFullName] = useState(initial?.fullName ?? '');
  const [type, setType] = useState<'LC_MEMBER' | 'OTHER'>(initial?.type ?? 'LC_MEMBER');
  const [email, setEmail] = useState(initial?.email ?? '');
  const [phone, setPhone] = useState(initial?.phone ?? '');
  const [active, setActive] = useState(initial?.isActive ?? true);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<unknown>(null);
  const save = async () => {
    if (fullName.trim().length < 2) return;
    setBusy(true);
    try {
      const body = { fullName: fullName.trim(), type, email: email.trim() || null, phone: phone.trim() || null, ...(initial ? { isActive: active } : {}) };
      const p = initial ? await api<PersonRow>(`/people/${initial.id}`, { method: 'PATCH', body }) : await api<PersonRow>('/people', { method: 'POST', body });
      qc.invalidateQueries({ queryKey: ['people'] });
      qc.invalidateQueries({ queryKey: ['person'] });
      toast(initial ? 'Saved.' : 'Person added.');
      onSaved?.(p);
      onClose();
    } catch (e) {
      setError(e);
    } finally {
      setBusy(false);
    }
  };
  return (
    <Modal open side onClose={onClose} title={initial ? 'Edit person' : 'Add a person'} footer={<><button className="btn-secondary" onClick={onClose}>Cancel</button><button className="btn-primary" disabled={busy || fullName.trim().length < 2} onClick={save}>{busy && <Spinner />} Save</button></>}>
      <div className="space-y-4">
        {error ? <ErrorBox error={error} /> : null}
        <Field label="Full name"><input className="input" value={fullName} onChange={(e) => setFullName(e.target.value)} autoFocus /></Field>
        <Field label="Type"><Segmented value={type} onChange={setType} options={[{ value: 'LC_MEMBER', label: 'LC member' }, { value: 'OTHER', label: 'Other (supplier, partner…)' }]} /></Field>
        <div className="grid gap-4 sm:grid-cols-2">
          <Field label="Email" hint="Optional"><input className="input" type="email" value={email} onChange={(e) => setEmail(e.target.value)} /></Field>
          <Field label="Phone" hint="Optional"><input className="input" value={phone} onChange={(e) => setPhone(e.target.value)} /></Field>
        </div>
        {initial && (
          <label className="flex items-center gap-2.5 text-sm font-bold">
            <input type="checkbox" className="h-4 w-4 accent-[rgb(var(--primary))]" checked={active} onChange={(e) => setActive(e.target.checked)} /> Active
          </label>
        )}
      </div>
    </Modal>
  );
}
