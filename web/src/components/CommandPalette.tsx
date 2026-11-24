import { useQuery } from '@tanstack/react-query';
import { ArrowRight, CornerDownLeft, Gift, Globe2, Plus, ReceiptText, Search, UserPlus, Users, Wallet } from 'lucide-react';
import { useEffect, useMemo, useRef, useState, type ReactNode } from 'react';
import { useNavigate } from 'react-router-dom';
import { api } from '../api/client';
import { PAGES, prefetch } from '../app/routes';
import { useAuth } from '../lib/auth';
import { fmtDay } from '../lib/dates';
import { shortAccount, type Paged, type Transaction } from '../lib/domain';
import type { ParticipantItem } from '../lib/exchange';
import { fmt } from '../lib/money';
import { Kbd, clsx } from './ui';

interface Item {
  id: string;
  group: string;
  label: string;
  hint?: string;
  icon: ReactNode;
  to: string;
}

/** Ctrl+K / ⌘K: jump to any page, person, transaction or participant, or start an action. */
export default function CommandPalette({ open, onClose }: { open: boolean; onClose: () => void }) {
  const nav = useNavigate();
  const { isVp, canEdit } = useAuth();
  const [q, setQ] = useState('');
  const [term, setTerm] = useState('');
  const [active, setActive] = useState(0);
  const input = useRef<HTMLInputElement>(null);
  const list = useRef<HTMLDivElement>(null);

  useEffect(() => {
    if (open) {
      setQ('');
      setTerm('');
      setActive(0);
    }
  }, [open]);
  useEffect(() => {
    const t = setTimeout(() => setTerm(q.trim()), 200);
    return () => clearTimeout(t);
  }, [q]);

  const searching = term.length >= 2;
  const people = useQuery({
    queryKey: ['palette', 'people', term],
    queryFn: () => api<Paged<{ id: string; fullName: string; type: string }>>('/people', { query: { q: term, pageSize: 5 } }),
    enabled: open && searching,
  });
  const txs = useQuery({
    queryKey: ['palette', 'tx', term],
    queryFn: () => api<Paged<Transaction>>('/transactions', { query: { q: term, pageSize: 5 } }),
    enabled: open && searching,
  });
  const eps = useQuery({
    queryKey: ['palette', 'ep', term],
    queryFn: () => api<Paged<ParticipantItem>>('/exchange/participants', { query: { search: term, pageSize: 5 } }),
    enabled: open && searching,
  });

  const items = useMemo<Item[]>(() => {
    const t = term.toLowerCase();
    const match = (s: string) => !t || s.toLowerCase().includes(t);
    const actions: Item[] = canEdit
      ? [
          { id: 'a-tx', group: 'Actions', label: 'New transaction', hint: 'N', icon: <Plus />, to: '/transactions?new=1' },
          { id: 'a-give', group: 'Actions', label: 'Give money to a member', icon: <Gift />, to: '/treasury?op=advance' },
          { id: 'a-handover', group: 'Actions', label: 'Member hands over money', icon: <Wallet />, to: '/treasury?op=handover' },
          { id: 'a-transfer', group: 'Actions', label: 'Transfer between UIB and Attijari', icon: <Wallet />, to: '/treasury?op=transfer' },
          { id: 'a-person', group: 'Actions', label: 'Add a person', icon: <UserPlus />, to: '/people?new=1' },
        ].filter((a) => match(a.label))
      : [];
    const pages: Item[] = PAGES.filter((p) => p.nav && (!p.vpOnly || isVp) && (match(p.title) || match(p.nav.keywords ?? ''))).map((p) => {
      const Icon = p.nav!.icon;
      return { id: `p-${p.path}`, group: 'Pages', label: p.title, hint: p.nav!.shortcut, icon: <Icon />, to: p.path };
    });
    const found: Item[] = searching
      ? [
          ...(people.data?.items ?? []).map((p) => ({ id: `pe-${p.id}`, group: 'People', label: p.fullName, hint: p.type === 'LC_MEMBER' ? 'LC member' : 'Contact', icon: <Users />, to: `/people/${p.id}` })),
          ...(txs.data?.items ?? []).map((x) => ({
            id: `tx-${x.id}`,
            group: 'Transactions',
            label: x.description || shortAccount(x.account.name),
            hint: `${fmtDay(x.date)} · ${fmt(x.amount)} TND`,
            icon: <ReceiptText />,
            to: `/transactions/${x.id}`,
          })),
          ...(eps.data?.items ?? []).map((p) => ({ id: `ep-${p.id}`, group: 'Participants', label: p.fullName, hint: `#${p.applicationId}`, icon: <Globe2 />, to: `/operations/participants/${p.id}` })),
        ]
      : [];
    return [...actions, ...pages, ...found];
  }, [term, searching, people.data, txs.data, eps.data, isVp, canEdit]);

  useEffect(() => setActive(0), [term]);
  useEffect(() => {
    list.current?.querySelector(`[data-index="${active}"]`)?.scrollIntoView({ block: 'nearest' });
  }, [active]);

  if (!open) return null;
  const go = (i: Item) => {
    onClose();
    nav(i.to);
  };
  const onKey = (e: React.KeyboardEvent) => {
    if (e.key === 'ArrowDown') {
      e.preventDefault();
      setActive((a) => Math.min(items.length - 1, a + 1));
    } else if (e.key === 'ArrowUp') {
      e.preventDefault();
      setActive((a) => Math.max(0, a - 1));
    } else if (e.key === 'Enter' && items[active]) {
      e.preventDefault();
      go(items[active]);
    } else if (e.key === 'Escape') onClose();
  };
  const loading = searching && (people.isFetching || txs.isFetching || eps.isFetching);

  let lastGroup = '';
  return (
    <div className="fixed inset-0 z-[70] flex items-start justify-center bg-ink/40 px-4 pt-[12vh] backdrop-blur-[2px]" onMouseDown={(e) => e.target === e.currentTarget && onClose()}>
      <div role="dialog" aria-modal aria-label="Search and commands" className="tile w-full max-w-xl overflow-hidden shadow-tile-lg animate-rise">
        <div className="flex items-center gap-3 border-b-[1.5px] border-line/15 px-4">
          <Search className="h-5 w-5 shrink-0 text-faint" />
          <input
            ref={input}
            autoFocus
            className="h-14 flex-1 bg-transparent text-base outline-none placeholder:text-faint"
            placeholder="Search pages, people, transactions, participants…"
            value={q}
            onChange={(e) => setQ(e.target.value)}
            onKeyDown={onKey}
            role="combobox"
            aria-expanded
            aria-controls="palette-list"
          />
          {loading && <span className="text-xs text-muted">Searching…</span>}
          <Kbd>Esc</Kbd>
        </div>
        <div ref={list} id="palette-list" role="listbox" className="max-h-[56vh] overflow-y-auto py-2">
          {items.length === 0 && <div className="px-5 py-8 text-center text-sm text-muted">{searching ? 'Nothing found.' : 'Type to search.'}</div>}
          {items.map((it, i) => {
            const header = it.group !== lastGroup ? it.group : null;
            lastGroup = it.group;
            return (
              <div key={it.id}>
                {header && <div className="eyebrow px-5 pb-1 pt-3 text-[10px]">{header}</div>}
                <button
                  data-index={i}
                  role="option"
                  aria-selected={i === active}
                  onMouseMove={() => setActive(i)}
                  onMouseEnter={() => prefetch(it.to)}
                  onClick={() => go(it)}
                  className={clsx('mx-2 flex w-[calc(100%-16px)] items-center gap-3 rounded-xl px-3 py-2.5 text-left [&>svg]:h-4 [&>svg]:w-4', i === active ? 'bg-sunken' : '')}
                >
                  <span className={clsx('flex h-8 w-8 shrink-0 items-center justify-center rounded-lg border-[1.5px] [&>svg]:h-4 [&>svg]:w-4', i === active ? 'border-line bg-card text-brand' : 'border-line/15 text-muted')}>{it.icon}</span>
                  <span className="min-w-0 flex-1">
                    <span className="block truncate text-sm font-bold">{it.label}</span>
                  </span>
                  {it.hint && <span className="shrink-0 text-xs text-muted">{it.hint}</span>}
                  {i === active && <CornerDownLeft className="h-4 w-4 shrink-0 text-faint" />}
                </button>
              </div>
            );
          })}
        </div>
        <div className="flex items-center gap-4 border-t-[1.5px] border-line/15 bg-sunken/50 px-4 py-2.5 text-xs text-muted">
          <span className="flex items-center gap-1"><Kbd>↑</Kbd><Kbd>↓</Kbd> move</span>
          <span className="flex items-center gap-1"><Kbd>↵</Kbd> open</span>
          <span className="ml-auto flex items-center gap-1">
            <ArrowRight className="h-3 w-3" /> <Kbd>?</Kbd> all shortcuts
          </span>
        </div>
      </div>
    </div>
  );
}
