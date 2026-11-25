import { useQuery } from '@tanstack/react-query';
import { Bell, ChevronDown, ChevronRight, Keyboard, LogOut, Menu, Moon, PanelLeftClose, PanelLeftOpen, Search, Sparkles, Sun } from 'lucide-react';
import { useEffect, useRef, useState, type ReactNode } from 'react';
import { Link, NavLink, Outlet, useLocation, useNavigate } from 'react-router-dom';
import { api } from '../api/client';
import { NAV_GROUPS, PAGES, breadcrumbs, matchPage, prefetch } from '../app/routes';
import { ROLE_LABEL, useAuth } from '../lib/auth';
import { useTheme } from '../lib/theme';
import CommandPalette from './CommandPalette';
import { BoardEdge, Kbd, Logo, Modal, clsx } from './ui';

interface Notification {
  id: string;
  kind: string;
  severity: 'info' | 'warning' | 'urgent' | string;
  title: string;
  body: string;
  target?: { screen?: string; month?: string; id?: string };
}

const SCREEN_ROUTES: Record<string, (t: Notification['target']) => string> = {
  nationalCommittee: (t) => (t?.month ? `/national-committee/${t.month}` : '/national-committee'),
  approvals: () => '/approvals',
  todos: () => '/planner',
  todo: () => '/planner',
  treasury: () => '/treasury',
  operations: () => '/operations',
  participant: (t) => (t?.id ? `/operations/participants/${t.id}` : '/operations'),
  people: () => '/people',
  transactions: () => '/transactions',
  budget: () => '/planner/budget',
  conflicts: () => '/profile',
};

export default function Layout() {
  const { user, isVp, canEdit, signOut } = useAuth();
  const [mobileOpen, setMobileOpen] = useState(false);
  const [collapsed, setCollapsed] = useState(() => readPref('lucky7.sidebar') === 'collapsed');
  const [palette, setPalette] = useState(false);
  const [help, setHelp] = useState(false);
  const loc = useLocation();
  const navigate = useNavigate();
  const mainRef = useRef<HTMLElement>(null);
  useEffect(() => setMobileOpen(false), [loc.pathname]);
  // A new page starts at the top, and the tab title says where you are.
  useEffect(() => {
    mainRef.current?.scrollTo({ top: 0 });
    const page = matchPage(loc.pathname);
    // Pages about one record (":id") set their own title with its name.
    if (!page?.path.includes(':')) document.title = page ? `${page.title} · Lucky7` : 'Lucky7';
  }, [loc.pathname]);
  const toggleCollapsed = () =>
    setCollapsed((c) => {
      writePref('lucky7.sidebar', c ? 'open' : 'collapsed');
      return !c;
    });

  // Keyboard: ⌘K / Ctrl+K search, N new transaction, G then a letter to jump, [ sidebar, ? help.
  useEffect(() => {
    let pendingG = 0;
    const onKey = (e: KeyboardEvent) => {
      if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === 'k') {
        e.preventDefault();
        setPalette((p) => !p);
        return;
      }
      const t = e.target as HTMLElement;
      if (e.metaKey || e.ctrlKey || e.altKey || t.closest('input,textarea,select,[contenteditable=true],[role=dialog]')) return;
      const k = e.key.toLowerCase();
      if (Date.now() - pendingG < 900) {
        pendingG = 0;
        const target = PAGES.find((p) => p.nav?.shortcut === `G ${k.toUpperCase()}`);
        if (target) {
          e.preventDefault();
          navigate(target.path);
        }
        return;
      }
      if (k === 'g') pendingG = Date.now();
      else if (k === '/') {
        e.preventDefault();
        setPalette(true);
      } else if (e.key === '?') setHelp(true);
      else if (k === '[') toggleCollapsed();
      else if (k === 'n' && canEdit) navigate('/transactions?new=1');
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [canEdit, navigate]);

  const pending = useQuery({
    queryKey: ['approvals', 'count'],
    queryFn: () => api<{ pending: number }>('/approvals/pending-count'),
    refetchInterval: 60_000,
  });
  const badges: Record<string, number | undefined> = { '/approvals': pending.data?.pending };

  const sidebar = (narrow: boolean) => (
    <div className={clsx('flex h-full flex-col border-r-[1.5px] border-line bg-sunken transition-[width] duration-200', narrow ? 'w-[76px]' : 'w-[260px]')}>
      <div className={clsx('flex items-center gap-3 py-5', narrow ? 'justify-center px-2' : 'px-5')}>
        <Link to="/" className="flex items-center gap-3" title="Lucky7 · Home">
          <Logo size={40} />
          {!narrow && (
            <div>
              <div className="text-xl font-black leading-none tracking-tight">Lucky7</div>
              <div className="mt-1 text-[11px] font-bold uppercase tracking-[0.18em] text-muted">LC Finance</div>
            </div>
          )}
        </Link>
      </div>
      <nav aria-label="Main" className={clsx('flex flex-1 flex-col gap-4 overflow-y-auto pb-4', narrow ? 'px-2' : 'px-3')}>
        {NAV_GROUPS.map((g) => (
          <div key={g.name}>
            {narrow ? (
              <div className={clsx('mx-auto mb-1.5 h-1.5 w-8 rounded-sm border border-line', g.color)} aria-hidden />
            ) : (
              <div className="mb-1.5 flex items-center gap-2 px-3">
                <span className={clsx('h-2.5 w-5 rounded-sm border border-line', g.color)} />
                <span className="eyebrow text-[10px]">{g.name}</span>
              </div>
            )}
            <div className="flex flex-col gap-0.5">
              {PAGES.filter((p) => p.nav?.group === g.name && (!p.vpOnly || isVp)).map((p) => {
                const Icon = p.nav!.icon;
                const badge = badges[p.path];
                return (
                  <NavLink
                    key={p.path}
                    to={p.path}
                    end={p.nav!.end}
                    title={narrow ? p.title : undefined}
                    onMouseEnter={() => prefetch(p.path)}
                    onFocus={() => prefetch(p.path)}
                    className={({ isActive }) =>
                      clsx(
                        'group relative flex items-center gap-3 rounded-xl border-[1.5px] py-2 text-[15px] font-bold transition',
                        narrow ? 'justify-center px-0' : 'px-3',
                        isActive ? 'border-line bg-card text-ink shadow-tile-sm' : 'border-transparent text-muted hover:bg-card/60 hover:text-ink',
                      )
                    }
                  >
                    {({ isActive }) => (
                      <>
                        <Icon className={clsx('h-[18px] w-[18px] shrink-0', isActive ? 'text-brand' : 'text-faint group-hover:text-ink')} />
                        {!narrow && <span className="flex-1 truncate">{p.title}</span>}
                        {!!badge && (
                          <span className={clsx('rounded-full border border-line bg-brand text-xs font-black text-white', narrow ? 'absolute -right-1 -top-1 px-1.5' : 'px-2')}>{badge}</span>
                        )}
                      </>
                    )}
                  </NavLink>
                );
              })}
            </div>
          </div>
        ))}
      </nav>
      <div className="border-t-[1.5px] border-line/15 p-2">
        <button onClick={toggleCollapsed} className={clsx('mb-1 hidden w-full items-center gap-3 rounded-xl px-3 py-2 text-sm font-bold text-muted hover:bg-card hover:text-ink lg:flex', narrow && 'justify-center px-0')} title="Collapse or expand ( [ )">
          {narrow ? <PanelLeftOpen className="h-[18px] w-[18px]" /> : <PanelLeftClose className="h-[18px] w-[18px]" />}
          {!narrow && 'Collapse'}
        </button>
        <Link to="/profile" className={clsx('flex items-center gap-3 rounded-xl py-2 hover:bg-card', narrow ? 'justify-center' : 'px-3')} title={narrow ? user?.fullName : undefined}>
          <Avatar name={user?.fullName ?? '?'} />
          {!narrow && (
            <div className="min-w-0 flex-1">
              <div className="truncate text-sm font-black">{user?.fullName}</div>
              <div className="truncate text-xs text-muted">{user && ROLE_LABEL[user.role]}</div>
            </div>
          )}
        </Link>
      </div>
    </div>
  );

  const crumbs = breadcrumbs(loc.pathname);
  return (
    <div className="flex h-full">
      <a href="#main" className="sr-only focus:not-sr-only focus:fixed focus:left-3 focus:top-3 focus:z-[80] focus:rounded-lg focus:bg-card focus:px-3 focus:py-2 focus:font-bold">
        Skip to content
      </a>
      <BoardEdge vertical className="hidden lg:flex" />
      <aside className="hidden shrink-0 lg:block">{sidebar(collapsed)}</aside>
      {mobileOpen && (
        <div className="fixed inset-0 z-40 bg-ink/40 lg:hidden" onClick={() => setMobileOpen(false)}>
          <div className="h-full w-fit animate-slide" onClick={(e) => e.stopPropagation()}>
            {sidebar(false)}
          </div>
        </div>
      )}
      <div className="flex min-w-0 flex-1 flex-col">
        <header className="sticky top-0 z-30 flex items-center gap-2 border-b-[1.5px] border-line/15 bg-paper/85 px-3 py-2.5 backdrop-blur md:gap-3 md:px-6">
          <button className="rounded-lg p-2 hover:bg-sunken lg:hidden" onClick={() => setMobileOpen(true)} aria-label="Menu">
            <Menu />
          </button>
          <nav aria-label="Breadcrumb" className="hidden min-w-0 items-center gap-1.5 text-sm md:flex">
            {crumbs.map((c, i) => (
              <span key={c.path} className="flex min-w-0 items-center gap-1.5">
                {i > 0 && <ChevronRight className="h-3.5 w-3.5 shrink-0 text-faint" />}
                {i < crumbs.length - 1 ? (
                  <Link to={c.path} className="truncate font-bold text-muted hover:text-ink">
                    {c.title}
                  </Link>
                ) : (
                  <span className="truncate font-black">{c.title}</span>
                )}
              </span>
            ))}
          </nav>
          <Link to="/" className="flex items-center gap-2 md:hidden">
            <Logo size={30} />
          </Link>
          <div className="flex-1" />
          <button
            onClick={() => setPalette(true)}
            className="flex h-10 items-center gap-2 rounded-xl border-[1.5px] border-line/20 bg-card px-3 text-sm text-faint transition hover:border-line/50 hover:text-ink md:w-72"
            aria-label="Search (Ctrl+K)"
          >
            <Search className="h-4 w-4" />
            <span className="hidden flex-1 text-left md:block">Search or jump to…</span>
            <span className="hidden gap-1 md:flex">
              <Kbd>{isMac ? '⌘' : 'Ctrl'}</Kbd>
              <Kbd>K</Kbd>
            </span>
          </button>
          <ThemeButton />
          <Notifications />
          <UserMenu onSignOut={signOut} onHelp={() => setHelp(true)} />
        </header>
        <main id="main" ref={mainRef} className="flex-1 overflow-y-auto" tabIndex={-1}>
          <div className="mx-auto w-full max-w-[1440px] px-4 py-6 md:px-8 md:py-8">
            <Outlet />
          </div>
        </main>
      </div>
      <CommandPalette open={palette} onClose={() => setPalette(false)} />
      <ShortcutsHelp open={help} onClose={() => setHelp(false)} />
    </div>
  );
}

const isMac = typeof navigator !== 'undefined' && /Mac|iPhone|iPad/.test(navigator.platform);

function readPref(key: string): string | null {
  try {
    return localStorage.getItem(key);
  } catch {
    return null;
  }
}
function writePref(key: string, value: string) {
  try {
    localStorage.setItem(key, value);
  } catch {
    /* no storage: the choice lasts for this visit */
  }
}

function ShortcutsHelp({ open, onClose }: { open: boolean; onClose: () => void }) {
  const rows: [ReactNode, string][] = [
    [<><Kbd>{isMac ? '⌘' : 'Ctrl'}</Kbd><Kbd>K</Kbd></>, 'Search and jump anywhere'],
    [<Kbd>/</Kbd>, 'Search'],
    [<Kbd>N</Kbd>, 'New transaction'],
    [<Kbd>[</Kbd>, 'Collapse or expand the sidebar'],
    [<Kbd>Esc</Kbd>, 'Close a panel or dialog'],
    ...PAGES.filter((p) => p.nav?.shortcut).map((p): [ReactNode, string] => [
      <>{p.nav!.shortcut!.split(' ').map((k) => <Kbd key={k}>{k}</Kbd>)}</>,
      `Go to ${p.title}`,
    ]),
  ];
  return (
    <Modal open={open} onClose={onClose} title="Keyboard shortcuts">
      <div className="divide-y divide-line/10">
        {rows.map(([keys, label], i) => (
          <div key={i} className="flex items-center justify-between py-2.5 text-sm">
            <span>{label}</span>
            <span className="flex gap-1">{keys}</span>
          </div>
        ))}
      </div>
    </Modal>
  );
}

export function Avatar({ name, size = 36 }: { name: string; size?: number }) {
  const initials = name
    .split(/\s+/)
    .filter(Boolean)
    .slice(0, 2)
    .map((p) => p[0]?.toUpperCase())
    .join('');
  const hues = ['bg-brand', 'bg-gold', 'bg-mint', 'bg-sky', 'bg-primary'];
  const hue = hues[[...name].reduce((s, c) => s + c.charCodeAt(0), 0) % hues.length];
  return (
    <span
      className={clsx('inline-flex shrink-0 items-center justify-center rounded-full border-[1.5px] border-line font-black text-[#16130F]', hue)}
      style={{ width: size, height: size, fontSize: size * 0.38 }}
      aria-hidden
    >
      {initials}
    </span>
  );
}

function ThemeButton() {
  const { dark, toggle } = useTheme();
  return (
    <button className="rounded-xl border-[1.5px] border-transparent p-2 text-muted hover:border-line/20 hover:bg-card hover:text-ink" onClick={toggle} aria-label="Switch theme">
      {dark ? <Sun className="h-5 w-5" /> : <Moon className="h-5 w-5" />}
    </button>
  );
}

function useOutside(ref: React.RefObject<HTMLElement | null>, close: () => void) {
  useEffect(() => {
    const h = (e: MouseEvent) => ref.current && !ref.current.contains(e.target as Node) && close();
    document.addEventListener('mousedown', h);
    return () => document.removeEventListener('mousedown', h);
  }, [ref, close]);
}

function Notifications() {
  const [open, setOpen] = useState(false);
  const ref = useRef<HTMLDivElement>(null);
  const nav = useNavigate();
  useOutside(ref, () => setOpen(false));
  const q = useQuery({
    queryKey: ['notifications'],
    queryFn: () => api<{ items: Notification[]; count: number; urgent: number }>('/notifications'),
    refetchInterval: 120_000,
  });
  const n = q.data?.count ?? 0;
  return (
    <div className="relative" ref={ref}>
      <button className="relative rounded-xl border-[1.5px] border-transparent p-2 text-muted hover:border-line/20 hover:bg-card hover:text-ink" onClick={() => setOpen((o) => !o)} aria-label="Notifications">
        <Bell className="h-5 w-5" />
        {n > 0 && <span className="absolute -right-0.5 -top-0.5 min-w-[18px] rounded-full border border-line bg-brand px-1 text-center text-[11px] font-black leading-[16px] text-white">{n}</span>}
      </button>
      {open && (
        <div className="tile absolute right-0 top-12 z-40 w-[380px] max-w-[90vw] overflow-hidden shadow-tile-lg animate-rise">
          <div className="border-b-[1.5px] border-line/15 px-4 py-3 font-black">Notifications</div>
          <div className="max-h-[420px] overflow-y-auto">
            {(q.data?.items ?? []).length === 0 && <div className="px-4 py-8 text-center text-sm text-muted">Nothing needs you right now.</div>}
            {q.data?.items.map((i) => (
              <button
                key={i.id}
                className="flex w-full gap-3 border-b border-line/10 px-4 py-3 text-left hover:bg-sunken"
                onClick={() => {
                  setOpen(false);
                  const to = i.target?.screen ? SCREEN_ROUTES[i.target.screen]?.(i.target) : undefined;
                  if (to) nav(to);
                }}
              >
                <span className={clsx('mt-1.5 h-2.5 w-2.5 shrink-0 rounded-full border border-line', i.severity === 'alert' ? 'bg-brand' : i.severity === 'warning' ? 'bg-gold' : 'bg-sky')} />
                <span>
                  <span className="block text-sm font-bold">{i.title}</span>
                  <span className="block text-sm text-muted">{i.body}</span>
                </span>
              </button>
            ))}
          </div>
        </div>
      )}
    </div>
  );
}

function UserMenu({ onSignOut, onHelp }: { onSignOut: () => void; onHelp: () => void }) {
  const { user } = useAuth();
  const [open, setOpen] = useState(false);
  const ref = useRef<HTMLDivElement>(null);
  useOutside(ref, () => setOpen(false));
  if (!user) return null;
  return (
    <div className="relative" ref={ref}>
      <button className="flex items-center gap-2 rounded-xl border-[1.5px] border-transparent py-1 pl-1 pr-2 hover:border-line/20 hover:bg-card" onClick={() => setOpen((o) => !o)}>
        <Avatar name={user.fullName} size={32} />
        <span className="hidden text-sm font-bold md:block">{user.fullName.split(' ')[0]}</span>
        <ChevronDown className="h-4 w-4 text-muted" />
      </button>
      {open && (
        <div className="tile absolute right-0 top-12 z-40 w-64 overflow-hidden shadow-tile-lg animate-rise">
          <div className="border-b-[1.5px] border-line/15 px-4 py-3">
            <div className="font-black">{user.fullName}</div>
            <div className="text-sm text-muted">{user.email}</div>
            <div className="mt-1 text-xs font-bold text-brand">{ROLE_LABEL[user.role]}</div>
          </div>
          <Link to="/profile" className="block px-4 py-2.5 text-sm font-bold hover:bg-sunken" onClick={() => setOpen(false)}>
            Profile and settings
          </Link>
          <button className="flex w-full items-center gap-2 px-4 py-2.5 text-left text-sm font-bold hover:bg-sunken" onClick={() => (setOpen(false), onHelp())}>
            <Keyboard className="h-4 w-4" /> Keyboard shortcuts
          </button>
          <Link to="/credits" className="flex items-center gap-2 px-4 py-2.5 text-sm font-bold hover:bg-sunken" onClick={() => setOpen(false)}>
            <Sparkles className="h-4 w-4" /> Credits
          </Link>
          <button className="flex w-full items-center gap-2 px-4 py-2.5 text-left text-sm font-bold text-expense hover:bg-sunken" onClick={onSignOut}>
            <LogOut className="h-4 w-4" /> Sign out
          </button>
        </div>
      )}
    </div>
  );
}
