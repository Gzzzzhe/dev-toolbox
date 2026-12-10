# ASR Toolkit

离线语音转文字工具：**whisper.cpp + ffmpeg + yt-dlp + Whisper small 模型**。
不需要 Python，转写与转码完全离线。

本目录只包含脚本与组件清单，二进制和模型由仓库根目录的安装器下载。

## 安装

在仓库根目录执行：

```bat
scripts\install.bat asr -Target D:\UserApp\toolkit\asr-toolkit
```

不指定 `-Target` 时安装到 `%USERPROFILE%\Tools\asr-toolkit`。

安装器会下载并校验以下组件：

| 组件 | 版本 | 大小 |
| --- | --- | --- |
| whisper.cpp | 1.9.2 | 约 8 MB |
| ggml-small.bin | small | 约 487 MB |
| ffmpeg | 9.0.2（imageio-ffmpeg） | 约 100 MB |
| yt-dlp | 2026.12.06 | 约 23 MB |

安装完成后目录结构：

```text
asr-toolkit\
├─ bin\           # whisper-cli、DLL、ffmpeg、yt-dlp
├─ models\        # ggml-small.bin
├─ scripts\       # transcribe.bat、url2text.bat
├─ archives\      # 预留
├─ downloads\     # 预留
└─ logs\          # 预留
```

## 组件来源与兜底

| 优先级 | 来源 | 说明 |
| --- | --- | --- |
| 1 | 本仓库 Release `assets-v1` | 自托管副本，与上游逐字节一致 |
| 2 | 上游官方 | whisper.cpp / Hugging Face / PyPI / yt-dlp |
| 3 | 镜像 | gh-proxy、hf-mirror、清华 PyPI |

- 模型 URL 固定到 Hugging Face commit `5359861c`，不随上游 `main` 更新而失效；
- 所有链接都失效时，将哈希一致的文件放入 `vendor\downloads\`（文件名取 `tool.json` 的 `fileName`），安装器会直接使用缓存。详见仓库根 README。

## 使用

### 转写本地文件

```bat
D:\UserApp\toolkit\asr-toolkit\scripts\transcribe.bat "D:\video\audio.m4a"
```

输出与输入同目录的 `.txt` 和 `.srt`。

指定语言：

```bat
transcribe.bat "D:\video\audio.m4a" en
```

带术语提示：

```bat
transcribe.bat "D:\video\audio.m4a" zh "以下是关于WSL、Linux、Ubuntu、Docker的技术教程。"
```

### 直接给链接

```bat
cd /d D:\video
D:\UserApp\toolkit\asr-toolkit\scripts\url2text.bat "https://www.bilibili.com/video/BV1tW42197za/" zh
```

先由 yt-dlp 下载最佳音轨到当前目录，再自动转写。

## 参数

`transcribe.bat "输入文件" [语言] ["提示词"]`

| 参数 | 必填 | 默认 | 说明 |
| --- | --- | --- | --- |
| 输入文件 | 是 | - | m4a / mp3 / wav / mp4 / mkv 等 |
| 语言 | 否 | zh | Whisper 语言码；`auto` 为自动检测 |
| 提示词 | 否 | 空 | 引导专有名词和标点 |

`url2text.bat "链接" [语言]`

## 工作原理

```text
输入音频/视频
   │  ffmpeg：解码 + 重采样
   ▼
16 kHz 单声道 PCM wav（临时文件）
   │  whisper-cli + ggml-small.bin
   ▼
.txt + .srt
```

- 转码：`-ar 16000 -ac 1 -c:a pcm_s16le`
- 转写：`-l <语言> -t <CPU 线程数> -bs 5 -otxt -osrt`
- 线程数取 `%NUMBER_OF_PROCESSORS%`
- 临时 wav 放在 `%TEMP%`，结束后删除

## 已验证

- 2026-12-10：`transcribe.bat` 端到端通过；
- 5.4 秒英文测试音频识别准确；
- CPU 自动选择 AVX2 后端；
- `url2text.bat` 仅验证 yt-dlp 可执行，未做完整联网下载实测。

## 常见问题

### 缺少 DLL / 0xc000007b

安装 **Microsoft Visual C++ 2015–2022 Redistributable (x64)**，并确认 `bin` 下的 `ggml-cpu-*.dll` 完整。

### 中文提示词乱码

脚本为 ASCII 编码，中文由命令行传入，终端需为 UTF-8：

```bat
chcp 65001
```

### 转写速度

small 模型在 CPU 上约为音频时长的 0.3–0.5 倍速。长音频建议分段。

### 同音错字

Whisper 常见现象，例如“Ubuntu → 乌帮图”。用提示词改善，最终人工校对。

### 杀毒软件误报

`ffmpeg.exe`、`yt-dlp.exe` 可能被误报，确认来源后加入信任。

### 路径带空格

参数用英文双引号包裹。
