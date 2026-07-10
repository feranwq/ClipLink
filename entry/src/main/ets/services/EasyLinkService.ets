import { HttpClient, HttpError } from './HttpClient';
import {
  AccountUsageDto,
  HistoryQueryParams,
  HistoryRecordDto,
  MultipartField,
  ObjectStorageDownloadTicketRequest,
  ObjectStorageDownloadTicketDto,
  ObjectStorageUploadCompleteRequest,
  ObjectStorageUploadTicketRequest,
  ObjectStorageUploadTicketDto,
  ProfileDto
} from '../types/ApiTypes';
import { HashUtil } from '../utils/HashUtil';
import { buffer } from '@kit.ArkTS';

/** Client for the current EasyLink API-key and channel-scoped server contract. */
export class EasyLinkService {
  private httpClient: HttpClient;
  private clientDeviceId: string;

  constructor(baseUrl: string, apiKey: string, clientDeviceId: string = '') {
    this.httpClient = new HttpClient(baseUrl, apiKey);
    this.clientDeviceId = clientDeviceId;
  }

  updateConfig(baseUrl: string, apiKey: string, clientDeviceId: string = ''): void {
    this.httpClient.setBaseUrl(baseUrl);
    this.httpClient.setApiKey(apiKey);
    this.clientDeviceId = clientDeviceId;
  }

  async getAccountUsage(): Promise<AccountUsageDto> {
    return await this.httpClient.get<AccountUsageDto>('/api/account/usage');
  }

  async getProfile(): Promise<ProfileDto> {
    return await this.httpClient.get<ProfileDto>('/SyncClipboard.json');
  }

  async putProfile(profile: ProfileDto): Promise<void> {
    await this.httpClient.put('/SyncClipboard.json', profile);
  }

  async queryHistory(params?: HistoryQueryParams): Promise<HistoryRecordDto[]> {
    return await this.httpClient.postMultipart<HistoryRecordDto[]>(
      '/api/history/query',
      this.buildFormFields(params)
    );
  }

  async queryHistoryPage(page: number): Promise<HistoryRecordDto[]> {
    return await this.queryHistory({ page: page, sortByLastAccessed: true });
  }

  async queryHistoryPages(limit: number): Promise<HistoryRecordDto[]> {
    const merged: HistoryRecordDto[] = [];
    const seen = new Set<string>();
    let page = 1;

    while (merged.length < limit) {
      const pageRecords = await this.queryHistoryPage(page);
      if (pageRecords.length === 0) {
        break;
      }
      let added = 0;
      for (const record of pageRecords) {
        const key = `${record.type}-${record.hash}`;
        if (!seen.has(key)) {
          seen.add(key);
          merged.push(record);
          added += 1;
        }
        if (merged.length >= limit) {
          break;
        }
      }
      if (added === 0) {
        break;
      }
      page += 1;
    }
    return merged.slice(0, limit);
  }

  async getHistoryRecord(profileId: string): Promise<HistoryRecordDto> {
    return await this.httpClient.get<HistoryRecordDto>(`/api/history/${encodeURIComponent(profileId)}`);
  }

  async uploadTextContent(text: string): Promise<ProfileDto> {
    const hash = await HashUtil.calculateTextHash(text);
    const profile: ProfileDto = {
      type: 'Text',
      text: text,
      hash: hash,
      hasData: false,
      size: text.length,
      sourceDeviceId: this.clientDeviceId
    };
    await this.putProfile(profile);
    return profile;
  }

  async uploadImageContent(
    data: ArrayBuffer,
    fileName: string,
    contentType: string = 'image/png'
  ): Promise<ProfileDto> {
    const hash = await HashUtil.calculateFileProfileHash(fileName, data);
    await this.uploadTransferData(fileName, data, contentType);
    const profile: ProfileDto = {
      type: 'Image',
      hash: hash,
      text: fileName,
      hasData: true,
      dataName: fileName,
      size: data.byteLength,
      sourceDeviceId: this.clientDeviceId
    };
    await this.putProfile(profile);
    return profile;
  }

  async downloadHistoryText(profileId: string): Promise<string> {
    const data = await this.downloadHistoryBinary(profileId);
    return buffer.from(data).toString('utf-8');
  }

  async downloadHistoryBinary(profileId: string): Promise<ArrayBuffer> {
    const encodedProfileId = encodeURIComponent(profileId);
    try {
      const request: ObjectStorageDownloadTicketRequest = { profileId: profileId };
      const ticket = await this.httpClient.post<ObjectStorageDownloadTicketDto>(
        '/api/storage/download-ticket',
        request
      );
      if (ticket.directDownloadEnabled && ticket.downloadUrl) {
        return await this.httpClient.getExternalArrayBuffer(ticket.downloadUrl, ticket.headers);
      }
    } catch (error) {
      if (error instanceof HttpError && error.statusCode !== 404 && error.statusCode < 500) {
        throw error;
      }
      console.info('[EasyLinkService] Direct download unavailable; using server proxy');
    }
    return await this.httpClient.getArrayBuffer(`/api/history/${encodedProfileId}/data`);
  }

  private async uploadTransferData(
    fileName: string,
    data: ArrayBuffer,
    contentType: string
  ): Promise<void> {
    let ticket: ObjectStorageUploadTicketDto | undefined = undefined;
    try {
      const request: ObjectStorageUploadTicketRequest = {
        fileName: fileName,
        contentType: contentType,
        contentLength: data.byteLength,
        sha256: await HashUtil.calculateBufferHash(data)
      };
      ticket = await this.httpClient.post<ObjectStorageUploadTicketDto>(
        '/api/storage/upload-ticket',
        request
      );
    } catch (error) {
      if (error instanceof HttpError && error.statusCode !== 404 && error.statusCode < 500) {
        throw error;
      }
      console.info('[EasyLinkService] Upload ticket unavailable; using server transfer');
    }

    if (ticket?.directUploadEnabled && ticket.uploadUrl && ticket.objectKey) {
      await this.httpClient.putExternalArrayBuffer(ticket.uploadUrl, data, contentType, ticket.headers);
      // Never fall back after the object PUT succeeds: completion is transactional/idempotent.
      const completeRequest: ObjectStorageUploadCompleteRequest = {
        objectKey: ticket.objectKey,
        contentLength: data.byteLength,
        sha256: await HashUtil.calculateBufferHash(data)
      };
      await this.httpClient.post<object>('/api/storage/upload-complete', completeRequest);
      return;
    }

    await this.httpClient.putArrayBuffer(
      `/file/${encodeURIComponent(fileName)}`,
      data,
      contentType
    );
  }

  private buildFormFields(params?: HistoryQueryParams): MultipartField[] {
    const fields: MultipartField[] = [];
    if (!params) {
      return fields;
    }
    if (params.page !== undefined) {
      fields.push({ key: 'Page', value: params.page.toString() });
    }
    if (params.before) {
      fields.push({ key: 'Before', value: params.before });
    }
    if (params.after) {
      fields.push({ key: 'After', value: params.after });
    }
    if (params.modifiedAfter) {
      fields.push({ key: 'ModifiedAfter', value: params.modifiedAfter });
    }
    if (params.types) {
      fields.push({ key: 'Types', value: params.types });
    }
    if (params.searchText) {
      fields.push({ key: 'SearchText', value: params.searchText });
    }
    if (params.starred !== undefined) {
      fields.push({ key: 'Starred', value: params.starred.toString() });
    }
    if (params.sortByLastAccessed !== undefined) {
      fields.push({ key: 'SortByLastAccessed', value: params.sortByLastAccessed.toString() });
    }
    return fields;
  }
}
