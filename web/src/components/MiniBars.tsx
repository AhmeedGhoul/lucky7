import { useState } from 'react';
import { D, fmt } from '../lib/money';
import { clsx } from './ui';

/**
 * A small month-by-month result chart drawn with plain HTML (no chart library on the home page).
 * Bars grow up for a surplus and down for a deficit, from one zero line; heights come from the
 * exact decimals, scaled to the largest month.
 */
export default function MiniBars({ data }: { data: { key: string; label: string; value: string }[] }) {
  const [hover, setHover] = useState<number | null>(null);
  const max = data.reduce((m, d) => D(d.value).abs().gt(m) ? D(d.value).abs() : m, D(0));
  const pct = (v: string) => (max.isZero() ? 0 : D(v).abs().div(max).times(100).toNumber());
  const anyNeg = data.some((d) => D(d.value).lt(0));
  const anyPos = data.some((d) => D(d.value).gt(0));
  const shown = hover === null ? null : data[hover];
  return (
    <div className="flex h-full flex-col">
      <div className="mb-1 h-5 text-xs text-muted" aria-live="polite">
        {shown ? (
          <>
            <span className="font-bold text-ink">{shown.label}</span> · <span className={clsx('num font-bold', D(shown.value).lt(0) ? 'text-expense' : 'text-income')}>{fmt(shown.value, { sign: true })} TND</span>
          </>
        ) : (
          'Result per month'
        )}
      </div>
      <div className="flex flex-1 items-stretch gap-2" role="img" aria-label={data.map((d) => `${d.label}: ${fmt(d.value, { sign: true })} TND`).join(', ')}>
        {data.map((d, i) => {
          const neg = D(d.value).lt(0);
          return (
            <div key={d.key} className="flex flex-1 flex-col items-center" onMouseEnter={() => setHover(i)} onMouseLeave={() => setHover(null)}>
              <div className={clsx('flex w-full flex-1 flex-col', !anyNeg && 'justify-end')}>
                {anyPos && (
                  <div className="flex flex-1 items-end justify-center">
                    {!neg && <div className={clsx('w-full max-w-[28px] rounded-t-md border-[1.5px] border-b-0 border-line bg-mint transition-opacity', hover !== null && hover !== i && 'opacity-50')} style={{ height: `${Math.max(pct(d.value), D(d.value).isZero() ? 0 : 4)}%` }} />}
                  </div>
                )}
                <div className="h-px w-full bg-line/30" />
                {anyNeg && (
                  <div className="flex flex-1 items-start justify-center">
                    {neg && <div className={clsx('w-full max-w-[28px] rounded-b-md border-[1.5px] border-t-0 border-line bg-brand transition-opacity', hover !== null && hover !== i && 'opacity-50')} style={{ height: `${Math.max(pct(d.value), 4)}%` }} />}
                  </div>
                )}
              </div>
              <div className="mt-1 text-[11px] font-bold text-muted">{d.label.slice(0, 3)}</div>
            </div>
          );
        })}
      </div>
    </div>
  );
}
