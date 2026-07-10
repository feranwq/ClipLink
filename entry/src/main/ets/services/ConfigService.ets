import dataPreferences from '@ohos.data.preferences';
import { AppConfig, ServerConfig } from '../types/ApiTypes';

/** Persists the EasyLink endpoint, API key, and resolved logical channel identity. */
export class ConfigService {
  private static instance: ConfigService;
  private preferences: dataPreferences.Preferences | null = null;
  private config: AppConfig;
  private loadingPromise: Promise<AppConfig> | null = null;

  // Keep the old preferences file so existing ClipLink installs retain their URL and UI settings.
  private readonly PREFS_NAME = 'syncclipboard_config';
  private readonly KEY_SERVER_URL = 'server_url';
  private readonly KEY_API_KEY = 'api_key';
  private readonly KEY_RESOLVED_USER_ID = 'resolved_user_id';
  private readonly KEY_RESOLVED_CHANNEL_ID = 'resolved_channel_id';
  private readonly KEY_PLAN = 'resolved_plan';
  private readonly KEY_CLIENT_DEVICE_ID = 'client_device_id';
  private readonly KEY_POLLING_INTERVAL = 'polling_interval';
  private readonly KEY_THEME = 'theme';
  private readonly KEY_PREFER_PURE_BLACK_IN_DARK = 'prefer_pure_black_in_dark';
  private readonly KEY_HISTORY_SIZE = 'history_size';

  private constructor() {
    this.config = this.getDefaultConfig();
  }

  static getInstance(): ConfigService {
    if (!ConfigService.instance) {
      ConfigService.instance = new ConfigService();
    }
    return ConfigService.instance;
  }

  private getDefaultConfig(): AppConfig {
    return {
      server: {
        url: 'https://easylink.ntfy.top',
        apiKey: '',
        resolvedUserId: '',
        resolvedChannelId: '',
        plan: ''
      },
      clientDeviceId: this.createClientDeviceId(),
      pollingInterval: 5,
      theme: 'auto',
      preferPureBlackInDark: false,
      maxHistorySize: 100
    };
  }

  private createClientDeviceId(): string {
    return `harmony-${Date.now().toString(36)}-${Math.random().toString(36).slice(2, 12)}`;
  }

  private applyRuntimeConfig(config: AppConfig): void {
    AppStorage.setOrCreate('appTheme', config.theme);
    AppStorage.setOrCreate('preferPureBlackInDark', config.preferPureBlackInDark);
    AppStorage.setOrCreate('maxHistorySize', config.maxHistorySize);
  }

  private getAbilityContext(): Context {
    const context = AppStorage.get<Context>('abilityContext');
    if (!context) {
      throw new Error('Ability context is not initialized');
    }
    return context as Context;
  }

  async loadConfig(): Promise<AppConfig> {
    if (this.loadingPromise) {
      return this.loadingPromise;
    }

    this.loadingPromise = this.loadConfigInternal();
    try {
      return await this.loadingPromise;
    } finally {
      this.loadingPromise = null;
    }
  }

  private async loadConfigInternal(): Promise<AppConfig> {
    try {
      if (!this.preferences) {
        this.preferences = await dataPreferences.getPreferences(this.getAbilityContext(), this.PREFS_NAME);
      }

      const serverUrl = await this.preferences.get(
        this.KEY_SERVER_URL,
        'https://easylink.ntfy.top'
      ) as string;
      const apiKey = await this.preferences.get(this.KEY_API_KEY, '') as string;
      const resolvedUserId = await this.preferences.get(this.KEY_RESOLVED_USER_ID, '') as string;
      const resolvedChannelId = await this.preferences.get(this.KEY_RESOLVED_CHANNEL_ID, '') as string;
      const plan = await this.preferences.get(this.KEY_PLAN, '') as string;
      let clientDeviceId = await this.preferences.get(this.KEY_CLIENT_DEVICE_ID, '') as string;
      if (!clientDeviceId) {
        clientDeviceId = this.createClientDeviceId();
        await this.preferences.put(this.KEY_CLIENT_DEVICE_ID, clientDeviceId);
        await this.preferences.flush();
      }
      const pollingInterval = await this.preferences.get(this.KEY_POLLING_INTERVAL, 5) as number;
      const theme = await this.preferences.get(this.KEY_THEME, 'auto') as string;
      const preferPureBlackInDark = await this.preferences.get(
        this.KEY_PREFER_PURE_BLACK_IN_DARK,
        false
      ) as boolean;
      const historySize = await this.preferences.get(this.KEY_HISTORY_SIZE, 100) as number;

      this.config = {
        server: {
          url: this.normalizeServerUrl(serverUrl),
          apiKey: apiKey.trim(),
          resolvedUserId: resolvedUserId.trim(),
          resolvedChannelId: resolvedChannelId.trim(),
          plan: plan.trim()
        },
        clientDeviceId: clientDeviceId,
        pollingInterval: pollingInterval,
        theme: theme as 'light' | 'dark' | 'auto',
        preferPureBlackInDark: preferPureBlackInDark,
        maxHistorySize: historySize
      };
      this.applyRuntimeConfig(this.config);
      return this.config;
    } catch (error) {
      console.error('[ConfigService] loadConfig error:', JSON.stringify(error));
      this.applyRuntimeConfig(this.config);
      return this.config;
    }
  }

  async saveConfig(config: AppConfig): Promise<void> {
    try {
      if (!this.preferences) {
        this.preferences = await dataPreferences.getPreferences(this.getAbilityContext(), this.PREFS_NAME);
      }

      const normalized: AppConfig = {
        server: {
          url: this.normalizeServerUrl(config.server.url),
          apiKey: config.server.apiKey.trim(),
          resolvedUserId: config.server.resolvedUserId?.trim() || '',
          resolvedChannelId: config.server.resolvedChannelId?.trim() || '',
          plan: config.server.plan?.trim() || ''
        },
        clientDeviceId: config.clientDeviceId || this.createClientDeviceId(),
        pollingInterval: config.pollingInterval,
        theme: config.theme,
        preferPureBlackInDark: config.preferPureBlackInDark,
        maxHistorySize: config.maxHistorySize
      };

      await this.preferences.put(this.KEY_SERVER_URL, normalized.server.url);
      await this.preferences.put(this.KEY_API_KEY, normalized.server.apiKey);
      await this.preferences.put(this.KEY_RESOLVED_USER_ID, normalized.server.resolvedUserId || '');
      await this.preferences.put(this.KEY_RESOLVED_CHANNEL_ID, normalized.server.resolvedChannelId || '');
      await this.preferences.put(this.KEY_PLAN, normalized.server.plan || '');
      await this.preferences.put(this.KEY_CLIENT_DEVICE_ID, normalized.clientDeviceId);
      await this.preferences.put(this.KEY_POLLING_INTERVAL, normalized.pollingInterval);
      await this.preferences.put(this.KEY_THEME, normalized.theme);
      await this.preferences.put(this.KEY_PREFER_PURE_BLACK_IN_DARK, normalized.preferPureBlackInDark);
      await this.preferences.put(this.KEY_HISTORY_SIZE, normalized.maxHistorySize);
      await this.preferences.flush();

      this.config = normalized;
      this.applyRuntimeConfig(this.config);
    } catch (error) {
      console.error('[ConfigService] saveConfig error:', JSON.stringify(error));
      throw new Error('Failed to save config');
    }
  }

  getConfig(): AppConfig {
    return this.config;
  }

  async updateServerConfig(server: ServerConfig): Promise<void> {
    await this.saveConfig({
      server: server,
      clientDeviceId: this.config.clientDeviceId,
      pollingInterval: this.config.pollingInterval,
      theme: this.config.theme,
      preferPureBlackInDark: this.config.preferPureBlackInDark,
      maxHistorySize: this.config.maxHistorySize
    });
  }

  getHistoryScope(): string {
    const server = this.config.server;
    const origin = this.normalizeServerUrl(server.url).toLowerCase();
    if (server.resolvedUserId && server.resolvedChannelId) {
      return `official|${origin}|${server.resolvedUserId}|${server.resolvedChannelId}`;
    }
    return `official-pending|${origin}|${this.fingerprint(server.apiKey)}`;
  }

  private normalizeServerUrl(value: string): string {
    const trimmed = value.trim();
    return (trimmed || 'https://easylink.ntfy.top').replace(/\/+$/, '');
  }

  private fingerprint(value: string): string {
    let hash = 2166136261;
    for (let i = 0; i < value.length; i++) {
      hash ^= value.charCodeAt(i);
      hash = Math.imul(hash, 16777619);
    }
    return (hash >>> 0).toString(16).padStart(8, '0');
  }
}
