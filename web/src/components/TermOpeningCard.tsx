import { useQuery, useQueryClient } from '@tanstack/react-query';
import { CalendarClock, Check } from 'lucide-react';
import { useState } from 'react';
import { api } from '../api/client';
import { useAuth } from '../lib/auth';
import { fmtDay } from '../lib/dates';
import { LOCATION_LABEL, LOCATIONS, type Location } from '../lib/domain';
import { fmt, parseAmountOrZero } from '../lib/money';
import { Chip, Field, Modal, Money, Spinner, Tile, errorText, useToast } from './ui';

export interface TermStatus {
  startYear: number;
  label: string;
  from: string;
  to: string;
  /** The term Lucky7 started in: its opening balances already did this job. */
  firstTerm: boolean;
  previous: { startYear: number; label: string; from: string; to: string };
  openings: Record<Location, { decided: boolean; mode: 'KEEP' | 'SET' | null; bookAmount: string; startAmount: string | null; decidedBy: { fullName: string } | null; decidedAt: string | null }>;
}

export const useTerm = () => useQuery({ queryKey: ['treasury', 'term'], queryFn: () => api<TermStatus>('/treasury/term'), staleTime: 60_000 });

/**
 * V42: a new term (1 February). For each of UIB, Attijari and Petty Cash, VP Finance keeps the
 * balance the books carry over, or starts the term from a new value. Shown until all three are
 * decided; everyone else sees what was chosen.
 */
export default function TermOpeningCard() {
  const { isVp } = useAuth();
  const q = useTerm();
  const [setting, setSetting] = useState<Location | null>(null);
  if (!q.data) return null;
  const t = q.data;
  const open = LOCATIONS.filter((l) => !t.openings[l].decided);
  if (open.length === 0 || !isVp || t.firstTerm) return null;
  return (
    <Tile className="my-5 overflow-hidden">
      <div className="flex flex-wrap items-center justify-between gap-3 border-b-[1.5px] border-line bg-gold px-5 py-3 text-[#16130F]">
        <div className="flex items-center gap-2 font-black">
          <CalendarClock className="h-5 w-5" /> New term {t.label}
        </div>
        <span className="text-sm font-bold">
          {fmtDay(t.from)} → {fmtDay(t.to)}
        </span>
      </div>
      <div className="p-5">
        <p className="mb-4 max-w-3xl text-sm text-muted">
          A new term started. For each account, keep the balance the books carry over from term {t.previous.label}, or start this term from a new value (for example the
          real bank balance on 1 February). Only the difference is recorded, as a treasury correction: it never touches the P&amp;L. Term {t.previous.label} stays readable
          in every list (choose “Last term” in the dates).
        </p>
        <div className="grid gap-3 md:grid-cols-3">
          {LOCATIONS.map((l) => {
            const o = t.openings[l];
            return (
              <div key={l} className="rounded-tile border-[1.5px] border-line/20 p-4">
                <div className="text-sm font-bold text-muted">{LOCATION_LABEL[l]}</div>
                <div className="mt-1 text-xs text-muted">Books on 31 Jan</div>
                <Money value={o.bookAmount} className="text-xl font-black" />
                {o.decided ? (
                  <div className="mt-3">
                    <Chip tone="ok">
                      <Check className="h-3 w-3" /> {o.mode === 'KEEP' ? 'Kept' : `Starts at ${fmt(o.startAmount)}`}
                    </Chip>
                  </div>
                ) : (
                  <div className="mt-3 flex flex-wrap gap-2">
                    <KeepButton location={l} />
                    <button className="btn-secondary px-3 py-1.5 text-xs" onClick={() => setSetting(l)}>
                      New value…
                    </button>
                  </div>
                )}
              </div>
            );
          })}
        </div>
      </div>
      {setting && <SetValue term={t} location={setting} onClose={() => setSetting(null)} />}
    </Tile>
  );
}

function useDecide() {
  const qc = useQueryClient();
  const toast = useToast();
  return async (body: { location: Location; mode: 'KEEP' | 'SET'; amount?: string }) => {
    try {
      await api('/treasury/term-openings', { method: 'POST', body });
      for (const k of ['treasury', 'dashboard']) qc.invalidateQueries({ queryKey: [k] });
      toast(body.mode === 'KEEP' ? `${LOCATION_LABEL[body.location]}: kept as it is.` : `${LOCATION_LABEL[body.location]}: new starting value saved.`);
      return true;
    } catch (e) {
      toast(errorText(e), 'error');
      return false;
    }
  };
}

function KeepButton({ location }: { location: Location }) {
  const decide = useDecide();
  const [busy, setBusy] = useState(false);
  return (
    <button className="btn-primary px-3 py-1.5 text-xs" disabled={busy} onClick={async () => (setBusy(true), await decide({ location, mode: 'KEEP' }), setBusy(false))}>
      {busy && <Spinner />} Keep as it is
    </button>
  );
}

function SetValue({ term, location, onClose }: { term: TermStatus; location: Location; onClose: () => void }) {
  const decide = useDecide();
  const [amount, setAmount] = useState(term.openings[location].bookAmount);
  const [busy, setBusy] = useState(false);
  const a = parseAmountOrZero(amount);
  return (
    <Modal
      open
      onClose={onClose}
      title={`${LOCATION_LABEL[location]}: start term ${term.label} at…`}
      footer={
        <>
          <button className="btn-secondary" onClick={onClose}>
            Cancel
          </button>
          <button className="btn-primary" disabled={!a || busy} onClick={async () => (setBusy(true), (await decide({ location, mode: 'SET', amount: a! })) && onClose(), setBusy(false))}>
            {busy && <Spinner />} Save
          </button>
        </>
      }
    >
      <div className="space-y-4">
        <p className="text-sm text-muted">
          The books carry <b>{fmt(term.openings[location].bookAmount)} TND</b> into the new term. Enter the value this term should start from; the difference is recorded on{' '}
          {fmtDay(term.from)} against opening balance equity.
        </p>
        <Field label="Starting value (TND)">
          <input className="input num text-lg font-black" value={amount} onChange={(e) => setAmount(e.target.value)} autoFocus />
        </Field>
      </div>
    </Modal>
  );
}
