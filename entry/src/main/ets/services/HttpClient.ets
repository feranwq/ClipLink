import http from '@ohos.net.http';
import { BusinessError } from '@kit.BasicServicesKit';
import { MultipartField } from '../types/ApiTypes';

export class HttpError extends Error {
  readonly statusCode: number;
  readonly responseBody: string;

  constructor(statusCode: number, responseBody: string) {
    super(`HTTP ${statusCode}${responseBody ? `: ${responseBody}` : ''}`);
    this.name = 'HttpError';
    this.statusCode = statusCode;
    this.responseBody = responseBody;
  }
}

/** HTTP wrapper for authenticated EasyLink APIs and unauthenticated presigned object URLs. */
export class HttpClient {
  private baseUrl: string = '';
  private apiKey: string = '';

  constructor(baseUrl?: string, apiKey?: string) {
    if (baseUrl) {
      this.setBaseUrl(baseUrl);
    }
    if (apiKey) {
      this.setApiKey(apiKey);
    }
  }

  setBaseUrl(url: string): void {
    this.baseUrl = url.trim().replace(/\/+$/, '');
  }

  setApiKey(apiKey: string): void {
    this.apiKey = apiKey.trim();
  }

  private parseJson<T>(json: string): T {
    return JSON.parse(json) as T;
  }

  private buildHeaders(
    contentType: string = 'application/json',
    authenticated: boolean = true,
    extraHeaders?: Record<string, string>
  ): Record<string, string> {
    const headers: Record<string, string> = {};
    if (contentType) {
      headers['Content-Type'] = contentType;
    }
    if (authenticated && this.apiKey) {
      headers.Authorization = `Bearer ${this.apiKey}`;
    }
    headers['User-Agent'] = 'EasyLink-HarmonyOS';
    if (extraHeaders) {
      Object.keys(extraHeaders).forEach((key: string): void => {
        headers[key] = extraHeaders[key];
      });
    }
    return headers;
  }

  private resolveUrl(pathOrUrl: string): string {
    if (pathOrUrl.startsWith('http://') || pathOrUrl.startsWith('https://')) {
      return pathOrUrl;
    }
    const path = pathOrUrl.startsWith('/') ? pathOrUrl : `/${pathOrUrl}`;
    return `${this.baseUrl}${path}`;
  }

  private request(
    pathOrUrl: string,
    method: http.RequestMethod,
    body: string = '',
    contentType: string = 'application/json',
    authenticated: boolean = true,
    extraHeaders?: Record<string, string>
  ): Promise<string> {
    return new Promise((resolve, reject) => {
      const request = http.createHttp();
      const options: http.HttpRequestOptions = {
        method: method,
        header: this.buildHeaders(contentType, authenticated, extraHeaders),
        readTimeout: 30000,
        connectTimeout: 30000,
        expectDataType: http.HttpDataType.STRING
      };
      if (body.length > 0) {
        options.extraData = body;
      }

      request.request(this.resolveUrl(pathOrUrl), options, (err: BusinessError, data: http.HttpResponse) => {
        request.destroy();
        if (err) {
          reject(new Error(`REQUEST_${err.code}`));
          return;
        }

        const resultText = typeof data.result === 'string' ? data.result : JSON.stringify(data.result ?? '');
        if (data.responseCode < 200 || data.responseCode > 299) {
          reject(new HttpError(data.responseCode, resultText));
          return;
        }
        resolve(resultText);
      });
    });
  }

  private requestArrayBuffer(
    pathOrUrl: string,
    authenticated: boolean = true,
    extraHeaders?: Record<string, string>
  ): Promise<ArrayBuffer> {
    return new Promise((resolve, reject) => {
      const request = http.createHttp();
      const options: http.HttpRequestOptions = {
        method: http.RequestMethod.GET,
        header: this.buildHeaders('', authenticated, extraHeaders),
        readTimeout: 60000,
        connectTimeout: 30000,
        expectDataType: http.HttpDataType.ARRAY_BUFFER
      };

      request.request(this.resolveUrl(pathOrUrl), options, (err: BusinessError, data: http.HttpResponse) => {
        request.destroy();
        if (err) {
          reject(new Error(`REQUEST_${err.code}`));
          return;
        }
        if (data.responseCode < 200 || data.responseCode > 299) {
          reject(new HttpError(data.responseCode, ''));
          return;
        }
        if (data.result instanceof ArrayBuffer) {
          resolve(data.result);
          return;
        }
        reject(new Error('Unexpected binary response type'));
      });
    });
  }

  private requestArrayBufferUpload(
    pathOrUrl: string,
    dataBuffer: ArrayBuffer,
    contentType: string,
    authenticated: boolean,
    extraHeaders?: Record<string, string>
  ): Promise<void> {
    return new Promise((resolve, reject) => {
      const request = http.createHttp();
      const options: http.HttpRequestOptions = {
        method: http.RequestMethod.PUT,
        header: this.buildHeaders(contentType, authenticated, extraHeaders),
        readTimeout: 60000,
        connectTimeout: 30000,
        expectDataType: http.HttpDataType.STRING,
        extraData: dataBuffer
      };

      request.request(this.resolveUrl(pathOrUrl), options, (err: BusinessError, response: http.HttpResponse) => {
        request.destroy();
        if (err) {
          reject(new Error(`REQUEST_${err.code}`));
          return;
        }
        const body = typeof response.result === 'string' ? response.result : '';
        if (response.responseCode < 200 || response.responseCode > 299) {
          reject(new HttpError(response.responseCode, body));
          return;
        }
        resolve();
      });
    });
  }

  async get<T>(path: string): Promise<T> {
    const resultText = await this.request(path, http.RequestMethod.GET, '', '');
    return this.parseJson<T>(resultText);
  }

  async getText(path: string): Promise<string> {
    return await this.request(path, http.RequestMethod.GET, '', '');
  }

  async getArrayBuffer(path: string): Promise<ArrayBuffer> {
    return await this.requestArrayBuffer(path, true);
  }

  async getExternalArrayBuffer(url: string, headers?: Record<string, string>): Promise<ArrayBuffer> {
    return await this.requestArrayBuffer(url, false, headers);
  }

  async put(path: string, data: object): Promise<void> {
    await this.request(path, http.RequestMethod.PUT, JSON.stringify(data));
  }

  async putArrayBuffer(path: string, data: ArrayBuffer, contentType: string): Promise<void> {
    await this.requestArrayBufferUpload(path, data, contentType, true);
  }

  async putExternalArrayBuffer(
    url: string,
    data: ArrayBuffer,
    contentType: string,
    headers?: Record<string, string>
  ): Promise<void> {
    await this.requestArrayBufferUpload(url, data, contentType, false, headers);
  }

  async post<T>(path: string, data: object): Promise<T> {
    const resultText = await this.request(path, http.RequestMethod.POST, JSON.stringify(data));
    return this.parseJson<T>(resultText);
  }

  async postMultipart<T>(path: string, fields: MultipartField[]): Promise<T> {
    const boundary = `----EasyLink${Date.now()}${Math.random().toString(16).slice(2)}`;
    const body = this.buildMultipartBody(boundary, fields);
    const resultText = await this.request(
      path,
      http.RequestMethod.POST,
      body,
      `multipart/form-data; boundary=${boundary}`
    );
    return this.parseJson<T>(resultText || 'null');
  }

  private buildMultipartBody(boundary: string, fields: MultipartField[]): string {
    let body = '';
    fields.forEach((field: MultipartField): void => {
      if (field.value.includes(boundary)) {
        throw new Error(`Multipart field "${field.key}" contains boundary token`);
      }
      body += `--${boundary}\r\n`;
      body += `Content-Disposition: form-data; name="${field.key}"\r\n\r\n`;
      body += `${field.value}\r\n`;
    });
    body += `--${boundary}--\r\n`;
    return body;
  }
}
