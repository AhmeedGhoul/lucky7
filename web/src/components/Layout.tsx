import { useQuery } from '@tanstack/react-query';
import {
  ArrowLeftRight,
  Bell,
  CheckSquare,
  ChevronDown,
  FileSpreadsheet,
  Globe2,
  Home,
  Landmark,
  LogOut,
  Menu,
  Moon,
  PieChart,
  ReceiptText,
  ShieldCheck,
  Sun,
  Target,
  UserCog,
  Users,
  Wallet,
  X,
} from 'lucide-react';
import { useEffect, useRef, useState, type ReactNode } from 'react';
import { Link, NavLink, Outlet, useLocation, useNavigate } from 'react-router-dom';
import { api } from '../api/client';
import { ROLE_LABEL, useAuth } from '../lib/auth';
import { useTheme } from '../lib/theme';
import { BoardEdge, Logo, clsx } from './ui';

interface NavItem {
  to: string;
  label: string;
  icon: ReactNode;
  badge?: number;
  vpOnly?: boolean;
  end?: boolean;
}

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
  const { user, isVp, signOut } = useAuth();
  const [open, setOpen] = useState(false);
  const loc = useLocation();
  useEffect(() => setOpen(false), [loc.pathname]);

  const pending = useQuery({
    queryKey: ['approvals', 'count'],
    queryFn: () => api<{ pending: number }>('/approvals/pending-count'),
    refetchInterval: 60_000,
  });

  const groups: { title: string; color: string; items: NavItem[] }[] = [
    {
      title: 'Board',
      color: 'bg-brand',
      items: [
        { to: '/', label: 'Home', icon: <Home />, end: true },
        { to: '/transactions', label: 'Transactions', icon: <ReceiptText /> },
        { to: '/treasury', label: 'Treasury', icon: <Wallet /> },
        { to: '/approvals', label: 'Approvals', icon: <ShieldCheck />, badge: pending.data?.pending },
      ],
    },
    {
      title: 'Exchange',
      color: 'bg-gold',
      items: [
        { to: '/operations', label: 'Operations', icon: <Globe2 /> },
        { to: '/national-committee', label: 'National Committee', icon: <Landmark /> },
      ],
    },
    {
      title: 'Team',
      color: 'bg-mint',
      items: [
        { to: '/people', label: 'People', icon: <Users /> },
        { to: '/planner', label: 'To-Dos', icon: <CheckSquare />, end: true },
        { to: '/planner/budget', label: 'Budget', icon: <Target /> },
      ],
    },
    {
      title: 'Reports',
      color: 'bg-sky',
      items: [
        { to: '/reports/pnl', label: 'P&L', icon: <ArrowLeftRight /> },
        { to: '/reports/statistics', label: 'Statistics', icon: <PieChart /> },
        { to: '/export', label: 'Export', icon: <FileSpreadsheet /> },
        { to: '/users', label: 'Users', icon: <UserCog />, vpOnly: true },
      ],
    },
  ];

  const nav = (
    <nav className="flex flex-1 flex-col gap-5 overflow-y-auto px-3 pb-4">
      {groups.map((g) => (
        <div key={g.title}>
          <div className="mb-1.5 flex items-center gap-2 px-3">
            <span className={clsx('h-2.5 w-5 rounded-sm border border-line', g.color)} />
            <span className="eyebrow text-[10px]">{g.title}</span>
          </div>
          <div className="flex flex-col gap-0.5">
            {g.items
              .filter((i) => !i.vpOnly || isVp)
              .map((i) => (
                <NavLink
                  key={i.to}
                  to={i.to}
                  end={i.end}
                  className={({ isActive }) =>
                    clsx(
                      'group flex items-center gap-3 rounded-xl border-[1.5px] px-3 py-2 text-[15px] font-bold transition [&_svg]:h-[18px] [&_svg]:w-[18px]',
                      isActive ? 'border-line bg-card text-ink shadow-tile-sm' : 'border-transparent text-muted hover:bg-card/60 hover:text-ink',
                    )
                  }
                >
                  {({ isActive }) => (
                    <>
                      <span className={clsx(isActive ? 'text-brand' : 'text-faint group-hover:text-ink')}>{i.icon}</span>
                      <span className="flex-1">{i.label}</span>
                      {!!i.badge && <span className="rounded-full border border-line bg-brand px-2 text-xs font-black text-white">{i.badge}</span>}
                    </>
                  )}
                </NavLink>
              ))}
          </div>
        </div>
      ))}
    </nav>
  );

  const sidebar = (
    <div className="flex h-full w-[264px] flex-col border-r-[1.5px] border-line bg-sunken">
      <Link to="/" className="flex items-center gap-3 px-5 py-5">
        <Logo size={42} />
        <div>
          <div className="text-xl font-black leading-none tracking-tight">Lucky7</div>
          <div className="mt-1 text-[11px] font-bold uppercase tracking-[0.18em] text-muted">LC Finance</div>
        </div>
      </Link>
      {nav}
      <div className="border-t-[1.5px] border-line/15 p-3">
        <Link to="/profile" className="flex items-center gap-3 rounded-xl px-3 py-2 hover:bg-card">
          <Avatar name={user?.fullName ?? '?'} />
          <div className="min-w-0 flex-1">
            <div className="truncate text-sm font-black">{user?.fullName}</div>
            <div className="truncate text-xs text-muted">{user && ROLE_LABEL[user.role]}</div>
          </div>
        </Link>
      </div>
    </div>
  );

  return (
    <div className="flex h-full">
      <BoardEdge vertical className="hidden lg:flex" />
      <aside className="hidden shrink-0 lg:block">{sidebar}</aside>
      {open && (
        <div className="fixed inset-0 z-40 bg-ink/40 lg:hidden" onClick={() => setOpen(false)}>
          <div className="h-full w-fit animate-rise" onClick={(e) => e.stopPropagation()}>
            {sidebar}
          </div>
        </div>
      )}
      <div className="flex min-w-0 flex-1 flex-col">
        <header className="sticky top-0 z-30 flex items-center gap-3 border-b-[1.5px] border-line/15 bg-paper/85 px-4 py-3 backdrop-blur md:px-8">
          <button className="rounded-lg p-2 hover:bg-sunken lg:hidden" onClick={() => setOpen(true)} aria-label="Menu">
            {open ? <X /> : <Menu />}
          </button>
          <Link to="/" className="flex items-center gap-2 lg:hidden">
            <Logo size={32} />
            <span className="font-black">Lucky7</span>
          </Link>
          <div className="flex-1" />
          <ThemeButton />
          <Notifications />
          <UserMenu onSignOut={signOut} />
        </header>
        <main className="flex-1 overflow-y-auto">
          <div className="mx-auto w-full max-w-[1400px] px-4 py-6 md:px-8 md:py-8">
            <Outlet />
          </div>
        </main>
      </div>
    </div>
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

function UserMenu({ onSignOut }: { onSignOut: () => void }) {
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
          <button className="flex w-full items-center gap-2 px-4 py-2.5 text-left text-sm font-bold text-expense hover:bg-sunken" onClick={onSignOut}>
            <LogOut className="h-4 w-4" /> Sign out
          </button>
        </div>
      )}
    </div>
  );
}
