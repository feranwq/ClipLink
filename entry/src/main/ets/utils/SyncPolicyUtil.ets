import { ClipboardContentType } from '../types/ApiTypes';

export const MAX_AUTOMATIC_TEXT_BYTES = 1 * 1024 * 1024;
export const MAX_AUTOMATIC_IMAGE_BYTES = 5 * 1024 * 1024;

/** Match the fixed EasyLink realtime policy; manual actions are handled by the caller. */
export function shouldAutomaticallyDownloadProfile(
  type: ClipboardContentType,
  hasData: boolean,
  size: number
): boolean {
  if (type === 'Text') {
    return !hasData || size <= MAX_AUTOMATIC_TEXT_BYTES;
  }

  if (type === 'Image') {
    return hasData && size <= MAX_AUTOMATIC_IMAGE_BYTES;
  }

  return false;
}

export function buildImageUploadFileName(
  timestampMillis: number,
  clientDeviceId: string,
  nonce: number
): string {
  const safeDeviceId = clientDeviceId.replace(/[^A-Za-z0-9_-]/g, '_');
  const devicePart = safeDeviceId.length > 0 ? safeDeviceId : 'device';
  return `Image_${timestampMillis}_${devicePart}_${nonce}.png`;
}
