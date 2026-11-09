import { Global, Module } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { OBJECT_STORAGE } from './object-storage';
import { S3ObjectStorage } from './s3-object-storage';

/** Builds the S3 client from the validated config (env.validation.ts). */
export function storageFromConfig(config: ConfigService): S3ObjectStorage {
  return new S3ObjectStorage({
    endpoint: config.getOrThrow<string>('S3_ENDPOINT'),
    publicEndpoint: config.get<string>('S3_PUBLIC_ENDPOINT') || undefined,
    region: config.get<string>('S3_REGION', 'us-east-1'),
    accessKeyId: config.getOrThrow<string>('S3_ACCESS_KEY'),
    secretAccessKey: config.getOrThrow<string>('S3_SECRET_KEY'),
    bucket: config.getOrThrow<string>('S3_BUCKET'),
    // Validated config gives a boolean; a raw env gives "true"/"false". The SDK needs a real boolean.
    forcePathStyle: String(config.get('S3_FORCE_PATH_STYLE', true)) !== 'false',
  });
}

@Global()
@Module({
  providers: [
    {
      provide: OBJECT_STORAGE,
      inject: [ConfigService],
      useFactory: storageFromConfig,
    },
  ],
  exports: [OBJECT_STORAGE],
})
export class StorageModule {}
