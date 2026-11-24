import { useEffect } from 'react';

/** "Ines Khelifi · People · Lucky7": the browser tab says where you are. */
export function usePageTitle(...parts: (string | null | undefined)[]) {
  const title = [...parts.filter(Boolean), 'Lucky7'].join(' · ');
  useEffect(() => {
    document.title = title;
  }, [title]);
}
