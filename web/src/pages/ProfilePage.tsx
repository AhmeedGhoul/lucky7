import { useQuery, useQueryClient } from '@tanstack/react-query';
import { LogOut, Moon, Sparkles, Sun } from 'lucide-react';
import { Link } from 'react-router-dom';
import { api, API_BASE } from '../api/client';
import { Avatar } from '../components/Layout';
import { Chip, Notice, PageHeader, SectionTitle, Tile, errorText, useConfirm, useToast } from '../components/ui';
import { ROLE_LABEL, useAuth } from '../lib/auth';
import { fmtTime } from '../lib/dates';
import { useTheme } from '../lib/theme';

interface Conflict {
  id: string;
  status: 'OPEN' | 'RESOLVED';
  entityType: string;
  label: string | null;
  owner: { fullName: string } | null;
  changedBy: { fullName: string } | null;
  createdAt: string;
  canKeepServer: boolean;
  canApplyMine: boolean;
}

export default function ProfilePage() {
  const { user, signOut, isVp } = useAuth();
  const { dark, toggle } = useTheme();
  const qc = useQueryClient();
  const toast = useToast();
  const confirm = useConfirm();
  const health = useQuery({ queryKey: ['health'], queryFn: () => api<{ status: string; database: string }>('/health') });
  const conflicts = useQuery({ queryKey: ['conflicts'], queryFn: () => api<Conflict[] | { items: Conflict[] }>('/sync-conflicts') });
  const list = Array.isArray(conflicts.data) ? conflicts.data : (conflicts.data?.items ?? []);
  const open = list.filter((c) => c.status === 'OPEN');
  const resolve = async (c: Conflict, decision: string) => {
    const { ok } = await confirm({ title: 'Decide this conflict?', body: decision === 'KEEP_SERVER' ? 'The version on the server stays.' : "The phone's change will be applied by its owner's phone.", confirm: 'Decide' });
    if (!ok) return;
    try {
      await api(`/sync-conflicts/${c.id}/resolve`, { method: 'POST', body: { resolution: decision } });
      toast('Decided.');
      qc.invalidateQueries({ queryKey: ['conflicts'] });
    } catch (e) {
      toast(errorText(e), 'error');
    }
  };
  if (!user) return null;
  return (
    <>
      <PageHeader eyebrow="Your account" title="Profile" />
      <div className="grid gap-5 lg:grid-cols-[1fr_1fr]">
        <Tile className="overflow-hidden">
          <div className="relative border-b-[1.5px] border-line bg-gradient-to-br from-hero to-hero-2 p-6 text-white">
            <div className="halftone absolute inset-0" />
            <div className="relative flex items-center gap-4">
              <Avatar name={user.fullName} size={64} />
              <div>
                <div className="text-2xl font-black">{user.fullName}</div>
                <div className="text-white/80">{user.email}</div>
              </div>
            </div>
          </div>
          <div className="space-y-4 p-6">
            <div className="flex justify-between"><span className="font-bold text-muted">Role</span><Chip tone="brand">{ROLE_LABEL[user.role]}</Chip></div>
            <div className="flex justify-between"><span className="font-bold text-muted">Server</span><span className="text-sm">{health.data ? <Chip tone="ok">Live</Chip> : health.error ? <Chip tone="expense">Can't reach it</Chip> : '…'}</span></div>
            <div className="truncate text-xs text-faint">{API_BASE}</div>
            <div className="flex flex-wrap gap-2 pt-2">
              <button className="btn-secondary" onClick={toggle}>{dark ? <Sun className="h-4 w-4" /> : <Moon className="h-4 w-4" />} {dark ? 'Light' : 'Dark'} board</button>
              <Link to="/credits" className="btn-secondary">
                <Sparkles className="h-4 w-4 text-brand" /> Credits
              </Link>
              <button className="btn-secondary text-expense" onClick={signOut}><LogOut className="h-4 w-4" /> Sign out</button>
            </div>
          </div>
        </Tile>
        <Tile className="p-6">
          <SectionTitle>Offline conflicts from the phones</SectionTitle>
          <p className="-mt-2 mb-4 text-sm text-muted">When a change made offline on a phone met someone else's change. {isVp ? 'You decide for everyone.' : 'You see your own.'}</p>
          {open.length === 0 ? (
            <Notice tone="ok" title="No conflict waiting" />
          ) : (
            <ul className="space-y-3">
              {open.map((c) => (
                <li key={c.id} className="rounded-xl border-[1.5px] border-line/20 p-3">
                  <div className="font-bold">{c.label ?? c.entityType}</div>
                  <div className="text-xs text-muted">
                    {c.owner?.fullName}'s phone{c.changedBy && ` · changed meanwhile by ${c.changedBy.fullName}`} · {fmtTime(c.createdAt)}
                  </div>
                  {(c.canKeepServer || c.canApplyMine) && (
                    <div className="mt-2 flex flex-wrap gap-2">
                      {c.canKeepServer && <button className="btn-secondary px-3 py-1.5 text-xs" onClick={() => resolve(c, 'KEEP_SERVER')}>Keep the server's version</button>}
                      {c.canApplyMine && <button className="btn-secondary px-3 py-1.5 text-xs" onClick={() => resolve(c, 'APPLY_MINE')}>Apply the phone's change</button>}
                    </div>
                  )}
                </li>
              ))}
            </ul>
          )}
        </Tile>
      </div>
    </>
  );
}
