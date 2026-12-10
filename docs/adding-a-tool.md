# 新增工具规范

本仓库用统一的 `tool.json` 描述一个工具依赖哪些外部组件，由 `scripts/install.ps1` 负责下载、校验、解压和部署。

## 目录约定

```text
tools/<name>/
├─ tool.json        # 必需，组件清单
├─ README.md        # 建议，工具说明
└─ scripts/         # 可选，需要复制到安装目录的脚本
```

新增工具的最小步骤：

1. 创建 `tools/<name>/tool.json`；
2. 把需要随工具分发的脚本放进 `tools/<name>/scripts/`；
3. 执行安装测试：

```bat
scripts\install.bat <name> -Target %TEMP%\test-<name> -SmokeTest
```

4. 在根 `README.md` 的工具表中登记；
5. 确认 `git status` 中没有二进制、模型或缓存文件。

## tool.json 字段

### 顶层

| 字段 | 必填 | 说明 |
| --- | --- | --- |
| `name` | 是 | 工具标识，与目录名一致 |
| `displayName` | 是 | 展示名称 |
| `version` | 是 | 工具清单版本，便于追踪 |
| `defaultDir` | 是 | 未指定 `-Target` 时，安装到 `%USERPROFILE%\Tools\<defaultDir>` |
| `components` | 是 | 组件数组 |
| `scripts` | 否 | 需要复制到 `<Target>\scripts` 的文件名数组 |
| `smokeTest` | 否 | `{ "exe": "bin\\xxx.exe", "args": "--help" }` |

### components[]

| 字段 | 必填 | 适用 kind | 说明 |
| --- | --- | --- | --- |
| `name` | 是 | 全部 | 组件名称 |
| `kind` | 是 | 全部 | `file`、`zip`、`zip-single` |
| `version` | 是 | 全部 | 组件版本 |
| `fileName` | 是 | 全部 | 下载缓存文件名，建议带版本号 |
| `sha256` | 是 | 全部 | 文件 SHA256，大小写不敏感 |
| `urls` | 是 | 全部 | 下载地址数组，按顺序尝试 |
| `dest` | 是 | 全部 | 相对安装根的落点：文件路径或目录 |
| `extractDir` | 否 | `zip` | 解压后要进入的子目录 |
| `include` | 否 | `zip` | 需要复制的文件通配符数组 |
| `match` | 否 | `zip-single` | 从压缩包中挑选单个文件的通配符 |

## kind 说明

### file

直接下载为文件。

```json
{
  "name": "yt-dlp",
  "kind": "file",
  "version": "2026.12.06",
  "fileName": "yt-dlp-2026.12.06.exe",
  "sha256": "<sha256>",
  "urls": ["https://..."],
  "dest": "bin/yt-dlp.exe"
}
```

### zip

下载 zip 后解压，按 `include` 复制文件。

```json
{
  "name": "whisper.cpp",
  "kind": "zip",
  "version": "1.9.2",
  "fileName": "whisper-bin-x64-1.9.2.zip",
  "sha256": "<sha256>",
  "urls": ["https://..."],
  "extractDir": "Release",
  "include": ["whisper-cli.exe", "whisper.dll", "ggml*.dll"],
  "dest": "bin"
}
```

### zip-single

压缩包中只取一个文件，常用于 wheel、单文件发行包。

```json
{
  "name": "ffmpeg",
  "kind": "zip-single",
  "version": "9.0.2",
  "fileName": "imageio_ffmpeg-0.8.2-py3-none-win_amd64.whl",
  "sha256": "<sha256>",
  "urls": ["https://..."],
  "match": "ffmpeg-win-x86_64-*.exe",
  "dest": "bin/ffmpeg.exe"
}
```

## 校验值获取

```powershell
Get-FileHash .\file.zip -Algorithm SHA256
```

下载后先确认文件可用，再记录哈希。

## 镜像策略

- `urls` 第一项放本仓库 Release 的自托管副本（tag `assets-v1`），保证上游消失后仍可安装；
- 第二项放上游官方地址，第三项放镜像（gh-proxy / hf-mirror / 清华 PyPI）；
- `huggingface.co` 这类带分支的地址必须改用固定 commit，例如 `resolve/<commit-sha>/file`，否则上游更新会让哈希校验失败；
- 安装器会逐个尝试，任一成功且哈希匹配即停止；
- 哈希以本仓库记录为准，不信任镜像返回的校验信息。

## 测试清单

1. 删除 `vendor\downloads` 后能完整安装；
2. 断网再次运行，能命中缓存；
3. 篡改缓存文件后，安装器能发现哈希不匹配并重新下载；
4. `-Target` 带空格路径可正常安装；
5. `-SmokeTest` 通过；
6. 安装目录中没有多余文件。

## 注意事项

- 不要提交 `*.exe`、`*.dll`、`*.bin`、`*.whl`、`*.zip`；
- 组件文件名不要使用系统敏感名称；
- 工具脚本用相对路径定位安装根，避免依赖固定盘符；
- 安装器只支持 Windows PowerShell 5.1，不要使用 PS7 专属语法。
