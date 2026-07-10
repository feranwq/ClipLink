import cryptoFramework from '@ohos.security.cryptoFramework';
import { buffer } from '@kit.ArkTS';

/** EasyLink-compatible SHA-256 helpers. */
export class HashUtil {
  static async calculateTextHash(text: string): Promise<string> {
    const encoded = buffer.from(text, 'utf-8');
    const bytes = new Uint8Array(encoded.buffer, encoded.byteOffset, encoded.length);
    return await HashUtil.calculateBytesHash(bytes);
  }

  static async calculateBufferHash(buffer: ArrayBuffer): Promise<string> {
    return await HashUtil.calculateBytesHash(new Uint8Array(buffer));
  }

  static async calculateFileProfileHash(fileName: string, buffer: ArrayBuffer): Promise<string> {
    const contentHash = await HashUtil.calculateBufferHash(buffer);
    return await HashUtil.calculateTextHash(`${fileName}|${contentHash.toUpperCase()}`);
  }

  private static async calculateBytesHash(bytes: Uint8Array): Promise<string> {
    try {
      const mdAlgorithm = cryptoFramework.createMd('SHA256');
      const data: cryptoFramework.DataBlob = { data: bytes };
      await mdAlgorithm.update(data);
      const result = await mdAlgorithm.digest();
      return HashUtil.bytesToHex(new Uint8Array(result.data)).toUpperCase();
    } catch (error) {
      console.error('[HashUtil] SHA256 error:', JSON.stringify(error));
      throw new Error('Failed to calculate SHA256');
    }
  }

  private static bytesToHex(bytes: Uint8Array): string {
    return Array.from(bytes)
      .map((value: number) => value.toString(16).padStart(2, '0'))
      .join('');
  }
}
