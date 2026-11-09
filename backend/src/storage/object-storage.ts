/** DI token for the object storage used for receipts and proof. */
export const OBJECT_STORAGE = Symbol('OBJECT_STORAGE');

/**
 * The few storage operations the app needs. Files are private: there is no public read,
 * only short-lived signed URLs created per request, after the caller's permissions are checked.
 */
export interface ObjectStorage {
  put(key: string, body: Buffer, contentType: string): Promise<void>;
  delete(key: string): Promise<void>;
  /**
   * A time-limited GET link. `downloadName` is sent back as the Content-Disposition filename,
   * so the user sees the original name even though the key is random.
   */
  signedGetUrl(
    key: string,
    options: {
      expiresInSeconds: number;
      downloadName: string;
      contentType: string;
    },
  ): Promise<string>;
}
