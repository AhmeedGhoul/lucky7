import { useQuery } from '@tanstack/react-query';
import { Search, X } from 'lucide-react';
import { useEffect, useMemo, useRef, useState } from 'react';
import { api } from '../api/client';
import { postable, shortAccount, type AccountNode, type Paged, type PersonRef } from '../lib/domain';
import { clsx } from './ui';

export function useAccounts(direction?: 'income' | 'expense') {
  return useQuery({
    queryKey: ['accounts', direction ?? 'all'],
    queryFn: () => api<{ items: AccountNode[] }>('/chart-of-accounts', { query: { direction } }),
    staleTime: 10 * 60_000,
    select: (d) => postable(d.items),
  });
}

/** Account search: type to filter, grouped by section. */
export function AccountPicker({ direction, value, onChange, invalid }: { direction: 'income' | 'expense'; value: { id: string; name: string } | null; onChange: (a: AccountNode | null) => void; invalid?: boolean }) {
  const q = useAccounts(direction);
  const [text, setText] = useState('');
  const [open, setOpen] = useState(false);
  const ref = useRef<HTMLDivElement>(null);
  useClickOutside(ref, () => setOpen(false));
  const list = useMemo(() => {
    const t = text.trim().toLowerCase();
    return (q.data ?? []).filter((a) => !t || a.name.toLowerCase().includes(t));
  }, [q.data, text]);
  const groups = useMemo(() => {
    const m = new Map<string, typeof list>();
    for (const a of list) m.set(a.group, [...(m.get(a.group) ?? []), a]);
    return [...m.entries()];
  }, [list]);

  return (
    <div className="relative" ref={ref}>
      <div className={clsx('input flex cursor-text items-center gap-2', invalid && 'border-expense')} onClick={() => setOpen(true)}>
        <Search className="h-4 w-4 shrink-0 text-faint" />
        {value && !open ? (
          <span className="flex-1 truncate font-bold">{shortAccount(value.name)}</span>
        ) : (
          <input
            className="min-w-0 flex-1 bg-transparent outline-none"
            placeholder={value ? shortAccount(value.name) : 'Search accounts…'}
            value={text}
            autoFocus={open}
            onChange={(e) => {
              setText(e.target.value);
              setOpen(true);
            }}
            onFocus={() => setOpen(true)}
          />
        )}
        {value && (
          <button type="button" className="text-faint hover:text-ink" onClick={(e) => (e.stopPropagation(), onChange(null))} aria-label="Clear">
            <X className="h-4 w-4" />
          </button>
        )}
      </div>
      {open && (
        <div className="tile absolute z-50 mt-1.5 max-h-80 w-full overflow-y-auto py-1 shadow-tile-lg">
          {groups.length === 0 && <div className="px-4 py-3 text-sm text-muted">No account matches.</div>}
          {groups.map(([g, items]) => (
            <div key={g}>
              <div className="eyebrow px-4 pb-1 pt-2.5 text-[10px]">{g}</div>
              {items.map((a) => (
                <button
                  type="button"
                  key={a.id}
                  className={clsx('flex w-full items-center justify-between gap-2 px-4 py-2 text-left text-sm hover:bg-sunken', value?.id === a.id && 'font-black text-brand')}
                  onClick={() => {
                    onChange(a);
                    setText('');
                    setOpen(false);
                  }}
                >
                  <span>{shortAccount(a.name)}</span>
                  {a.isRefund && <span className="chip border-warn/40 text-warn">Refund</span>}
                </button>
              ))}
            </div>
          ))}
        </div>
      )}
    </div>
  );
}

/** Person search against /people (server-side search). */
export function PersonPicker({ value, onChange, membersOnly, placeholder = 'Search people…', invalid, allowCreate }: { value: PersonRef | null; onChange: (p: PersonRef | null) => void; membersOnly?: boolean; placeholder?: string; invalid?: boolean; allowCreate?: boolean }) {
  const [text, setText] = useState('');
  const [debounced, setDebounced] = useState('');
  const [open, setOpen] = useState(false);
  const ref = useRef<HTMLDivElement>(null);
  useClickOutside(ref, () => setOpen(false));
  useEffect(() => {
    const t = setTimeout(() => setDebounced(text.trim()), 250);
    return () => clearTimeout(t);
  }, [text]);
  const q = useQuery({
    queryKey: ['people', 'pick', debounced, membersOnly],
    queryFn: () => api<Paged<PersonRef & { type: 'LC_MEMBER' | 'OTHER' }>>('/people', { query: { q: debounced, type: membersOnly ? 'LC_MEMBER' : undefined, isActive: true, pageSize: 30 } }),
    enabled: open,
  });
  const create = async () => {
    const name = text.trim();
    if (!name) return;
    const p = await api<PersonRef>('/people', { method: 'POST', body: { fullName: name, type: membersOnly ? 'LC_MEMBER' : 'OTHER' } });
    onChange(p);
    setText('');
    setOpen(false);
  };
  return (
    <div className="relative" ref={ref}>
      <div className={clsx('input flex cursor-text items-center gap-2', invalid && 'border-expense')} onClick={() => setOpen(true)}>
        <Search className="h-4 w-4 shrink-0 text-faint" />
        {value && !open ? (
          <span className="flex-1 truncate font-bold">{value.fullName}</span>
        ) : (
          <input
            className="min-w-0 flex-1 bg-transparent outline-none"
            placeholder={value?.fullName ?? placeholder}
            value={text}
            onChange={(e) => {
              setText(e.target.value);
              setOpen(true);
            }}
            onFocus={() => setOpen(true)}
          />
        )}
        {value && (
          <button type="button" className="text-faint hover:text-ink" onClick={(e) => (e.stopPropagation(), onChange(null))} aria-label="Clear">
            <X className="h-4 w-4" />
          </button>
        )}
      </div>
      {open && (
        <div className="tile absolute z-50 mt-1.5 max-h-72 w-full overflow-y-auto py-1 shadow-tile-lg">
          {q.isLoading && <div className="px-4 py-3 text-sm text-muted">Searching…</div>}
          {q.data?.items.map((p) => (
            <button
              type="button"
              key={p.id}
              className="flex w-full items-center justify-between gap-2 px-4 py-2 text-left text-sm hover:bg-sunken"
              onClick={() => {
                onChange(p);
                setText('');
                setOpen(false);
              }}
            >
              <span className="font-bold">{p.fullName}</span>
              <span className="text-xs text-muted">{p.type === 'LC_MEMBER' ? 'LC member' : 'Other'}</span>
            </button>
          ))}
          {q.data && q.data.items.length === 0 && <div className="px-4 py-3 text-sm text-muted">Nobody found.</div>}
          {allowCreate && text.trim().length > 1 && (
            <button type="button" className="w-full border-t border-line/10 px-4 py-2.5 text-left text-sm font-bold text-primary hover:bg-sunken" onClick={create}>
              + Add “{text.trim()}” {membersOnly ? 'as an LC member' : ''}
            </button>
          )}
        </div>
      )}
    </div>
  );
}

export function useClickOutside(ref: React.RefObject<HTMLElement | null>, close: () => void) {
  useEffect(() => {
    const h = (e: MouseEvent) => ref.current && !ref.current.contains(e.target as Node) && close();
    document.addEventListener('mousedown', h);
    return () => document.removeEventListener('mousedown', h);
  }, [ref, close]);
}
