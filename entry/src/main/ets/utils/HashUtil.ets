import cryptoFramework from '@ohos.security.cryptoFramework';

/** EasyLink-compatible SHA-256 helpers. */
export class HashUtil {
  static async calculateTextHash(text: string): Promise<string> {
    return await HashUtil.calculateBytesHash(new Uint8Array(HashUtil.stringToBytes(text)));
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

  /** Encode UTF-16 ArkTS strings as standards-compliant UTF-8, including surrogate pairs. */
  private static stringToBytes(str: string): number[] {
    const bytes: number[] = [];
    for (let i = 0; i < str.length; i++) {
      let code = str.charCodeAt(i);
      if (code >= 0xD800 && code <= 0xDBFF && i + 1 < str.length) {
        const low = str.charCodeAt(i + 1);
        if (low >= 0xDC00 && low <= 0xDFFF) {
          code = 0x10000 + ((code - 0xD800) << 10) + (low - 0xDC00);
          i += 1;
        }
      }

      if (code <= 0x7F) {
        bytes.push(code);
      } else if (code <= 0x7FF) {
        bytes.push(0xC0 | (code >> 6));
        bytes.push(0x80 | (code & 0x3F));
      } else if (code <= 0xFFFF) {
        bytes.push(0xE0 | (code >> 12));
        bytes.push(0x80 | ((code >> 6) & 0x3F));
        bytes.push(0x80 | (code & 0x3F));
      } else {
        bytes.push(0xF0 | (code >> 18));
        bytes.push(0x80 | ((code >> 12) & 0x3F));
        bytes.push(0x80 | ((code >> 6) & 0x3F));
        bytes.push(0x80 | (code & 0x3F));
      }
    }
    return bytes;
  }

  private static bytesToHex(bytes: Uint8Array): string {
    return Array.from(bytes)
      .map((value: number) => value.toString(16).padStart(2, '0'))
      .join('');
  }
}
