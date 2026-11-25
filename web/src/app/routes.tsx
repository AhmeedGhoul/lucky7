import {
  ArrowLeftRight,
  CheckSquare,
  FileSpreadsheet,
  Globe2,
  Home,
  Landmark,
  PieChart,
  ReceiptText,
  ShieldCheck,
  Sparkles,
  Target,
  UserCog,
  Users,
  Wallet,
  type LucideIcon,
} from 'lucide-react';
import { lazy, type ComponentType, type LazyExoticComponent } from 'react';

/**
 * Every page of the site in one place: the router, the sidebar, page titles, breadcrumbs,
 * the command palette (Ctrl+K) and page preloading all read this list.
 */
type Loader = () => Promise<{ default: ComponentType }>;

interface PageDef {
  path: string;
  title: string;
  load: Loader;
  /** Shown in the sidebar and the palette. */
  nav?: { group: NavGroup; icon: LucideIcon; end?: boolean; keywords?: string; shortcut?: string };
  /** Breadcrumb parent (a path of this list). */
  parent?: string;
  vpOnly?: boolean;
}

export type NavGroup = 'Board' | 'Exchange' | 'Team' | 'Reports';
export const NAV_GROUPS: { name: NavGroup; color: string }[] = [
  { name: 'Board', color: 'bg-brand' },
  { name: 'Exchange', color: 'bg-gold' },
  { name: 'Team', color: 'bg-mint' },
  { name: 'Reports', color: 'bg-sky' },
];

const page = (load: Loader) => load;

export const PAGES: PageDef[] = [
  { path: '/', title: 'Home', load: page(() => import('../pages/DashboardPage')), nav: { group: 'Board', icon: Home, end: true, keywords: 'dashboard overview', shortcut: 'G H' } },
  { path: '/transactions', title: 'Transactions', load: page(() => import('../pages/TransactionsPage')), nav: { group: 'Board', icon: ReceiptText, keywords: 'income expense book', shortcut: 'G T' } },
  { path: '/transactions/:id', title: 'Transaction', load: page(() => import('../pages/TransactionDetailPage')), parent: '/transactions' },
  { path: '/treasury', title: 'Treasury', load: page(() => import('../pages/TreasuryPage')), nav: { group: 'Board', icon: Wallet, keywords: 'bank uib attijari petty cash transfer deposit withdrawal handover give', shortcut: 'G R' } },
  { path: '/approvals', title: 'Approvals', load: page(() => import('../pages/ApprovalsPage')), nav: { group: 'Board', icon: ShieldCheck, keywords: 'approve reject waiting', shortcut: 'G A' } },
  { path: '/operations', title: 'Operations', load: page(() => import('../pages/OperationsPage')), nav: { group: 'Exchange', icon: Globe2, keywords: 'exchange ogx icx gis participants', shortcut: 'G O' } },
  { path: '/operations/accepted', title: 'Accepted forecast', load: page(() => import('../pages/AcceptedPage')), parent: '/operations' },
  { path: '/operations/participants/:id', title: 'Participant', load: page(() => import('../pages/ParticipantPage')), parent: '/operations' },
  { path: '/national-committee', title: 'National Committee', load: page(() => import('../pages/NationalCommitteePage')), nav: { group: 'Exchange', icon: Landmark, keywords: 'nc dm royalty' } },
  { path: '/national-committee/:month', title: 'Month', load: page(() => import('../pages/NcMonthPage')), parent: '/national-committee' },
  { path: '/people', title: 'People', load: page(() => import('../pages/PeoplePage')), nav: { group: 'Team', icon: Users, keywords: 'members contacts suppliers', shortcut: 'G P' } },
  { path: '/people/:id', title: 'Person', load: page(() => import('../pages/PersonPage')), parent: '/people' },
  { path: '/planner', title: 'To-Dos', load: page(() => import('../pages/TodosPage')), nav: { group: 'Team', icon: CheckSquare, end: true, keywords: 'todo reminders tasks' } },
  { path: '/planner/budget', title: 'Budget', load: page(() => import('../pages/BudgetPage')), nav: { group: 'Team', icon: Target, keywords: 'semester plan' } },
  { path: '/reports/pnl', title: 'P&L', load: page(() => import('../pages/PnlPage')), nav: { group: 'Reports', icon: ArrowLeftRight, keywords: 'profit loss result' } },
  { path: '/reports/statistics', title: 'Statistics', load: page(() => import('../pages/StatisticsPage')), nav: { group: 'Reports', icon: PieChart, keywords: 'charts months' } },
  { path: '/export', title: 'Export', load: page(() => import('../pages/ExportPage')), nav: { group: 'Reports', icon: FileSpreadsheet, keywords: 'excel xlsx download' } },
  { path: '/users', title: 'Users', load: page(() => import('../pages/UsersPage')), nav: { group: 'Reports', icon: UserCog, keywords: 'accounts roles' }, vpOnly: true },
  { path: '/profile', title: 'Profile', load: page(() => import('../pages/ProfilePage')) },
  { path: '/credits', title: 'Credits', load: page(() => import('../pages/CreditsPage')), nav: { group: 'Reports', icon: Sparkles, keywords: 'team thanks about department finance' } },
];

// One lazy component per page, created once.
const components = new Map<string, LazyExoticComponent<ComponentType>>();
export function pageComponent(p: PageDef) {
  let c = components.get(p.path);
  if (!c) components.set(p.path, (c = lazy(p.load)));
  return c;
}

/** Starts downloading a page's code (on hover or focus of a link): the click then feels instant. */
const prefetched = new Set<string>();
export function prefetch(path: string) {
  const p = matchPage(path);
  if (!p || prefetched.has(p.path)) return;
  prefetched.add(p.path);
  void p.load();
}

/** The page a URL belongs to ("/people/abc" → the Person page). */
export function matchPage(pathname: string): PageDef | undefined {
  const clean = pathname.split('?')[0].replace(/\/$/, '') || '/';
  return PAGES.find((p) => {
    const a = p.path.split('/');
    const b = clean.split('/');
    return a.length === b.length && a.every((seg, i) => seg.startsWith(':') || seg === b[i]);
  });
}

/** Home › Operations › Participant. */
export function breadcrumbs(pathname: string): { title: string; path: string }[] {
  const out: { title: string; path: string }[] = [];
  let p = matchPage(pathname);
  let path = pathname;
  while (p) {
    out.unshift({ title: p.title, path });
    if (!p.parent) break;
    path = p.parent;
    p = matchPage(p.parent);
  }
  return out;
}
