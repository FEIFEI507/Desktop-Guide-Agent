# Desktop Guide Agent

Windows 本地毕业展桌面讲解智能体。它会扫描本机毕业设计材料，构建本地知识库，并通过官方 Kimi CLI 调用 `kimi-for-coding` 生成中文现场讲解。前端提供讲解范围筛选、材料来源、语音提问、自动朗读、2D/3D 数字人、三栏布局调整和现场展示友好的控制面板。

> 本项目面向 Windows 本地运行。Kimi API Key 只应保存在本机 `.env.local`，不要提交到 GitHub。

## Features

- 本地材料知识库：支持 `.txt`、`.md`、`.csv`、`.json`、`.docx`、`.pptx`、`.pdf`、`.xlsx` 等文本提取。
- 成果素材索引：支持图片、视频、音频、3D 模型和常见源文件进入材料列表。
- 官方 Kimi CLI：使用 `kimi-for-coding`，通过 CLI 调用，不把 API Key 暴露到前端。
- Windows 一键启动：双击 `start-agent.bat` 自动检查 Node.js、npm、Kimi CLI、材料目录、知识库和端口。
- 材料路径自由切换：网页左侧可更换 `MATERIAL_ROOT`，后端自动重建知识库。
- 讲解范围筛选：按项目/文件夹选择讲解范围。
- 可调 UI 布局：三栏宽度拖拽、讲解范围高度拖拽、讲解范围折叠/展开、重置布局。
- 语音交互：浏览器语音提问、自动朗读、停止朗读、朗读语速 `0.5x` 到 `3.0x`。
- 数字人展示：内置张雨菲 2D 图片形象、内置 3D GLB 数字人、CSS fallback。
- 口型表现：2D 图片口型可开关/校准，3D 模型尝试驱动 mouth/jaw/open/viseme morph target。
- 安全扫描：危险材料路径拦截，跳过系统目录、缓存目录、符号链接和超大目录。
- 环境体检：`scripts/doctor.mjs` 检查依赖、Kimi、构建、服务、API、UI 源码和 Key 泄露风险。

## Tech Stack

- Frontend: Vite, vanilla JavaScript, CSS
- 3D: Three.js, `GLTFLoader`
- Backend: Node.js HTTP server
- AI provider: official Kimi CLI, `kimi-for-coding`
- File parsing: JSZip, pdf-parse
- Platform: Windows-first local desktop workflow

## Project Structure

```text
desktop-guide-agent/
├─ src/
│  ├─ main.js              # 前端 UI、语音、数字人、布局拖拽、问答交互
│  └─ styles.css           # 页面布局、数字人、拖拽控件和响应式样式
├─ scripts/
│  ├─ server.mjs           # 本地 HTTP 服务和 API
│  ├─ build-kb.mjs         # 扫描材料并生成 public/data/kb.json
│  ├─ validate-kimi.mjs    # Kimi CLI 真实调用校验
│  ├─ doctor.mjs           # 环境体检
│  └─ package-migration.ps1# 生成迁移 zip
├─ public/
│  ├─ avatars/             # 内置 2D/3D 数字人资产
│  └─ data/                # 生成的知识库文件
├─ start-agent.bat         # Windows 一键启动入口
├─ start-agent.ps1         # 启动脚本主体
├─ reset-kimi-key.bat      # 本地重设 Kimi API Key
├─ .env.local.example      # 本地配置模板
└─ package.json
```

## Requirements

- Windows 10/11
- Node.js 18 or newer
- npm
- Kimi Coding Plan API Key
- Official Kimi CLI

`start-agent.bat` 会尽量自动安装或引导安装缺失依赖。手动安装 Kimi CLI 可使用：

```powershell
uv tool install --python 3.13 kimi-cli
```

## Quick Start

最简单方式：

```text
双击 start-agent.bat
```

首次启动会依次完成：

1. 检查 Node.js 和 npm。
2. 检查或安装官方 Kimi CLI。
3. 创建 `.env.local`。
4. 输入 Kimi Coding Plan Key。
5. 选择具体的毕业设计材料文件夹。
6. 安装 npm 依赖。
7. 校验 Kimi CLI 能调用 `kimi-for-coding`。
8. 构建知识库和前端。
9. 启动本地服务并打开浏览器。

默认地址：

```text
http://127.0.0.1:5173
```

如果 `5173` 被占用，服务会自动尝试后续端口。

## Manual Setup

复制配置模板：

```powershell
Copy-Item .env.local.example .env.local
```

编辑 `.env.local`：

```text
KIMI_API_KEY=your-kimi-coding-plan-key
KIMI_BASE_URL=https://api.kimi.com/coding/v1
KIMI_MODEL=kimi-for-coding
MATERIAL_ROOT=D:\your\graduation\materials
AVATAR_ROOT=
```

安装依赖并启动：

```powershell
npm install
npm run build:kb
npm run build
npm run preview
```

开发模式：

```powershell
npm run dev
```

## Environment Variables

| Key | Required | Description |
| --- | --- | --- |
| `KIMI_API_KEY` | Yes | Kimi Coding Plan Key。只保存在本机 `.env.local`。 |
| `KIMI_BASE_URL` | Yes | 固定为 `https://api.kimi.com/coding/v1`。 |
| `KIMI_MODEL` | Yes | 固定为 `kimi-for-coding`。 |
| `MATERIAL_ROOT` | Yes | 本机毕业设计材料文件夹绝对路径。 |
| `AVATAR_ROOT` | No | 外部数字人素材目录；迁移包默认只包含 `public/avatars`。 |
| `PORT` | No | 本地服务端口，默认 `5173`。 |
| `OPEN_BROWSER` | No | 设置为 `0` 时启动服务但不自动打开浏览器。 |

## Material Root Safety

`MATERIAL_ROOT` 必须是具体材料文件夹，不要选择：

- `C:\`
- `C:\Users`
- 用户主目录
- `Documents`
- 项目父目录
- `Windows`
- `Program Files`

知识库构建会跳过 `node_modules`、`dist`、`.git`、`.runtime`、`AppData`、缓存目录、临时目录、系统目录、符号链接和快捷方式。默认限制为最多 8 层目录、5000 个文件、1500 个目录，超过 200MB 的单文件只作为素材索引保留。

## UI Guide

### 三栏宽度

页面由左侧控制区、中间问答区、右侧成果材料区组成。拖动两条竖向分隔条可调整宽度，宽度保存到 `localStorage` 的 `guideLayout`。

### 讲解范围高度

左侧“讲解范围”底部有“拖动调整讲解范围高度”横条。按住上下拖动即可调整范围列表高度，内容过多时列表内部滚动。

- 默认高度：`260px`
- 最小高度：`120px`
- 最大高度：`70vh`
- 存储 key：`guideScopePanelHeight`

### 讲解范围折叠

点击标题栏右侧“收起/展开”。折叠后只保留标题栏，再次展开会恢复上次高度。

- 存储 key：`guideScopePanelCollapsed`

### 重置布局

左侧控制区有“重置布局”按钮。它只清除布局相关缓存：

- `guideLayout`
- `guideScopePanelHeight`
- `guideScopePanelCollapsed`

不会清除 Kimi Key、材料路径、语速、数字人选择或口型校准。

## Digital Human

内置数字人资产位于 `public/avatars`：

- `zhang-yufei-portrait.png`
- `generated_model_20260505_235900.glb`
- `generated_model_20260505_235900_preview.png`
- `avatars.json`

支持格式：

- 2D image: `.png`, `.jpg`, `.jpeg`, `.webp`
- 2D video: `.gif`, `.mp4`, `.webm`
- 3D model: `.glb`, `.gltf`, `.vrm`

3D 模型通过 Three.js 加载。朗读时会尝试驱动 mouth、jaw、open、aa、viseme 等 morph target；没有表情目标时，会使用轻微浮动、点头和缩放表现 speaking 状态。

## Voice and Speech

推荐使用 Edge 或 Chrome。

- “语音提问”：使用浏览器 Web Speech API。
- “自动朗读”：使用浏览器 `speechSynthesis`。
- “停止朗读”：立即取消当前朗读。
- “语速”：`0.5x` 到 `3.0x`，存储 key 为 `guideSpeechRate`。

这些能力都在浏览器本地调用，不额外接入付费语音 API。

## API Overview

本地服务由 `scripts/server.mjs` 提供：

| Method | Path | Description |
| --- | --- | --- |
| `GET` | `/api/health` | 服务状态、材料路径、Kimi 配置状态。 |
| `POST` | `/api/chat` | 结合本地知识库和 Kimi CLI 生成回答。 |
| `GET` | `/api/avatars` | 返回内置和外部数字人列表。 |
| `GET` | `/api/avatar-file/:index` | 读取外部数字人文件。 |
| `POST` | `/api/open` | 在 Windows 中打开本地原始材料。 |
| `GET`/`POST` | `/api/material-root` | 查看或切换材料根目录并重建知识库。 |
| `GET` | `/api/material-file?path=...` | 读取材料目录内文件，带路径边界检查。 |

## Scripts

```powershell
npm run build:kb       # 扫描 MATERIAL_ROOT 并生成 public/data/kb.json
npm run build          # Vite 前端构建
npm run validate:kimi  # 校验官方 Kimi CLI 真实调用
npm run doctor         # 环境体检
npm run start          # 构建知识库、构建前端并启动 server
npm run preview        # 启动 server，使用已有 dist
```

## Health Check

运行：

```powershell
npm run doctor
```

体检内容包括：

- Node.js / npm / `node_modules`
- `.env.local` 和 Kimi 配置
- `MATERIAL_ROOT` 安全性和可读性
- Kimi CLI 真实调用
- `npm run build:kb`
- `npm run build`
- 本地 server 启动
- `/api/health`
- `/api/avatars`
- `/api/chat`
- 2D/3D 数字人源码逻辑
- 讲解范围拖拽/折叠/重置布局源码逻辑
- 前端产物是否疑似暴露 API Key

## Migration Package

生成迁移包：

```powershell
powershell -ExecutionPolicy Bypass -File scripts\package-migration.ps1
```

输出：

```text
desktop-guide-agent-migration.zip
```

迁移包默认包含源码、脚本、README、`package.json`、`package-lock.json`、`public`、`src`、`scripts`、启动脚本和 `.env.local.example`。

默认不包含：

- `node_modules`
- `dist`
- `.runtime`
- `.git`
- 日志和 pid 文件
- `.env.local`

脚本会询问是否包含 `.env.local`。如果包含，它可能带有私有 API Key，只能在自己电脑之间传递，不能上传 GitHub。

## GitHub Publishing Checklist

上传 GitHub 前请确认：

```powershell
git status --short
```

不要提交：

- `.env.local`
- `.kimi-config.toml`
- `node_modules/`
- `dist/`
- `.runtime/`
- `*.log`
- `*.pid`
- 任何真实 Kimi API Key

建议提交：

- `src/`
- `scripts/`
- `public/avatars/`
- `public/data/` 中的示例知识库，如确认不含隐私材料
- `index.html`
- `package.json`
- `package-lock.json`
- `.env.local.example`
- `.gitignore`
- `start-agent.bat`
- `start-agent.ps1`
- `reset-kimi-key.bat`
- `README.md`

如果你的毕业设计材料包含隐私、未授权图片、个人信息或商业文件，不要把完整 `public/data/kb.json` 上传公开仓库。

## Troubleshooting

### Kimi CLI validation failed

检查：

- `.env.local` 中 `KIMI_API_KEY` 是否有效。
- `KIMI_BASE_URL` 是否为 `https://api.kimi.com/coding/v1`。
- `KIMI_MODEL` 是否为 `kimi-for-coding`。
- 当前 Key 是否具有 Kimi Coding Plan 权限。
- 网络或代理是否能访问 Kimi。

可运行：

```powershell
npm run validate:kimi
```

### 页面打开但问答失败

先运行：

```powershell
npm run doctor
```

如果 Kimi 不可用，页面仍会保留本地材料来源，现场可先打开材料继续讲解。

### 材料路径不存在

网页左侧点击“更换材料路径”，输入新的绝对路径。也可以编辑 `.env.local` 的 `MATERIAL_ROOT` 后运行：

```powershell
npm run build:kb
npm run build
npm run preview
```

### 页面布局错乱

点击左侧“重置布局”。如果刚更新过前端但浏览器没变化，按 `Ctrl+F5` 强刷缓存。

### 3D 数字人不显示

确认：

- `public/avatars/avatars.json` 中 `url` 正确。
- `.glb` 文件存在。
- 运行 `GET /api/avatars` 能看到对应模型。

加载失败时页面会自动降级为 CSS fallback。

### 麦克风不能用

使用 Edge 或 Chrome，在地址栏权限中允许麦克风。Windows 系统设置里也要允许浏览器访问麦克风。

## Security Notes

- API Key 只保存在 `.env.local` 和运行时生成的 `.kimi-config.toml`。
- `.gitignore` 已忽略 `.env.local`、`.kimi-config.toml`、`node_modules` 和 `dist`。
- 前端不应出现 `KIMI_API_KEY` 或真实 Key。
- `doctor.mjs` 会检查 `dist/assets` 中是否有疑似 Key。
- 本地文件读取和外部数字人读取都有路径边界检查。

## License

This project is currently prepared for local graduation exhibition use. Add a license before publishing it as an open-source repository.
