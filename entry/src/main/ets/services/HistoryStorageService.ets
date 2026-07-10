import relationalStore from '@ohos.data.relationalStore';
import { HistoryRecordDto } from '../types/ApiTypes';

/** Channel-scoped local metadata cache. Binary history data is downloaded only on user action. */
export class HistoryStorageService {
  private static instance: HistoryStorageService;
  private store: relationalStore.RdbStore | null = null;
  private initPromise: Promise<void> | null = null;
  private initError: Error | null = null;
  private readonly DB_NAME = 'EasyLinkHistory.db';
  private readonly TABLE_NAME = 'history_v2';

  private constructor() {}

  static getInstance(): HistoryStorageService {
    if (!HistoryStorageService.instance) {
      HistoryStorageService.instance = new HistoryStorageService();
    }
    return HistoryStorageService.instance;
  }

  private getAbilityContext(): Context {
    const context = AppStorage.get<Context>('abilityContext');
    if (!context) {
      throw new Error('Ability context is not initialized');
    }
    return context as Context;
  }

  async init(): Promise<void> {
    const config: relationalStore.StoreConfig = {
      name: this.DB_NAME,
      securityLevel: relationalStore.SecurityLevel.S1
    };

    try {
      this.initError = null;
      this.store = await relationalStore.getRdbStore(this.getAbilityContext(), config);
      await this.store.executeSql(`
        CREATE TABLE IF NOT EXISTS ${this.TABLE_NAME} (
          scope TEXT NOT NULL,
          profileHash TEXT NOT NULL,
          type TEXT NOT NULL,
          text TEXT,
          createTime TEXT,
          lastModified TEXT,
          lastAccessed TEXT,
          starred INTEGER DEFAULT 0,
          pinned INTEGER DEFAULT 0,
          size INTEGER DEFAULT 0,
          hasData INTEGER DEFAULT 0,
          version INTEGER DEFAULT 0,
          isDeleted INTEGER DEFAULT 0,
          PRIMARY KEY (scope, profileHash)
        )
      `);
      await this.store.executeSql(
        `CREATE INDEX IF NOT EXISTS idx_history_v2_scope_access ON ${this.TABLE_NAME} (scope, lastAccessed DESC)`
      );
    } catch (error) {
      console.error('[HistoryStorage] init error:', JSON.stringify(error));
      this.store = null;
      throw error instanceof Error ? error : new Error(String(error));
    }
  }

  private async ensureStore(): Promise<relationalStore.RdbStore> {
    if (this.initError) {
      throw this.initError;
    }
    if (!this.store) {
      if (!this.initPromise) {
        this.initPromise = this.init()
          .then(() => {
            this.initError = null;
          })
          .catch((error: Error | Object | string) => {
            this.initError = error instanceof Error ? error : new Error(String(error));
            throw this.initError;
          })
          .finally(() => {
            this.initPromise = null;
          });
      }
      await this.initPromise;
    }
    if (!this.store) {
      throw this.initError || new Error('History database is unavailable');
    }
    return this.store;
  }

  async upsertRecord(scope: string, record: HistoryRecordDto): Promise<void> {
    const store = await this.ensureStore();
    const valueBucket: relationalStore.ValuesBucket = {
      scope: scope,
      profileHash: `${record.type}-${record.hash}`,
      type: record.type,
      text: record.text || '',
      createTime: record.createTime || new Date().toISOString(),
      lastModified: record.lastModified || new Date().toISOString(),
      lastAccessed: record.lastAccessed || new Date().toISOString(),
      starred: record.starred ? 1 : 0,
      pinned: record.pinned ? 1 : 0,
      size: record.size || 0,
      hasData: record.hasData ? 1 : 0,
      version: record.version || 0,
      isDeleted: record.isDeleted ? 1 : 0
    };
    await store.insert(
      this.TABLE_NAME,
      valueBucket,
      relationalStore.ConflictResolution.ON_CONFLICT_REPLACE
    );
  }

  async queryRecords(scope: string, limit: number = 50, offset: number = 0): Promise<HistoryRecordDto[]> {
    try {
      const store = await this.ensureStore();
      const predicates = new relationalStore.RdbPredicates(this.TABLE_NAME);
      predicates.equalTo('scope', scope);
      predicates.equalTo('isDeleted', 0);
      predicates.orderByDesc('lastAccessed');
      predicates.limitAs(limit);
      if (offset > 0) {
        predicates.offsetAs(offset);
      }

      const resultSet = await store.query(predicates);
      const records: HistoryRecordDto[] = [];
      try {
        while (resultSet.goToNextRow()) {
          const profileHash = resultSet.getString(resultSet.getColumnIndex('profileHash'));
          const hashParts = profileHash.split('-');
          records.push({
            hash: hashParts.slice(1).join('-'),
            type: resultSet.getString(resultSet.getColumnIndex('type')) as 'Text' | 'Image' | 'File',
            text: resultSet.getString(resultSet.getColumnIndex('text')),
            createTime: resultSet.getString(resultSet.getColumnIndex('createTime')),
            lastModified: resultSet.getString(resultSet.getColumnIndex('lastModified')),
            lastAccessed: resultSet.getString(resultSet.getColumnIndex('lastAccessed')),
            starred: resultSet.getLong(resultSet.getColumnIndex('starred')) === 1,
            pinned: resultSet.getLong(resultSet.getColumnIndex('pinned')) === 1,
            size: resultSet.getLong(resultSet.getColumnIndex('size')),
            hasData: resultSet.getLong(resultSet.getColumnIndex('hasData')) === 1,
            version: resultSet.getLong(resultSet.getColumnIndex('version')),
            isDeleted: false
          });
        }
      } finally {
        resultSet.close();
      }
      return records;
    } catch (error) {
      console.error('[HistoryStorage] queryRecords error:', JSON.stringify(error));
      return [];
    }
  }

  async deleteRecord(scope: string, profileHash: string): Promise<void> {
    const store = await this.ensureStore();
    const predicates = new relationalStore.RdbPredicates(this.TABLE_NAME);
    predicates.equalTo('scope', scope);
    predicates.equalTo('profileHash', profileHash);
    await store.delete(predicates);
  }

  async clearAll(scope: string): Promise<void> {
    const store = await this.ensureStore();
    const predicates = new relationalStore.RdbPredicates(this.TABLE_NAME);
    predicates.equalTo('scope', scope);
    await store.delete(predicates);
  }
}
