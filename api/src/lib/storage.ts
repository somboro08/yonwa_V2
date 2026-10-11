import { S3Client, PutObjectCommand, GetObjectCommand, HeadObjectCommand } from '@aws-sdk/client-s3';
import { getSignedUrl } from '@aws-sdk/s3-request-presigner';
import { config } from '../config';
import { ApiError } from './errors';

const client = config.s3Configured ? new S3Client({
  region: config.S3_REGION,
  endpoint: config.S3_ENDPOINT,
  forcePathStyle: true,
  credentials: { accessKeyId: config.S3_ACCESS_KEY_ID, secretAccessKey: config.S3_SECRET_ACCESS_KEY },
}) : null;

export async function signedUpload(bucket: string, key: string, contentType: string, size: number, isPrivate: boolean, expiresIn = 300) {
  if (!client) throw new ApiError(503, 'STORAGE_NOT_CONFIGURED', 'Le stockage de fichiers est temporairement indisponible.');
  const physicalBucket = isPrivate ? config.S3_PRIVATE_BUCKET : config.S3_PUBLIC_BUCKET;
  const uploadUrl = await getSignedUrl(client, new PutObjectCommand({ Bucket: physicalBucket, Key: key, ContentType: contentType, ContentLength: size }), { expiresIn });
  return { uploadUrl, publicUrl: !isPrivate && config.S3_PUBLIC_BASE_URL ? `${config.S3_PUBLIC_BASE_URL.replace(/\/$/, '')}/${key.split('/').map(encodeURIComponent).join('/')}` : null };
}

export async function signedDownload(key: string, expiresIn = 900) {
  if (!client) throw new ApiError(503, 'STORAGE_NOT_CONFIGURED', 'Le stockage de fichiers est temporairement indisponible.');
  return getSignedUrl(client, new GetObjectCommand({ Bucket: config.S3_PRIVATE_BUCKET, Key: key }), { expiresIn });
}

export async function publicObjectUrl(key: string) {
  if (config.S3_PUBLIC_BASE_URL) return `${config.S3_PUBLIC_BASE_URL.replace(/\/$/, '')}/${key.split('/').map(encodeURIComponent).join('/')}`;
  if (!client) throw new ApiError(503, 'STORAGE_NOT_CONFIGURED', 'Le stockage de fichiers est temporairement indisponible.');
  return getSignedUrl(client, new GetObjectCommand({ Bucket: config.S3_PUBLIC_BUCKET, Key: key }), { expiresIn: 604_800 });
}

export async function inspectObject(key: string, isPrivate: boolean) {
  if (!client) throw new ApiError(503, 'STORAGE_NOT_CONFIGURED', 'Le stockage de fichiers est temporairement indisponible.');
  const result = await client.send(new HeadObjectCommand({ Bucket: isPrivate ? config.S3_PRIVATE_BUCKET : config.S3_PUBLIC_BUCKET, Key: key }));
  return { size: result.ContentLength ?? 0, contentType: result.ContentType ?? '' };
}

export function objectKey(logicalBucket: string, ownerId: string, filename: string) {
  const safeBucket = logicalBucket.toLowerCase().replace(/[^a-z0-9-]/g, '');
  return `${safeBucket}/${ownerId}/${filename}`;
}
