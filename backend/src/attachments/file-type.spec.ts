import {
  cleanFileName,
  detectFileType,
  MAX_ATTACHMENT_BYTES,
} from './file-type';

const bytes = (...b: number[]) => Buffer.from(b);

describe('detectFileType (magic bytes, A17)', () => {
  it('recognises JPG, PNG and PDF by content', () => {
    expect(detectFileType(bytes(0xff, 0xd8, 0xff, 0xe0, 0, 0))).toBe(
      'image/jpeg',
    );
    expect(
      detectFileType(bytes(0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0)),
    ).toBe('image/png');
    expect(detectFileType(Buffer.from('%PDF-1.7\n...'))).toBe(
      'application/pdf',
    );
  });

  it.each([
    ['plain text', Buffer.from('hello, I am a .jpg')],
    ['GIF', Buffer.from('GIF89a......')],
    ['HTML pretending to be a PDF', Buffer.from('<html>%PDF-</html>')],
    ['a truncated PNG header', bytes(0x89, 0x50, 0x4e)],
    ['an empty file', Buffer.alloc(0)],
    ['a Windows executable', Buffer.from('MZ\x90\x00')],
  ])('rejects %s', (_label, buf) => {
    expect(detectFileType(buf)).toBeNull();
  });

  it('limits files to 10 MB', () => {
    expect(MAX_ATTACHMENT_BYTES).toBe(10_485_760);
  });
});

describe('cleanFileName', () => {
  it('keeps only the last path part and drops control characters', () => {
    expect(cleanFileName('../../etc/passwd\u0000.pdf', 'application/pdf')).toBe(
      'passwd.pdf',
    );
    expect(cleanFileName('C:\\Users\\me\\ticket.png', 'image/png')).toBe(
      'ticket.png',
    );
  });

  it('falls back to a generic name', () => {
    expect(cleanFileName(undefined, 'image/jpeg')).toBe('receipt.jpg');
    expect(cleanFileName('   ', 'application/pdf')).toBe('receipt.pdf');
  });
});
