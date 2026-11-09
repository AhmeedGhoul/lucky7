import {
  CreateBucketCommand,
  DeleteObjectCommand,
  GetObjectCommand,
  HeadBucketCommand,
  PutObjectCommand,
  S3Client,
} from '@aws-sdk/client-s3';
import { getSignedUrl } from '@aws-sdk/s3-request-presigner';
import type { ObjectStorage } from './object-storage';

export interface S3StorageConfig {
  endpoint: string;
  /** Address put in signed links, when clients reach storage elsewhere (e.g. a phone on the LAN). */
  publicEndpoint?: string;
  region: string;
  accessKeyId: string;
  secretAccessKey: string;
  bucket: string;
  forcePathStyle: boolean;
}

/** Any S3-compatible service: RustFS/MinIO locally, AWS S3 or another provider in production. */
export class S3ObjectStorage implements ObjectStorage {
  private readonly client: S3Client;
  private readonly signer: S3Client;

  constructor(private readonly config: S3StorageConfig) {
    const make = (endpoint: string) =>
      new S3Client({
        endpoint,
        region: config.region,
        forcePathStyle: config.forcePathStyle,
        // Newer SDKs add CRC checksums to every request by default; many S3-compatible
        // servers (RustFS, older MinIO, some providers) answer NotImplemented. Only send
        // them when the operation requires it, which AWS S3 accepts too.
        requestChecksumCalculation: 'WHEN_REQUIRED',
        responseChecksumValidation: 'WHEN_REQUIRED',
        credentials: {
          accessKeyId: config.accessKeyId,
          secretAccessKey: config.secretAccessKey,
        },
      });
    this.client = make(config.endpoint);
    // Signing is local (no network call), so a second client can sign for the public address.
    this.signer = config.publicEndpoint
      ? make(config.publicEndpoint)
      : this.client;
  }

  /** Creates the (private) bucket if it is missing. Used by tooling and tests. */
  async ensureBucket(
    bucket = this.config.bucket,
    timeoutMs = 5000,
  ): Promise<void> {
    try {
      await this.client.send(new HeadBucketCommand({ Bucket: bucket }), {
        abortSignal: AbortSignal.timeout(timeoutMs),
      });
    } catch (err) {
      if (
        (err as { $metadata?: { httpStatusCode?: number } }).$metadata
          ?.httpStatusCode !== 404
      ) {
        throw err;
      }
      await this.client.send(new CreateBucketCommand({ Bucket: bucket }), {
        abortSignal: AbortSignal.timeout(timeoutMs),
      });
    }
  }

  async put(key: string, body: Buffer, contentType: string): Promise<void> {
    await this.client.send(
      new PutObjectCommand({
        Bucket: this.config.bucket,
        Key: key,
        Body: body,
        ContentType: contentType,
        ContentLength: body.length,
      }),
    );
  }

  async delete(key: string): Promise<void> {
    await this.client.send(
      new DeleteObjectCommand({ Bucket: this.config.bucket, Key: key }),
    );
  }

  signedGetUrl(
    key: string,
    options: {
      expiresInSeconds: number;
      downloadName: string;
      contentType: string;
    },
  ): Promise<string> {
    return getSignedUrl(
      this.signer,
      new GetObjectCommand({
        Bucket: this.config.bucket,
        Key: key,
        ResponseContentType: options.contentType,
        ResponseContentDisposition: contentDisposition(options.downloadName),
      }),
      { expiresIn: options.expiresInSeconds },
    );
  }
}

/** `inline` so images and PDFs open in the viewer; RFC 5987 keeps non-ASCII names intact. */
export function contentDisposition(name: string): string {
  const ascii = name.replace(/[^\x20-\x7e]|["\\]/g, '_');
  return `inline; filename="${ascii}"; filename*=UTF-8''${encodeURIComponent(name)}`;
}
