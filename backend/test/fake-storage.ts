import type { ObjectStorage } from '../src/storage/object-storage';

/** In-memory stand-in for S3, used when no S3-compatible server answers during e2e tests. */
export class FakeStorage implements ObjectStorage {
  readonly objects = new Map<string, { body: Buffer; contentType: string }>();
  signCalls = 0;

  put(key: string, body: Buffer, contentType: string): Promise<void> {
    this.objects.set(key, { body, contentType });
    return Promise.resolve();
  }

  delete(key: string): Promise<void> {
    this.objects.delete(key);
    return Promise.resolve();
  }

  signedGetUrl(key: string, o: { expiresInSeconds: number }): Promise<string> {
    this.signCalls++;
    return Promise.resolve(
      `http://fake-storage.test/${key}?X-Amz-Expires=${o.expiresInSeconds}&X-Amz-Signature=fake`,
    );
  }
}
