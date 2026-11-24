import { useQuery, useQueryClient } from '@tanstack/react-query';
import { Plus } from 'lucide-react';
import { useState } from 'react';
import { api, type PublicUser } from '../api/client';
import { Avatar } from '../components/Layout';
import { Chip, ErrorBox, Field, Modal, PageHeader, Segmented, Spinner, Table, Tile, useToast, PageSkeleton } from '../components/ui';
import { ROLE_LABEL, useAuth } from '../lib/auth';
import { fmtDay } from '../lib/dates';

type User = PublicUser & { createdAt: string };

/** V15: exactly three roles. VP Finance manages the accounts. */
export default function UsersPage() {
  const { user: me } = useAuth();
  const [editing, setEditing] = useState<User | 'new' | null>(null);
  const q = useQuery({ queryKey: ['users'], queryFn: () => api<User[]>('/users') });
  return (
    <>
      <PageHeader eyebrow="VP Finance" title="Users" subtitle="Who can sign in, and what they can do. Viewers only read; Finance Managers' Done and reversals wait for your approval." actions={<button className="btn-primary" onClick={() => setEditing('new')}><Plus className="h-4 w-4" /> Add a user</button>} />
      {q.isLoading ? (
        <PageSkeleton />
      ) : q.error ? (
        <ErrorBox error={q.error} />
      ) : (
        <Tile className="overflow-hidden">
          <Table head={<><th className="px-5 py-3">Name</th><th className="px-3 py-3">Email</th><th className="px-3 py-3">Role</th><th className="px-3 py-3">Since</th><th className="px-5 py-3" /></>}>
            {q.data!.map((u) => (
              <tr key={u.id} className={u.isActive ? '' : 'opacity-60'}>
                <td className="px-5 py-3"><div className="flex items-center gap-3"><Avatar name={u.fullName} size={32} /><span className="font-bold">{u.fullName}</span>{u.id === me?.id && <Chip tone="brand">You</Chip>}</div></td>
                <td className="px-3 py-3 text-muted">{u.email}</td>
                <td className="px-3 py-3"><Chip tone={u.role === 'VP_FINANCE' ? 'brand' : u.role === 'FINANCE_MANAGER' ? 'sky' : 'muted'}>{ROLE_LABEL[u.role]}</Chip>{!u.isActive && <Chip className="ml-1.5">Disabled</Chip>}</td>
                <td className="px-3 py-3 text-muted">{fmtDay(u.createdAt)}</td>
                <td className="px-5 py-3 text-right"><button className="btn-ghost px-2 py-1 text-xs" onClick={() => setEditing(u)}>Edit</button></td>
              </tr>
            ))}
          </Table>
        </Tile>
      )}
      {editing && <UserForm initial={editing === 'new' ? null : editing} isMe={editing !== 'new' && editing.id === me?.id} onClose={() => setEditing(null)} />}
    </>
  );
}

function UserForm({ initial, isMe, onClose }: { initial: User | null; isMe: boolean; onClose: () => void }) {
  const qc = useQueryClient();
  const toast = useToast();
  const [fullName, setFullName] = useState(initial?.fullName ?? '');
  const [email, setEmail] = useState(initial?.email ?? '');
  const [role, setRole] = useState<PublicUser['role']>(initial?.role ?? 'FINANCE_MANAGER');
  const [active, setActive] = useState(initial?.isActive ?? true);
  const [password, setPassword] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<unknown>(null);
  const ok = fullName.trim().length > 1 && (initial || (/\S+@\S+\.\S+/.test(email) && password.length >= 12));
  const save = async () => {
    setBusy(true);
    try {
      if (initial) await api(`/users/${initial.id}`, { method: 'PATCH', body: { fullName: fullName.trim(), ...(isMe ? {} : { role, isActive: active }) } });
      else await api('/users', { method: 'POST', body: { fullName: fullName.trim(), email: email.trim(), role, password } });
      qc.invalidateQueries({ queryKey: ['users'] });
      toast(initial ? 'Saved.' : 'User added. Give them their password in person.');
      onClose();
    } catch (e) {
      setError(e);
    } finally {
      setBusy(false);
    }
  };
  return (
    <Modal open side onClose={onClose} title={initial ? 'Edit user' : 'Add a user'} footer={<><button className="btn-secondary" onClick={onClose}>Cancel</button><button className="btn-primary" disabled={busy || !ok} onClick={save}>{busy && <Spinner />} Save</button></>}>
      <div className="space-y-4">
        {error ? <ErrorBox error={error} /> : null}
        <Field label="Full name"><input className="input" value={fullName} onChange={(e) => setFullName(e.target.value)} /></Field>
        {!initial && <Field label="Email"><input className="input" type="email" autoComplete="off" value={email} onChange={(e) => setEmail(e.target.value)} /></Field>}
        <Field label="Role" hint={isMe ? 'You cannot change your own role.' : undefined}>
          <Segmented value={role} onChange={(r) => !isMe && setRole(r)} options={[{ value: 'VP_FINANCE', label: 'VP Finance' }, { value: 'FINANCE_MANAGER', label: 'Finance Manager' }, { value: 'VIEWER', label: 'Viewer' }]} />
        </Field>
        {!initial && <Field label="First password" hint="At least 12 characters. Share it with them in person."><input className="input" type="password" autoComplete="new-password" value={password} onChange={(e) => setPassword(e.target.value)} /></Field>}
        {initial && !isMe && (
          <label className="flex items-center gap-2.5 text-sm font-bold"><input type="checkbox" className="h-4 w-4 accent-[rgb(var(--primary))]" checked={active} onChange={(e) => setActive(e.target.checked)} /> Can sign in</label>
        )}
      </div>
    </Modal>
  );
}
