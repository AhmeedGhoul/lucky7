/** Receipt types allowed by decision A17. */
export const ALLOWED_MIME_TYPES = [
  'image/jpeg',
  'image/png',
  'application/pdf',
] as const;
export type AllowedMimeType = (typeof ALLOWED_MIME_TYPES)[number];

/** A17: at most 10 MB per file. */
export const MAX_ATTACHMENT_BYTES = 10 * 1024 * 1024;

const SIGNATURES: { mime: AllowedMimeType; bytes: number[] }[] = [
  { mime: 'image/jpeg', bytes: [0xff, 0xd8, 0xff] },
  {
    mime: 'image/png',
    bytes: [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a],
  },
  { mime: 'application/pdf', bytes: [0x25, 0x50, 0x44, 0x46, 0x2d] }, // "%PDF-"
];

/**
 * The file's real type, read from its first bytes ("magic bytes"). The extension and the
 * Content-Type sent by the client are ignored, because both are trivial to fake.
 * Returns null for anything that is not JPG, PNG or PDF.
 */
export function detectFileType(buffer: Buffer): AllowedMimeType | null {
  for (const { mime, bytes } of SIGNATURES) {
    if (
      buffer.length >= bytes.length &&
      bytes.every((b, i) => buffer[i] === b)
    ) {
      return mime;
    }
  }
  return null;
}

/** Keeps the original name as display metadata only: no path parts, no control chars, short. */
export function cleanFileName(
  name: string | undefined,
  mime: AllowedMimeType,
): string {
  const ext =
    mime === 'application/pdf' ? 'pdf' : mime === 'image/png' ? 'png' : 'jpg';
  const base = (name ?? '')
    .split(/[\\/]/)
    .pop()!
    .split('')
    .filter((c) => c.charCodeAt(0) >= 0x20 && c.charCodeAt(0) !== 0x7f)
    .join('')
    .trim()
    .slice(0, 200);
  return base.length > 0 ? base : `receipt.${ext}`;
}
