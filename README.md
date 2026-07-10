# EasyLink for HarmonyOS

这是 EasyLink 的 HarmonyOS / ArkTS / Stage Model 客户端。工程由 ClipLink 适配而来，现已使用本仓库当前的 EasyLink API Key、channel 作用域和对象存储传输协议，不再使用旧的 Basic Auth 配置模型。

## 已适配能力

- 使用 `server URL + API Key` 连接 EasyLink
- 通过 `GET /api/account/usage` 校验 API Key，并解析 `userId + channelId`
- 当前剪贴板文本上传、下载
- 当前剪贴板图片 PNG 编码、上传、下载
- EasyLink 历史记录分页同步
- 本地历史按 `server + userId + channelId` 隔离；同一 channel 的多把 Key 共用缓存
- 图片历史按需下载：只有点击复制或保存时才下载二进制内容
- 前台轮询自动同步；远端内容未变化时不会重复写入系统剪贴板
- Light / Dark / Auto 主题与本地偏好持久化

当前 HarmonyOS 客户端尚未实现文件/文件组剪贴板的上传与落盘；遇到这两种当前态时会给出明确提示。文本和图片是本次适配后完整支持的同步类型。

## 连接 EasyLink

1. 在 EasyLink SaaS 或自部署账号系统中创建一把绑定到目标 channel 的 API Key。
2. 打开 Settings。
3. 填写 EasyLink Server URL。官方服务默认是 `https://easylink.ntfy.top`。
4. 填写 API Key，点击 **Verify & Save**。
5. 客户端会调用 `/api/account/usage` 验证凭据；验证成功后显示解析出的 User、Channel 和 Plan。

客户端使用：

```http
Authorization: Bearer <api-key>
```

API Key 只发送给配置的 EasyLink Server；对象存储的预签名 URL 使用独立的无认证请求，不会携带 EasyLink Bearer Token。

## EasyLink 接口

客户端当前依赖以下服务端契约：

- `GET /api/account/usage`
- `GET /SyncClipboard.json`
- `PUT /SyncClipboard.json`
- `POST /api/history/query`
- `GET /api/history/{profileId}/data`
- `POST /api/storage/upload-ticket`
- `POST /api/storage/upload-complete`
- `POST /api/storage/download-ticket`
- `PUT /file/{fileName}`（服务端未启用对象直传时的兼容回退）

`/SyncClipboard.json` 是 EasyLink 当前仍保留的兼容路由名称；认证、数据目录、历史与实时状态都由服务端按 `userId + channelId` 隔离。

## 项目结构

```text
AppScope/                        应用级资源
entry/src/main/ets/entryability  HarmonyOS 入口能力
entry/src/main/ets/pages/        Home / History / Settings
entry/src/main/ets/services/     EasyLink API、本地配置、历史缓存、轮询
entry/src/main/ets/types/        EasyLink DTO
entry/src/main/ets/utils/        主题、剪贴板、图片、哈希工具
entry/src/main/resources/        模块资源与本地化文案
```

## 构建与运行

### 环境

- HarmonyOS / OpenHarmony SDK API 20
- DevEco Studio 5.x
- 已配置本地签名

提交到仓库的是安全模板 `build-profile.template.json5`。首次本地构建前：

```bash
cp build-profile.template.json5 build-profile.local.json5
```

将 `build-profile.local.json5` 替换为本机签名材料，然后运行：

```bash
./scripts/hvigorw-local.sh assembleHap --mode module -p module=entry@default -p product=default -p buildMode=debug
```

安装和启动：

```bash
hdc install -r entry/build/default/outputs/default/entry-default-signed.hap
hdc shell aa start -a EntryAbility -b com.xiebaiyuan.syncclipboard.harmony
```

为了让已有 ClipLink 安装可以原位升级，本次适配保留原 bundle id `com.xiebaiyuan.syncclipboard.harmony`；应用显示名与协议实现均已切换为 EasyLink。

## 安全与同步说明

- API Key 保存在 HarmonyOS Preferences 中，不写入日志。
- 本地历史数据库只缓存 metadata，不持久化下载的图片内容。
- 对象直传 PUT 成功后，`upload-complete` 失败不会回退到 legacy 上传，避免重复对象和重复流量计费。
- API Key/额度/协议类 4xx 错误不会被兼容回退掩盖。
- 自动同步仅在应用前台运行，进入后台会停止轮询。

## 测试

不依赖 DevEco 的脚本测试：

```bash
node --test test/*.test.cjs
```

完整 ArkTS 编译请使用上述 hvigor 包装脚本。

## License

本项目采用 MIT License，详见 [LICENSE](./LICENSE)。
