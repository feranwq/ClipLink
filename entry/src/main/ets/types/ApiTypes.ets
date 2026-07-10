export type ClipboardContentType = 'Text' | 'Image' | 'File' | 'Group';

export interface MultipartField {
  key: string;
  value: string;
}

/** Current clipboard DTO returned by EasyLink's compatibility endpoint. */
export interface ProfileDto {
  type: ClipboardContentType;
  hash: string;
  contentId?: string;
  serverRevision?: number;
  sourceDeviceId?: string;
  updatedAt?: string;
  text: string;
  hasData: boolean;
  dataName?: string;
  size: number;
}

export interface HistoryRecordDto {
  hash: string;
  type: 'Text' | 'Image' | 'File';
  text?: string;
  createTime?: string;
  lastModified?: string;
  lastAccessed?: string;
  starred?: boolean;
  pinned?: boolean;
  size?: number;
  hasData?: boolean;
  version?: number;
  isDeleted?: boolean;
}

export interface HistoryQueryParams {
  page?: number;
  before?: string;
  after?: string;
  modifiedAfter?: string;
  types?: string;
  searchText?: string;
  starred?: boolean;
  sortByLastAccessed?: boolean;
}

export interface AccountUsageDto {
  generatedAt: string;
  userId: string;
  channelId: string;
  aggregatedByUser: boolean;
  plan?: string;
  entitlementVersion?: string;
  summary?: UsageSummaryDto;
  quota?: UsageQuotaDto;
}

export interface UsageSummaryDto {
  deviceCount: number;
  uploadCountToday: number;
  downloadCountToday: number;
  storageBytes: number;
  uploadBytesToday: number;
  downloadBytesToday: number;
  trafficBytesToday: number;
}

export interface UsageQuotaDto {
  storageBytesLimit?: number;
  storageBytesRemaining?: number;
  dailyUploadBytesLimit?: number;
  dailyUploadBytesRemaining?: number;
}

export interface ObjectStorageUploadTicketDto {
  directUploadEnabled: boolean;
  objectKey?: string;
  uploadUrl?: string;
  method?: string;
  headers?: Record<string, string>;
  expiresAt?: string;
}

export interface ObjectStorageUploadTicketRequest {
  fileName: string;
  contentType: string;
  contentLength: number;
  sha256?: string;
}

export interface ObjectStorageUploadCompleteRequest {
  objectKey: string;
  contentLength: number;
  sha256?: string;
}

export interface ObjectStorageDownloadTicketDto {
  directDownloadEnabled: boolean;
  objectKey?: string;
  downloadUrl?: string;
  method?: string;
  headers?: Record<string, string>;
  expiresAt?: string;
  proxyAllowed?: boolean;
}

export interface ObjectStorageDownloadTicketRequest {
  fileName?: string;
  profileId?: string;
  objectKey?: string;
}

export interface ServerConfig {
  url: string;
  apiKey: string;
  resolvedUserId?: string;
  resolvedChannelId?: string;
  plan?: string;
}

export interface AppConfig {
  server: ServerConfig;
  clientDeviceId: string;
  pollingInterval: number;
  theme: 'light' | 'dark' | 'auto';
  preferPureBlackInDark: boolean;
  maxHistorySize: number;
}
