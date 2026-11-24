import clsx from 'clsx';
import { AlertTriangle, CheckCircle2, Info, Loader2, X } from 'lucide-react';
import {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useRef,
  useState,
  type ReactNode,
} from 'react';
import { ApiError } from '../api/client';
import { fmt } from '../lib/money';

export { clsx };

/* ── Board pieces ─────────────────────────────────────────────────────────── */

/** Property-colour strips, like the edge of a game board. */
export function BoardEdge({ className, vertical = false }: { className?: string; vertical?: boolean }) {
  const colors = ['bg-brand', 'bg-gold', 'bg-mint', 'bg-sky', 'bg-primary', 'bg-ok', 'bg-gold', 'bg-brand'];
  return (
    <div
      aria-hidden
      className={clsx(
        'flex overflow-hidden border-line',
        vertical ? 'h-full w-3 flex-col border-x-[1.5px]' : 'h-3 w-full border-y-[1.5px]',
        className,
      )}
    >
      {colors.map((c, i) => (
        <div key={i} className={clsx('flex-1', c, i > 0 && (vertical ? 'border-t-[1.5px] border-line' : 'border-l-[1.5px] border-line'))} />
      ))}
    </div>
  );
}

const PIPS: Record<number, [number, number][]> = {
  1: [[50, 50]],
  2: [[28, 28], [72, 72]],
  3: [[25, 25], [50, 50], [75, 75]],
  4: [[28, 28], [72, 28], [28, 72], [72, 72]],
  5: [[26, 26], [74, 26], [50, 50], [26, 74], [74, 74]],
  6: [[28, 24], [72, 24], [28, 50], [72, 50], [28, 76], [72, 76]],
};

export function Die({ face, size = 28, red = false, className }: { face: number; size?: number; red?: boolean; className?: string }) {
  return (
    <svg width={size} height={size} viewBox="0 0 100 100" aria-hidden className={className}>
      <rect x="4" y="4" width="92" height="92" rx="20" fill={red ? '#E31B23' : '#FFFDF8'} stroke="#16130F" strokeWidth="6" />
      {PIPS[face].map(([x, y], i) => (
        <circle key={i} cx={x} cy={y} r="8.5" fill={red ? '#FFFDF8' : '#E31B23'} />
      ))}
    </svg>
  );
}

/** Two dice tumbling: the loading animation. */
export function DiceLoader({ label = 'Loading…' }: { label?: string }) {
  return (
    <div className="flex flex-col items-center justify-center gap-3 py-16 text-muted" role="status">
      <div className="flex gap-2">
        <Die face={5} red className="animate-roll" />
        <Die face={2} className="animate-roll [animation-delay:-.4s]" />
      </div>
      <span className="text-sm font-bold">{label}</span>
    </div>
  );
}

export function Logo({ size = 44, className }: { size?: number; className?: string }) {
  return (
    <img
      src="/logo.png"
      alt="Lucky7"
      width={size}
      height={size}
      className={clsx('rounded-[22%] border-2 border-line bg-white shadow-tile-sm', className)}
    />
  );
}

/* ── Layout ───────────────────────────────────────────────────────────────── */

export function Tile({ children, className, as: As = 'div', ...rest }: { children: ReactNode; className?: string; as?: 'div' | 'section' } & React.HTMLAttributes<HTMLDivElement>) {
  return (
    <As className={clsx('tile', className)} {...rest}>
      {children}
    </As>
  );
}

export function PageHeader({ title, eyebrow, subtitle, actions }: { title: ReactNode; eyebrow?: ReactNode; subtitle?: ReactNode; actions?: ReactNode }) {
  return (
    <div className="mb-6 flex flex-wrap items-end justify-between gap-4 animate-rise">
      <div className="min-w-0">
        {eyebrow && <div className="eyebrow mb-1">{eyebrow}</div>}
        <h1 className="text-3xl font-black tracking-tight md:text-[34px]">{title}</h1>
        {subtitle && <p className="mt-1 max-w-2xl text-muted">{subtitle}</p>}
      </div>
      {actions && <div className="flex flex-wrap items-center gap-2">{actions}</div>}
    </div>
  );
}

export function SectionTitle({ children, action }: { children: ReactNode; action?: ReactNode }) {
  return (
    <div className="mb-3 flex items-center justify-between gap-3">
      <h2 className="text-lg font-black">{children}</h2>
      {action}
    </div>
  );
}

export function Stat({ label, value, hint, tone, icon }: { label: ReactNode; value: ReactNode; hint?: ReactNode; tone?: 'income' | 'expense' | 'brand'; icon?: ReactNode }) {
  return (
    <div className="min-w-0">
      <div className="flex items-center gap-1.5 text-sm font-bold text-muted">
        {icon}
        {label}
      </div>
      <div
        className={clsx(
          'num mt-1 truncate text-2xl font-black tracking-tight',
          tone === 'income' && 'text-income',
          tone === 'expense' && 'text-expense',
          tone === 'brand' && 'text-brand',
        )}
      >
        {value}
      </div>
      {hint && <div className="mt-0.5 text-xs text-muted">{hint}</div>}
    </div>
  );
}

/* ── Money ────────────────────────────────────────────────────────────────── */

export function Money({ value, sign, tone, className, unit = true }: { value: string | null | undefined; sign?: boolean; tone?: 'auto' | 'income' | 'expense'; className?: string; unit?: boolean }) {
  const neg = value?.trim().startsWith('-');
  const color =
    tone === 'income' ? 'text-income' : tone === 'expense' ? 'text-expense' : tone === 'auto' ? (neg ? 'text-expense' : 'text-income') : undefined;
  return (
    <span className={clsx('num whitespace-nowrap', color, className)}>
      {value == null ? '—' : fmt(value, { sign })}
      {unit && value != null && <span className="ml-1 text-[0.75em] font-bold opacity-60">TND</span>}
    </span>
  );
}

/* ── Chips ────────────────────────────────────────────────────────────────── */

const STATUS: Record<string, { label: string; cls: string }> = {
  DRAFT: { label: 'Draft', cls: 'border-line/30 bg-sunken text-muted' },
  PENDING: { label: 'Pending', cls: 'border-warn/40 bg-warn/10 text-warn' },
  DONE: { label: 'Done', cls: 'border-ok/40 bg-ok/10 text-ok' },
  VOIDED: { label: 'Reversed', cls: 'border-expense/40 bg-expense/10 text-expense' },
  REVERSED: { label: 'Reversed', cls: 'border-expense/40 bg-expense/10 text-expense' },
  APPROVED: { label: 'Approved', cls: 'border-ok/40 bg-ok/10 text-ok' },
  REJECTED: { label: 'Rejected', cls: 'border-expense/40 bg-expense/10 text-expense' },
  CANCELLED: { label: 'Cancelled', cls: 'border-line/30 bg-sunken text-muted' },
  OPEN: { label: 'Open', cls: 'border-sky/50 bg-sky/10 text-sky' },
  PAID: { label: 'Paid', cls: 'border-ok/40 bg-ok/10 text-ok' },
  PARTIAL: { label: 'Partly paid', cls: 'border-warn/40 bg-warn/10 text-warn' },
  UNPAID: { label: 'Unpaid', cls: 'border-expense/40 bg-expense/10 text-expense' },
  TO_BE_SET: { label: 'To be set', cls: 'border-line/30 bg-sunken text-muted' },
};

export function StatusChip({ status, label }: { status: string; label?: string }) {
  const s = STATUS[status] ?? { label: status.replace(/_/g, ' ').toLowerCase(), cls: 'border-line/30 bg-sunken text-muted' };
  return <span className={clsx('chip', s.cls)}>{label ?? s.label}</span>;
}

export function Chip({ children, tone = 'muted', className }: { children: ReactNode; tone?: 'muted' | 'brand' | 'ok' | 'warn' | 'expense' | 'sky' | 'gold'; className?: string }) {
  const t = {
    muted: 'border-line/25 bg-sunken text-muted',
    brand: 'border-brand/40 bg-brand/10 text-brand',
    ok: 'border-ok/40 bg-ok/10 text-ok',
    warn: 'border-warn/40 bg-warn/10 text-warn',
    expense: 'border-expense/40 bg-expense/10 text-expense',
    sky: 'border-sky/50 bg-sky/10 text-sky',
    gold: 'border-gold/60 bg-gold/15 text-warn',
  }[tone];
  return <span className={clsx('chip', t, className)}>{children}</span>;
}

/* ── States ───────────────────────────────────────────────────────────────── */

export function EmptyState({ icon, title, body, action }: { icon?: ReactNode; title: ReactNode; body?: ReactNode; action?: ReactNode }) {
  return (
    <div className="flex flex-col items-center px-6 py-14 text-center">
      <div className="mb-3 flex gap-1.5 opacity-80">{icon ?? (<><Die face={1} red /><Die face={6} /></>)}</div>
      <div className="text-lg font-black">{title}</div>
      {body && <p className="mt-1 max-w-md text-sm text-muted">{body}</p>}
      {action && <div className="mt-4">{action}</div>}
    </div>
  );
}

export function errorText(e: unknown): string {
  if (e instanceof ApiError) return e.readable;
  if (e instanceof Error) return e.message;
  return 'Something went wrong.';
}

export function ErrorBox({ error, onRetry }: { error: unknown; onRetry?: () => void }) {
  return (
    <div className="flex items-start gap-3 rounded-tile border-[1.5px] border-expense/40 bg-expense/5 p-4 text-sm" role="alert">
      <AlertTriangle className="mt-0.5 h-5 w-5 shrink-0 text-expense" />
      <div className="flex-1">
        <div className="font-bold text-expense">{errorText(error)}</div>
        {onRetry && (
          <button className="btn-ghost -ml-3 mt-1" onClick={onRetry}>
            Try again
          </button>
        )}
      </div>
    </div>
  );
}

export function Notice({ tone = 'info', title, children }: { tone?: 'info' | 'warn' | 'ok' | 'error'; title?: ReactNode; children?: ReactNode }) {
  const Icon = tone === 'ok' ? CheckCircle2 : tone === 'info' ? Info : AlertTriangle;
  const cls = {
    info: 'border-sky/40 bg-sky/5 text-sky',
    warn: 'border-warn/40 bg-warn/5 text-warn',
    ok: 'border-ok/40 bg-ok/5 text-ok',
    error: 'border-expense/40 bg-expense/5 text-expense',
  }[tone];
  return (
    <div className={clsx('flex gap-3 rounded-tile border-[1.5px] p-4 text-sm', cls)}>
      <Icon className="mt-0.5 h-5 w-5 shrink-0" />
      <div className="text-ink">
        {title && <div className="font-bold">{title}</div>}
        {children && <div className={clsx(title && 'mt-0.5', 'text-muted')}>{children}</div>}
      </div>
    </div>
  );
}

export function Spinner({ className }: { className?: string }) {
  return <Loader2 className={clsx('h-4 w-4 animate-spin', className)} />;
}

/* ── Segmented control ────────────────────────────────────────────────────── */

export function Segmented<T extends string>({ value, onChange, options, size = 'md' }: { value: T; onChange: (v: T) => void; options: { value: T; label: ReactNode }[]; size?: 'sm' | 'md' }) {
  return (
    <div className="inline-flex flex-wrap rounded-xl border-[1.5px] border-line/25 bg-sunken p-1" role="tablist">
      {options.map((o) => (
        <button
          key={o.value}
          role="tab"
          aria-selected={o.value === value}
          onClick={() => onChange(o.value)}
          className={clsx(
            'rounded-lg font-bold transition',
            size === 'sm' ? 'px-2.5 py-1 text-xs' : 'px-3.5 py-1.5 text-sm',
            o.value === value ? 'border-[1.5px] border-line bg-card text-ink shadow-tile-sm' : 'border-[1.5px] border-transparent text-muted hover:text-ink',
          )}
        >
          {o.label}
        </button>
      ))}
    </div>
  );
}

/* ── Form fields ──────────────────────────────────────────────────────────── */

export function Field({ label, hint, error, children, className }: { label: ReactNode; hint?: ReactNode; error?: ReactNode; children: ReactNode; className?: string }) {
  return (
    <label className={clsx('block', className)}>
      <span className="label">{label}</span>
      {children}
      {error ? <span className="mt-1 block text-xs font-bold text-expense">{error}</span> : hint ? <span className="mt-1 block text-xs text-muted">{hint}</span> : null}
    </label>
  );
}

/* ── Dialogs ──────────────────────────────────────────────────────────────── */

export function Modal({ open, onClose, title, children, footer, wide, side, subtitle }: { open: boolean; onClose: () => void; title: ReactNode; children: ReactNode; footer?: ReactNode; wide?: boolean; side?: boolean; subtitle?: ReactNode }) {
  const ref = useRef<HTMLDivElement>(null);
  useEffect(() => {
    if (!open) return;
    const onKey = (e: KeyboardEvent) => e.key === 'Escape' && onClose();
    window.addEventListener('keydown', onKey);
    const prev = document.activeElement as HTMLElement | null;
    ref.current?.querySelector<HTMLElement>('[autofocus],input:not([type=hidden]),select,textarea')?.focus();
    document.body.style.overflow = 'hidden';
    return () => {
      window.removeEventListener('keydown', onKey);
      document.body.style.overflow = '';
      prev?.focus?.();
    };
  }, [open, onClose]);
  if (!open) return null;
  // Side panel: big forms slide in from the right and keep the page visible behind them.
  if (side)
    return (
      <div className="fixed inset-0 z-50 flex justify-end bg-ink/30 backdrop-blur-[1px]" onMouseDown={(e) => e.target === e.currentTarget && onClose()}>
        <div ref={ref} role="dialog" aria-modal aria-label={typeof title === 'string' ? title : undefined} className={clsx('flex h-full w-full flex-col border-l-[1.5px] border-line bg-card shadow-tile-lg animate-slide', wide ? 'sm:max-w-2xl' : 'sm:max-w-xl')}>
          <div className="flex items-start justify-between gap-3 border-b-[1.5px] border-line/15 px-6 py-4">
            <div className="min-w-0">
              <h2 className="truncate text-xl font-black">{title}</h2>
              {subtitle && <div className="mt-0.5 text-sm text-muted">{subtitle}</div>}
            </div>
            <button className="rounded-lg p-1.5 text-muted hover:bg-sunken hover:text-ink" onClick={onClose} aria-label="Close (Esc)">
              <X className="h-5 w-5" />
            </button>
          </div>
          <div className="flex-1 overflow-y-auto px-6 py-5">{children}</div>
          {footer && <div className="flex flex-wrap justify-end gap-2 border-t-[1.5px] border-line/15 bg-sunken/40 px-6 py-4">{footer}</div>}
        </div>
      </div>
    );
  return (
    <div className="fixed inset-0 z-50 flex items-end justify-center bg-ink/40 p-0 backdrop-blur-[2px] sm:items-center sm:p-6" onMouseDown={(e) => e.target === e.currentTarget && onClose()}>
      <div ref={ref} role="dialog" aria-modal className={clsx('tile flex max-h-[92vh] w-full flex-col animate-rise shadow-tile-lg', wide ? 'sm:max-w-3xl' : 'sm:max-w-lg')}>
        <div className="flex items-center justify-between gap-3 border-b-[1.5px] border-line/15 px-6 py-4">
          <h2 className="text-xl font-black">{title}</h2>
          <button className="rounded-lg p-1.5 text-muted hover:bg-sunken hover:text-ink" onClick={onClose} aria-label="Close (Esc)">
            <X className="h-5 w-5" />
          </button>
        </div>
        <div className="overflow-y-auto px-6 py-5">{children}</div>
        {footer && <div className="flex flex-wrap justify-end gap-2 border-t-[1.5px] border-line/15 px-6 py-4">{footer}</div>}
      </div>
    </div>
  );
}

/* ── Skeletons (loading without layout jumps) ─────────────────────────────── */

export function Skeleton({ className }: { className?: string }) {
  return <div className={clsx('animate-pulse rounded-lg bg-line/10', className)} />;
}

export function TableSkeleton({ rows = 8, cols = 5 }: { rows?: number; cols?: number }) {
  return (
    <div className="divide-y divide-line/10" aria-busy="true" aria-label="Loading">
      {Array.from({ length: rows }).map((_, r) => (
        <div key={r} className="flex items-center gap-4 px-5 py-4">
          {Array.from({ length: cols }).map((_, c) => (
            <Skeleton key={c} className={clsx('h-4', c === 1 ? 'flex-[2]' : 'flex-1', c === cols - 1 && 'max-w-[90px]')} />
          ))}
        </div>
      ))}
    </div>
  );
}

export function PageSkeleton() {
  return (
    <div aria-busy="true" aria-label="Loading">
      <Skeleton className="mb-2 h-3 w-28" />
      <Skeleton className="mb-8 h-9 w-72" />
      <div className="mb-5 grid gap-4 sm:grid-cols-3">
        {[0, 1, 2].map((i) => (
          <div key={i} className="tile p-5">
            <Skeleton className="mb-3 h-3 w-24" />
            <Skeleton className="h-7 w-36" />
          </div>
        ))}
      </div>
      <div className="tile overflow-hidden">
        <TableSkeleton rows={6} />
      </div>
    </div>
  );
}

/** Keyboard key, as shown in hints ("⌘ K"). */
export function Kbd({ children }: { children: ReactNode }) {
  return <kbd className="inline-flex min-w-[22px] items-center justify-center rounded-md border border-line/30 bg-card px-1.5 py-0.5 font-sans text-[11px] font-bold text-muted shadow-[0_1px_0_0_rgb(var(--line)/0.3)]">{children}</kbd>;
}

interface ConfirmOptions {
  title: string;
  body?: ReactNode;
  confirm?: string;
  danger?: boolean;
  /** Ask for a reason (required). */
  reason?: string;
}

type ConfirmFn = (o: ConfirmOptions) => Promise<{ ok: boolean; reason: string }>;
const ConfirmCtx = createContext<ConfirmFn>(async () => ({ ok: false, reason: '' }));
export const useConfirm = () => useContext(ConfirmCtx);

type ToastFn = (message: string, tone?: 'ok' | 'error' | 'info') => void;
const ToastCtx = createContext<ToastFn>(() => {});
export const useToast = () => useContext(ToastCtx);

export function FeedbackProvider({ children }: { children: ReactNode }) {
  const [state, setState] = useState<(ConfirmOptions & { resolve: (r: { ok: boolean; reason: string }) => void }) | null>(null);
  const [reason, setReason] = useState('');
  const [toasts, setToasts] = useState<{ id: number; message: string; tone: 'ok' | 'error' | 'info' }[]>([]);

  const confirm = useCallback<ConfirmFn>(
    (o) =>
      new Promise((resolve) => {
        setReason('');
        setState({ ...o, resolve });
      }),
    [],
  );
  const toast = useCallback<ToastFn>((message, tone = 'ok') => {
    const id = Date.now() + Math.random();
    setToasts((t) => [...t, { id, message, tone }]);
    setTimeout(() => setToasts((t) => t.filter((x) => x.id !== id)), 4200);
  }, []);

  const close = (ok: boolean) => {
    state?.resolve({ ok, reason: reason.trim() });
    setState(null);
  };
  const needsReason = !!state?.reason;

  return (
    <ConfirmCtx.Provider value={confirm}>
      <ToastCtx.Provider value={toast}>
        {children}
        <Modal
          open={!!state}
          onClose={() => close(false)}
          title={state?.title ?? ''}
          footer={
            <>
              <button className="btn-secondary" onClick={() => close(false)}>
                Cancel
              </button>
              <button className={state?.danger ? 'btn-danger' : 'btn-primary'} disabled={needsReason && reason.trim().length < 3} onClick={() => close(true)}>
                {state?.confirm ?? 'Confirm'}
              </button>
            </>
          }
        >
          {state?.body && <div className="text-muted">{state.body}</div>}
          {needsReason && (
            <Field label={state!.reason} className="mt-4">
              <textarea className="input min-h-[90px]" value={reason} onChange={(e) => setReason(e.target.value)} />
            </Field>
          )}
        </Modal>
        <div className="pointer-events-none fixed bottom-5 right-5 z-[60] flex flex-col gap-2">
          {toasts.map((t) => (
            <div
              key={t.id}
              className={clsx(
                'tile pointer-events-auto flex max-w-sm items-center gap-2.5 px-4 py-3 text-sm font-bold animate-rise',
                t.tone === 'error' && 'border-expense',
              )}
            >
              {t.tone === 'ok' ? <Die face={6} size={20} red /> : t.tone === 'error' ? <AlertTriangle className="h-5 w-5 text-expense" /> : <Info className="h-5 w-5 text-sky" />}
              {t.message}
            </div>
          ))}
        </div>
      </ToastCtx.Provider>
    </ConfirmCtx.Provider>
  );
}

/* ── Table ────────────────────────────────────────────────────────────────── */

export function Table({ head, children, className }: { head: ReactNode; children: ReactNode; className?: string }) {
  return (
    <div className={clsx('overflow-x-auto', className)}>
      <table className="w-full border-collapse text-sm">
        <thead>
          <tr className="border-b-[1.5px] border-line/15 text-left text-xs font-bold uppercase tracking-wider text-muted">{head}</tr>
        </thead>
        <tbody className="[&>tr]:border-b [&>tr]:border-line/10 [&>tr:last-child]:border-0">{children}</tbody>
      </table>
    </div>
  );
}

export function Pager({ page, pageSize, total, onPage }: { page: number; pageSize: number; total: number; onPage: (p: number) => void }) {
  const pages = Math.max(1, Math.ceil(total / pageSize));
  if (pages <= 1) return null;
  return (
    <div className="flex items-center justify-between gap-3 px-5 py-3 text-sm text-muted">
      <span>
        {(page - 1) * pageSize + 1}–{Math.min(page * pageSize, total)} of {total}
      </span>
      <div className="flex gap-2">
        <button className="btn-secondary px-3 py-1.5" disabled={page <= 1} onClick={() => onPage(page - 1)}>
          Previous
        </button>
        <button className="btn-secondary px-3 py-1.5" disabled={page >= pages} onClick={() => onPage(page + 1)}>
          Next
        </button>
      </div>
    </div>
  );
}
