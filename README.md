# Dev Toolbox

个人本地工具仓库。每个工具一个目录：**脚本与清单入库，二进制和模型由安装器按 URL + SHA256 拉取**，避免仓库膨胀。

## 工具列表

| 工具 | 说明 | 安装命令 |
| --- | --- | --- |
| [asr](tools/asr/README.md) | 离线语音转文字（whisper.cpp + ffmpeg + yt-dlp） | `scripts\install.bat asr` |

## 快速开始

要求：Windows 10/11、PowerShell 5.1+、`curl.exe`（系统自带）。

```bat
git clone https://github.com/Gzzzzhe/dev-toolbox.git
cd dev-toolbox
scripts\install.bat asr -Target D:\UserApp\toolkit\asr-toolkit
```

安装器会：

1. 读取 `tools/<name>/tool.json`；
2. 从多个镜像依次尝试下载组件到 `vendor\downloads`；
3. 校验 SHA256，不匹配则拒绝安装；
4. 解压并复制到目标目录；
5. 复制该工具的脚本，必要时执行冒烟测试。

不加 `-Target` 时，默认安装到 `%USERPROFILE%\Tools\<defaultDir>`。

## 给其他人使用

### 获取

三种方式任选：

1. clone 仓库（推荐）

```bat
git clone https://github.com/Gzzzzhe/dev-toolbox.git
cd dev-toolbox
```

2. 不装 Git：下载 <https://github.com/Gzzzzhe/dev-toolbox/archive/refs/heads/main.zip> 并解压

3. 已有组件文件：把哈希一致的文件放进 `vendor\downloads\`（文件名取 `tool.json` 的 `fileName`），安装器会直接命中缓存

### 安装

```bat
scripts\install.bat asr
```

默认装到 `%USERPROFILE%\Tools\asr-toolkit`。指定目录用 `-Target`，装完自检用 `-SmokeTest`：

```bat
scripts\install.bat asr -Target D:\Apps\asr-toolkit -SmokeTest
```

下载总量约 550 MB（模型占 487 MB），中断后重跑会续传。

### 使用

```bat
D:\Apps\asr-toolkit\scripts\transcribe.bat "D:\video\audio.m4a" zh
D:\Apps\asr-toolkit\scripts\url2text.bat "https://www.bilibili.com/video/BVxxx/" zh
```

输出与输入同目录的 `.txt` 与 `.srt`。参数、语言码与提示词用法见 [tools/asr/README.md](tools/asr/README.md)。

### 常见问题

- 提示 `running scripts is disabled`：直接运行 `install.bat`，它内部已用 `-ExecutionPolicy Bypass` 绕过，不要手动执行 `.ps1`
- `whisper-cli.exe` 报 0xc000007b 或缺 DLL：安装 MSVC 2015–2022 Redistributable (x64)
- 下载卡住：安装器会自动切换下一个源，换网络重跑会断点续传

## 为什么仓库里没有二进制

- GitHub 单文件限制 100 MB，ASR 模型 487 MB，无法直接提交；
- 二进制体积大、更新频繁，提交后仓库会迅速膨胀；
- 安装器固定 URL + SHA256，结果可复现，且支持断点续传。

## 组件源与失效兜底

组件不入库，只能依赖外部链接，因此按可靠性分层：

1. **本仓库 Release `assets-v1`** —— 自托管副本，第一优先，与上游逐字节一致
2. 上游官方地址 —— GitHub Release / PyPI / Hugging Face
3. 镜像 —— gh-proxy、hf-mirror、清华 PyPI

模型地址已固定到 Hugging Face 的 commit `5359861c`，不再跟随 `main` 变动；上游更新也不会造成哈希校验失败。

若全部链接失效，只要拿到哈希一致的文件，放进 `vendor\downloads\<fileName>` 即可命中缓存、正常安装：

```bat
certutil -hashfile ggml-small.bin SHA256
```

`fileName` 与 SHA256 见各工具的 `tool.json`。

## 目录结构

```text
dev-toolbox\
├─ README.md
├─ .gitignore
├─ scripts\
│  ├─ install.bat          # 通用入口（绕过执行策略限制）
│  └─ install.ps1          # 通用安装器
├─ tools\
│  └─ asr\
│     ├─ tool.json         # 组件清单：URL、SHA256、安装映射
│     ├─ README.md
│     └─ scripts\
│        ├─ transcribe.bat
│        └─ url2text.bat
├─ docs\
│  └─ adding-a-tool.md     # 新增工具规范
└─ vendor\                 # 下载缓存（已忽略）
```

## 新增工具

见 [docs/adding-a-tool.md](docs/adding-a-tool.md)。

最小步骤：

1. 新建 `tools/<name>/tool.json`；
2. 把工具脚本放进 `tools/<name>/scripts/`；
3. 运行 `scripts\install.bat <name> -Target <目录> -SmokeTest` 验证；
4. 在根 README 的工具表里登记。

## 约定

- 每个工具必须有 `tool.json`，字段说明见 `docs/adding-a-tool.md`；
- 所有下载组件必须提供 `sha256`；
- 安装目标由 `-Target` 指定，脚本内部用相对路径定位自身，不依赖固定盘符；
- 下载缓存、日志、安装产物均在 `.gitignore` 中排除。

## 安全

- 组件哈希以仓库中记录为准，镜像只是加速入口；
- 校验失败会删除缓存并尝试下一个源；
- 不使用系统级安装，不写注册表，删除目录即卸载。
