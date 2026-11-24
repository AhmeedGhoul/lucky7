import { ArrowRight, Eye, EyeOff, Lock, Mail } from 'lucide-react';
import { useState, type FormEvent } from 'react';
import { BoardEdge, Die, ErrorBox, Logo, Spinner, clsx } from '../components/ui';
import { useAuth } from '../lib/auth';

/**
 * Web sign-in: a game board. Left, the red "GO" panel with the badge, the promise and a few
 * property cards; right, the title-deed card with the form. Board edges frame the page.
 */
export default function LoginPage() {
  const { signIn, expired } = useAuth();
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [remember, setRemember] = useState(true);
  const [show, setShow] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<unknown>(null);
  const [touched, setTouched] = useState(false);

  const emailOk = /^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email.trim());
  const submit = async (e: FormEvent) => {
    e.preventDefault();
    setTouched(true);
    if (!emailOk || !password) return;
    setBusy(true);
    setError(null);
    try {
      await signIn(email, password, remember);
    } catch (err) {
      setError(err);
    } finally {
      setBusy(false);
    }
  };

  return (
    <div className="flex min-h-full flex-col bg-paper">
      <BoardEdge />
      <div className="grid flex-1 lg:grid-cols-[1.15fr_1fr]">
        {/* GO panel */}
        <section className="relative hidden overflow-hidden border-r-[1.5px] border-line bg-gradient-to-br from-hero to-hero-2 text-white lg:flex lg:flex-col">
          <div className="halftone absolute inset-0" />
          <div className="relative flex flex-1 flex-col justify-between p-12 xl:p-16">
            <div className="flex items-center gap-4 animate-drop">
              <Logo size={64} />
              <div>
                <div className="text-[11px] font-bold uppercase tracking-[0.25em] text-white/75">AIESEC in Bardo</div>
                <div className="text-3xl font-black tracking-tight">Lucky7</div>
              </div>
            </div>

            <div className="max-w-xl animate-rise">
              <div className="mb-5 inline-flex items-center gap-2 rounded-full border-2 border-white/80 px-3 py-1 text-xs font-black uppercase tracking-[0.2em]">
                <span className="h-2 w-2 rounded-full bg-gold" /> LC Finance board
              </div>
              <h1 className="text-5xl font-black leading-[1.05] tracking-tight xl:text-6xl">
                Count it
                <br />
                before you
                <br />
                <span className="relative inline-block">
                  play it.
                  <svg className="absolute -bottom-3 left-0 w-full" height="8" viewBox="0 0 100 8" preserveAspectRatio="none" aria-hidden>
                    <path d="M0 4 H100" stroke="white" strokeWidth="3" strokeDasharray="10 7" />
                  </svg>
                </span>
              </h1>
              <p className="mt-8 max-w-md text-lg text-white/85">
                Every dinar of the LC on one board: UIB, Attijari and Petty Cash, transactions, exchanges, approvals and the P&amp;L, live from the same books as the app.
              </p>
            </div>

            {/* Property cards */}
            <div className="flex items-end gap-4">
              {[
                { band: 'bg-gold', title: 'Treasury', sub: 'UIB · Attijari · Cash', rot: '-rotate-3' },
                { band: 'bg-mint', title: 'Operations', sub: 'oGV · oGTa · oGTe', rot: 'rotate-2' },
                { band: 'bg-sky', title: 'P&L', sub: 'Done records only', rot: '-rotate-1' },
              ].map((c, i) => (
                <div
                  key={c.title}
                  className={clsx('w-44 overflow-hidden rounded-xl border-2 border-line bg-[#FFFDF8] text-[#16130F] shadow-[4px_5px_0_0_#16130F] animate-rise', c.rot)}
                  style={{ animationDelay: `${0.15 + i * 0.1}s` }}
                >
                  <div className={clsx('border-b-2 border-line px-3 py-2 text-center text-[10px] font-black uppercase tracking-[0.2em]', c.band)}>Title deed</div>
                  <div className="px-3 py-3 text-center">
                    <div className="text-base font-black">{c.title}</div>
                    <div className="mt-0.5 text-xs text-[#5C544A]">{c.sub}</div>
                  </div>
                </div>
              ))}
              <div className="ml-auto flex gap-2 pb-2">
                <Die face={3} size={40} red />
                <Die face={4} size={40} />
              </div>
            </div>
          </div>
        </section>

        {/* Deed card with the form */}
        <section className="halftone-ink flex items-center justify-center px-5 py-10 sm:px-10">
          <div className="w-full max-w-[440px]">
            <div className="mb-6 flex items-center gap-3 lg:hidden">
              <Logo size={52} />
              <div>
                <div className="eyebrow">AIESEC in Bardo</div>
                <div className="text-2xl font-black">Lucky7</div>
              </div>
            </div>

            <form onSubmit={submit} noValidate className="tile overflow-hidden shadow-tile-lg animate-rise">
              <div className="border-b-[1.5px] border-line bg-gradient-to-br from-hero to-hero-2 px-7 py-4 text-white">
                <div className="text-[11px] font-black uppercase tracking-[0.25em] text-white/80">LC Finance · Title deed</div>
              </div>
              <div className="space-y-5 p-7">
                <div>
                  <h2 className="text-[28px] font-black leading-tight tracking-tight">Welcome back</h2>
                  <p className="mt-1 text-muted">Sign in to manage the LC finances.</p>
                </div>

                {(error || expired) && (
                  error ? <ErrorBox error={error} /> : <ErrorBox error={new Error('Your session expired. Sign in again.')} />
                )}

                <label className="block">
                  <span className="label">Email</span>
                  <div className="relative">
                    <Mail className="pointer-events-none absolute left-3.5 top-1/2 h-4 w-4 -translate-y-1/2 text-faint" />
                    <input
                      className={clsx('input pl-10', touched && !emailOk && 'border-expense')}
                      type="email"
                      autoComplete="username"
                      value={email}
                      onChange={(e) => setEmail(e.target.value)}
                      placeholder="you@aiesec.net"
                      disabled={busy}
                      autoFocus
                    />
                  </div>
                  {touched && !emailOk && <span className="mt-1 block text-xs font-bold text-expense">{email ? 'Enter a valid email.' : 'Enter your email.'}</span>}
                </label>

                <label className="block">
                  <span className="label">Password</span>
                  <div className="relative">
                    <Lock className="pointer-events-none absolute left-3.5 top-1/2 h-4 w-4 -translate-y-1/2 text-faint" />
                    <input
                      className={clsx('input pl-10 pr-11', touched && !password && 'border-expense')}
                      type={show ? 'text' : 'password'}
                      autoComplete="current-password"
                      value={password}
                      onChange={(e) => setPassword(e.target.value)}
                      disabled={busy}
                    />
                    <button
                      type="button"
                      className="absolute right-2 top-1/2 -translate-y-1/2 rounded-lg p-1.5 text-muted hover:bg-sunken hover:text-ink"
                      onClick={() => setShow((s) => !s)}
                      aria-label={show ? 'Hide password' : 'Show password'}
                    >
                      {show ? <EyeOff className="h-4 w-4" /> : <Eye className="h-4 w-4" />}
                    </button>
                  </div>
                  {touched && !password && <span className="mt-1 block text-xs font-bold text-expense">Enter your password.</span>}
                </label>

                <label className="flex cursor-pointer select-none items-center gap-2.5 text-sm">
                  <input type="checkbox" className="h-4 w-4 accent-[rgb(var(--primary))]" checked={remember} onChange={(e) => setRemember(e.target.checked)} />
                  Keep me signed in on this computer
                </label>

                <button className="btn-primary w-full py-3 text-base" disabled={busy}>
                  {busy ? <Spinner /> : null}
                  {busy ? 'Signing in…' : 'Sign in'}
                  {!busy && <ArrowRight className="h-4 w-4" />}
                </button>
              </div>
            </form>

            <div className="mt-6 flex items-center justify-center gap-2 text-sm text-muted">
              <Die face={3} size={18} red />
              <Die face={4} size={18} />
              <span>Same account as the Lucky7 app</span>
            </div>
          </div>
        </section>
      </div>
      <BoardEdge />
    </div>
  );
}
