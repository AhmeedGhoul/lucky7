import { useQuery, useQueryClient } from '@tanstack/react-query';
import { FileImage, FileText, Paperclip, Trash2, Upload } from 'lucide-react';
import { useRef, useState } from 'react';
import { api, upload } from '../api/client';
import { fmtTime } from '../lib/dates';
import { ErrorBox, Spinner, useConfirm, useToast } from './ui';

interface Attachment {
  id: string;
  fileName: string;
  mimeType: string;
  sizeBytes: number;
  createdAt: string;
  uploadedBy: { id: string; fullName: string } | null;
}

/** Receipts and proofs of a transaction or an exchange payment. */
export default function Attachments({ listPath, canAdd, canRemove }: { listPath: string; canAdd: boolean; canRemove: boolean }) {
  const qc = useQueryClient();
  const toast = useToast();
  const confirm = useConfirm();
  const input = useRef<HTMLInputElement>(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<unknown>(null);
  const q = useQuery({ queryKey: ['attachments', listPath], queryFn: () => api<Attachment[] | { items: Attachment[] }>(listPath) });
  const items = Array.isArray(q.data) ? q.data : (q.data?.items ?? []);

  const open = async (a: Attachment) => {
    const { url } = await api<{ url: string }>(`/attachments/${a.id}/url`);
    window.open(url, '_blank', 'noopener');
  };
  const add = async (files: FileList | null) => {
    if (!files?.length) return;
    setBusy(true);
    setError(null);
    try {
      for (const f of Array.from(files)) await upload(listPath, f);
      toast('Proof added.');
      qc.invalidateQueries({ queryKey: ['attachments', listPath] });
      qc.invalidateQueries({ queryKey: ['transactions'] });
      qc.invalidateQueries({ queryKey: ['transaction'] });
    } catch (e) {
      setError(e);
    } finally {
      setBusy(false);
      if (input.current) input.current.value = '';
    }
  };
  const remove = async (a: Attachment) => {
    const { ok } = await confirm({ title: 'Remove this file?', body: a.fileName, confirm: 'Remove', danger: true });
    if (!ok) return;
    try {
      await api(`/attachments/${a.id}`, { method: 'DELETE' });
      qc.invalidateQueries({ queryKey: ['attachments', listPath] });
      toast('File removed.');
    } catch (e) {
      setError(e);
    }
  };

  return (
    <div>
      {error ? <div className="mb-3"><ErrorBox error={error} /></div> : null}
      {items.length === 0 && !q.isLoading && <p className="text-sm text-muted">No receipt or proof yet.</p>}
      <ul className="space-y-2">
        {items.map((a) => (
          <li key={a.id} className="flex items-center gap-3 rounded-xl border-[1.5px] border-line/15 px-3 py-2.5">
            {a.mimeType.startsWith('image/') ? <FileImage className="h-5 w-5 text-sky" /> : <FileText className="h-5 w-5 text-brand" />}
            <button className="min-w-0 flex-1 text-left" onClick={() => open(a)}>
              <div className="truncate text-sm font-bold hover:underline">{a.fileName}</div>
              <div className="text-xs text-muted">
                {Math.max(1, Math.round(a.sizeBytes / 1024))} KB · {a.uploadedBy?.fullName ?? '—'} · {fmtTime(a.createdAt)}
              </div>
            </button>
            {canRemove && (
              <button className="rounded-lg p-1.5 text-muted hover:bg-sunken hover:text-expense" onClick={() => remove(a)} aria-label="Remove">
                <Trash2 className="h-4 w-4" />
              </button>
            )}
          </li>
        ))}
      </ul>
      {canAdd && (
        <>
          <input ref={input} type="file" className="hidden" accept="image/jpeg,image/png,image/heic,image/webp,application/pdf" multiple onChange={(e) => add(e.target.files)} />
          <button className="btn-secondary mt-3" onClick={() => input.current?.click()} disabled={busy}>
            {busy ? <Spinner /> : <Upload className="h-4 w-4" />} Add receipt or proof
          </button>
          <p className="mt-1.5 flex items-center gap-1 text-xs text-muted">
            <Paperclip className="h-3 w-3" /> Photos or PDF.
          </p>
        </>
      )}
    </div>
  );
}
