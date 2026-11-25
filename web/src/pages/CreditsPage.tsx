import { useEffect, useRef, useState } from 'react';
import { BoardEdge, Die, Logo, clsx } from '../components/ui';
import { usePageTitle } from '../hooks/usePageTitle';

/**
 * Credits (V41): the Lucky7 department, Finance, AIESEC in Bardo, term 2026/27, drawn as a game
 * board. The VP Finance leads it from GO; the route runs down to the Finance Manager, then to the
 * Support Team. Easter egg: roll the dice seven times.
 */
interface Player {
  name: string;
  role: string;
  /** Property colour of the deed band and the token. */
  color: string;
  line: string;
}

const VP: Player = {
  name: 'Ahmed Ghoul',
  role: 'Vice President Finance',
  color: '#E31B23',
  line: 'Responsible for the whole department. He set the rules of the game, drew every square of the board and kept the bank of the LC honest from GO to the last roll.',
};
const FM: Player = {
  name: 'Yassine Tmimi',
  role: 'Finance Manager',
  color: '#C8102E',
  line: 'Managed the finances under the VP: every dinar counted, checked and placed on the right square.',
};
const SUPPORT: Player[] = [
  { name: 'Taycir Mnasri', role: 'Support Team Finance', color: '#F2B705', line: 'Turned piles of receipts into order.' },
  { name: 'Koussay Boussora', role: 'Support Team Finance', color: '#A8DDBF', line: 'Never let a payment pass GO unrecorded.' },
  { name: 'Rayen Ouerghi', role: 'Support Team Finance', color: '#78AAE1', line: 'Moved the money where it belonged, and wrote it down.' },
  { name: 'Selima Belrahel', role: 'Support Team Finance', color: '#F2B705', line: 'Kept the books balanced, debit for credit.' },
  { name: 'Sourour Rebai', role: 'Support Team Finance', color: '#A8DDBF', line: 'Made sure every square of the board added up.' },
];
const THANKS = [
  { name: 'Emna Ben Fadhel', text: 'for her hard work alongside the Finance department.' },
  { name: 'Marwen Jemai', text: 'for being part of the development team.' },
];

const initials = (n: string) =>
  n
    .split(/\s+/)
    .map((p) => p[0])
    .slice(0, 2)
    .join('')
    .toUpperCase();

/** A drawn game token: a round piece with the player's initials, ink outline and hard shadow. */
function Token({ p, size = 64 }: { p: Player; size?: number }) {
  return (
    <svg width={size} height={size * 1.08} viewBox="0 0 100 108" role="img" aria-label={`${p.name}'s token`} className="drop-shadow-[3px_4px_0_rgb(var(--shadow))]">
      <ellipse cx="50" cy="92" rx="40" ry="12" fill="#16130F" />
      <ellipse cx="50" cy="86" rx="40" ry="12" fill={p.color} stroke="#16130F" strokeWidth="4" />
      <circle cx="50" cy="44" r="40" fill={p.color} stroke="#16130F" strokeWidth="4" />
      <circle cx="50" cy="44" r="29" fill="#FFFDF8" stroke="#16130F" strokeWidth="3" />
      <text x="50" y="54" textAnchor="middle" fontFamily="Lato" fontWeight="900" fontSize="28" fill="#16130F">
        {initials(p.name)}
      </text>
    </svg>
  );
}

function Deed({ p, size = 'md' }: { p: Player; size?: 'xl' | 'lg' | 'md' }) {
  const big = size !== 'md';
  return (
    <article className="tile group relative overflow-hidden bg-card transition duration-200 hover:-translate-y-1 hover:shadow-tile-lg">
      <div className="border-b-[1.5px] border-line px-5 py-3 text-center text-[#16130F]" style={{ background: p.color }}>
        <div className="text-[10px] font-black uppercase tracking-[0.3em] opacity-80">Title deed</div>
        <div className={clsx('font-black uppercase tracking-wide', size === 'xl' ? 'text-xl' : big ? 'text-base' : 'text-xs')}>{p.role}</div>
      </div>
      <div className={clsx('flex flex-col items-center text-center', size === 'xl' ? 'px-8 py-8' : big ? 'p-6' : 'p-5')}>
        <div className="transition duration-300 group-hover:-translate-y-1 group-hover:rotate-[-6deg]">
          <Token p={p} size={size === 'xl' ? 96 : big ? 76 : 58} />
        </div>
        <h3 className={clsx('mt-3 font-black tracking-tight', size === 'xl' ? 'text-4xl' : big ? 'text-2xl' : 'text-lg')}>{p.name}</h3>
        <p className={clsx('mt-2 text-muted', size === 'xl' ? 'max-w-xl text-lg' : big ? 'text-base' : 'text-sm')}>{p.line}</p>
      </div>
    </article>
  );
}

/** The dashed route between two levels of the board. */
function Route({ label }: { label: string }) {
  return (
    <div className="flex flex-col items-center py-2" aria-hidden>
      <div className="h-8 w-[3px] bg-[repeating-linear-gradient(180deg,rgb(var(--line)/.45)_0_7px,transparent_7px_12px)]" />
      <span className="rounded-full border-[1.5px] border-line bg-card px-3 py-0.5 text-[11px] font-black uppercase tracking-[0.2em] text-muted shadow-tile-sm">{label}</span>
      <div className="h-8 w-[3px] bg-[repeating-linear-gradient(180deg,rgb(var(--line)/.45)_0_7px,transparent_7px_12px)]" />
    </div>
  );
}

/* ── Easter egg: roll the dice seven times ─────────────────────────────── */

function useLuckyRoll() {
  const [faces, setFaces] = useState<[number, number]>([3, 4]);
  const [rolls, setRolls] = useState(0);
  const [rolling, setRolling] = useState(false);
  const [jackpot, setJackpot] = useState(false);
  const timer = useRef<number | undefined>(undefined);
  useEffect(() => () => window.clearInterval(timer.current), []);
  const roll = () => {
    if (rolling) return;
    setRolling(true);
    const next = rolls + 1;
    let n = 0;
    timer.current = window.setInterval(() => {
      setFaces([1 + Math.floor(Math.random() * 6), 1 + Math.floor(Math.random() * 6)]);
      if (++n >= 8) {
        window.clearInterval(timer.current);
        // The seventh roll always lands on 7.
        if (next % 7 === 0) {
          setFaces([3, 4]);
          setJackpot(true);
        }
        setRolling(false);
        setRolls(next);
      }
    }, 70);
  };
  return { faces, rolls, rolling, jackpot, roll, close: () => setJackpot(false) };
}

function Confetti() {
  const pieces = Array.from({ length: 46 }, (_, i) => i);
  const colors = ['#E31B23', '#F2B705', '#A8DDBF', '#78AAE1', '#FFFDF8'];
  return (
    <div className="pointer-events-none fixed inset-0 z-[90] overflow-hidden" aria-hidden>
      {pieces.map((i) => (
        <span
          key={i}
          className="absolute top-[-20px] block border border-[#16130F] animate-[fall_2.6s_ease-in_forwards]"
          style={{
            left: `${(i * 37) % 100}%`,
            width: i % 3 === 0 ? 14 : 9,
            height: i % 3 === 0 ? 14 : 16,
            borderRadius: i % 3 === 0 ? 999 : 2,
            background: colors[i % colors.length],
            animationDelay: `${(i % 12) * 0.07}s`,
            transform: `rotate(${i * 29}deg)`,
          }}
        />
      ))}
    </div>
  );
}

export default function CreditsPage() {
  usePageTitle('Credits');
  const dice = useLuckyRoll();
  const left = 7 - (dice.rolls % 7);
  return (
    <div className="mx-auto max-w-6xl">
      <style>{`@keyframes fall { to { transform: translateY(110vh) rotate(720deg); opacity: .9; } }`}</style>

      {/* GO corner */}
      <section className="tile relative overflow-hidden shadow-tile-lg animate-rise">
        <BoardEdge />
        <div className="relative grid gap-8 bg-gradient-to-br from-hero to-hero-2 px-6 py-12 text-white md:grid-cols-[1.4fr_1fr] md:px-12 md:py-14">
          <div className="halftone absolute inset-0" />
          <div className="relative">
            <div className="flex items-center gap-3 animate-drop">
              <Logo size={56} />
              <div>
                <div className="text-[11px] font-black uppercase tracking-[0.25em] text-white/80">Department Finance · Term 2026/27</div>
                <div className="text-2xl font-black">Lucky7</div>
              </div>
            </div>
            <h1 className="mt-8 text-4xl font-black leading-[1.03] tracking-tight md:text-[56px]">
              Seven players.
              <br />
              One board.
              <br />
              Every dinar counted.
            </h1>
            <p className="mt-6 max-w-xl text-lg text-white/90">
              Lucky7 was made by the Finance department of AIESEC in Bardo, term 2026/27: the department that gave this app its name. Seven people turned
              receipts, banks and exchange fees into one clear board, so the whole LC can see where its money is and where it goes.
            </p>
          </div>
          {/* The dice (the Easter egg lives here). */}
          <div className="relative flex flex-col items-center justify-center gap-4">
            <button
              onClick={dice.roll}
              className={clsx('flex gap-4 rounded-3xl p-3 transition hover:scale-105 active:scale-95', dice.rolling && 'animate-[wobble_.2s_linear_infinite]')}
              aria-label="Roll the dice"
              title="Roll the dice"
            >
              <Die face={dice.faces[0]} size={88} red />
              <Die face={dice.faces[1]} size={88} />
            </button>
            <div className="rounded-full border-2 border-white/70 bg-white/10 px-4 py-1.5 text-sm font-black">
              {dice.rolls === 0 ? 'Roll the dice' : `${dice.faces[0] + dice.faces[1]} · ${left === 7 ? 'roll again' : `${left} to go`}`}
            </div>
            <style>{`@keyframes wobble { 0%,100% { transform: rotate(-4deg) } 50% { transform: rotate(4deg) } }`}</style>
          </div>
        </div>
        <div className="flex flex-wrap items-center justify-between gap-3 border-t-[1.5px] border-line bg-card px-6 py-4 md:px-12">
          <span className="inline-flex items-center gap-2 rounded-full border-[1.5px] border-line bg-gold px-3 py-1 text-sm font-black text-[#16130F]">GO · Collect your thanks</span>
          <span className="text-sm font-bold text-muted">1 department · 7 players · 1 board</span>
        </div>
      </section>

      {/* The board, from the top */}
      <div className="mt-12 text-center">
        <div className="eyebrow">The department</div>
        <h2 className="mt-1 text-3xl font-black tracking-tight md:text-4xl">Who ran the board</h2>
      </div>

      <div className="mx-auto mt-8 max-w-2xl">
        <div className="mb-3 flex justify-center">
          <span className="rounded-full border-[1.5px] border-line bg-brand px-3 py-1 text-xs font-black uppercase tracking-[0.2em] text-white shadow-tile-sm">Start · GO</span>
        </div>
        <Deed p={VP} size="xl" />
      </div>
      <Route label="Under the VP" />
      <div className="mx-auto max-w-xl">
        <Deed p={FM} size="lg" />
      </div>
      <Route label="Support Team Finance" />
      <div className="relative">
        {/* The rail the five deeds hang from (large screens). */}
        <div className="absolute left-[10%] right-[10%] top-0 hidden h-[3px] bg-[repeating-linear-gradient(90deg,rgb(var(--line)/.45)_0_10px,transparent_10px_16px)] xl:block" aria-hidden />
        <div className="grid gap-5 pt-0 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-5 xl:pt-6">
          {SUPPORT.map((p) => (
            <Deed key={p.name} p={p} />
          ))}
        </div>
      </div>

      {/* Community Chest */}
      <div className="mt-14 text-center">
        <div className="eyebrow">Special thanks</div>
        <h2 className="mt-1 text-3xl font-black tracking-tight">From the Community Chest</h2>
      </div>
      <div className="tile mx-auto mt-6 max-w-4xl overflow-hidden">
        <div className="flex items-center justify-between border-b-[1.5px] border-line bg-sky px-6 py-3 text-[#16130F]">
          <span className="text-sm font-black uppercase tracking-[0.3em]">Community Chest</span>
          <span className="text-sm font-black">2 cards</span>
        </div>
        <div className="halftone-ink grid gap-5 p-6 md:grid-cols-2 md:p-8">
          {THANKS.map((t) => (
            <div key={t.name} className="rotate-[-0.6deg] rounded-tile border-[1.5px] border-line bg-card p-6 shadow-tile-sm odd:rotate-[0.6deg]">
              <div className="text-[11px] font-black uppercase tracking-[0.2em] text-muted">Advance to the hall of thanks</div>
              <div className="mt-2 text-2xl font-black">{t.name}</div>
              <p className="mt-1 text-muted">Thank you {t.text}</p>
            </div>
          ))}
        </div>
      </div>

      <footer className="mt-12 flex flex-col items-center gap-3 pb-8 text-center">
        <p className="max-w-xl text-muted">Built with care by the Lucky7 department for AIESEC in Bardo. May every month close in surplus, and may every receipt find its square.</p>
        <div className="text-xs font-black uppercase tracking-[0.25em] text-faint">Lucky7 · Department Finance · Term 2026/27</div>
      </footer>

      {/* The jackpot */}
      {dice.jackpot && (
        <>
          <Confetti />
          <div className="fixed inset-0 z-[95] flex items-center justify-center bg-ink/40 p-6 backdrop-blur-[2px]" onClick={dice.close}>
            <div className="tile w-full max-w-md overflow-hidden text-center shadow-tile-lg animate-drop" onClick={(e) => e.stopPropagation()}>
              <div className="border-b-[1.5px] border-line bg-gold px-6 py-3 text-sm font-black uppercase tracking-[0.3em] text-[#16130F]">Chance</div>
              <div className="p-8">
                <div className="flex justify-center gap-3">
                  <Die face={3} size={56} red />
                  <Die face={4} size={56} />
                </div>
                <div className="mt-5 text-3xl font-black">You rolled a Lucky 7!</div>
                <p className="mt-2 text-muted">Advance to GO and collect seven thank-yous, one from each player of the Finance department.</p>
                <button className="btn-primary mt-6" onClick={dice.close}>
                  Collect
                </button>
              </div>
            </div>
          </div>
        </>
      )}
    </div>
  );
}
