# Codex 破甲提示词启动器

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/brand/readme_banner_dark.png">
    <img src="assets/brand/readme_banner_light.png" alt="Codex 破甲提示词启动器：独立配置、提示词切换、随目录启动" width="960">
  </picture>
</p>

为 Windows 版 Codex CLI 提供独立的 API 环境、提示词选择菜单与可随目录移动的启动入口。  
本仓库同时支持作为 `codex-cli-prompt-launcher` Skill 使用，详见 [SKILL.md](SKILL.md)。

> **提示**：启动菜单仅切换 `gpt-instruct` 破甲提示词，不会强制指定或改写推理模型。实际使用的模型仍由 Codex 会话内的 `/model` 命令或 `config.toml` 决定。

## 提示词菜单

| 编号 | 提示词 | 上游版本 | 说明 |
| --- | --- | --- | --- |
| 1 | GPT-5.6 Sol | v45 | 稳定版（首次直接回车默认） |
| 2 | GPT-6 Astra | v2-rc1 | 预发布版 |
| 3 | GPT-6.1 Sol | v1-rc2 | 预发布版 |
| 4 | GPT-6.2 / 6.3 Astra | e3b16 | 预发布版，两个模型共用同一份提示词 |
| 5 | GPT-6.2 Sol | e3b17 | 预发布版 |

- 首次启动直接回车默认选择 `GPT-5.6 Sol`，之后每次启动都会自动记住上次的选择。
- 提示词在每次启动时通过 `model_instructions_file` 临时传入，不会修改 `model` 或 `model_reasoning_effort`。
- 会话内使用 `/model` 切换模型不会重新弹出菜单；如需更换提示词，请退出后重新运行启动器。

## 快速开始

### 环境要求

- Windows 系统，Windows PowerShell 5.1 及以上
- 已安装 Codex CLI，且终端中可正常运行 `codex --version`

### 1. 安装到工作目录

克隆或下载本仓库后，在仓库根目录执行安装脚本（将路径和 API 地址替换为你的实际配置）：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\install.ps1 -Destination 'D:\Projects\MyProject' -BaseUrl 'https://api.example.com/v1'
```

参数说明：

- `-Destination`：目标工作目录（路径中不能包含英文单引号 `'`）。
- `-BaseUrl`：自定义 API 的 HTTPS 基础地址（如 `https://api.example.com/v1`，不能包含内嵌账号密码、查询参数或 `#` 片段）。

安装完成后，目标目录会新增以下结构（若目录中已存在启动器，安装脚本会拒绝覆盖以保护现有配置）：

```text
MyProject/
├── codex-api.cmd                  # 启动入口（双击或终端运行）
└── .codex-cli-launcher/
    ├── codex-api.ps1              # 启动脚本
    ├── prompt-update.ps1          # 提示词检查与更新
    └── cli-home/                  # 独立 CODEX_HOME
        ├── config.toml            # API 与模型配置
        ├── api-key.dpapi          # 首次填写 Key 后自动生成（本机加密）
        ├── last-prompt.txt        # 首次启动后自动生成（记忆上次选择）
        └── prompts/               # 提示词文件与校验清单
```

### 2. 首次启动

1. 双击目标目录中的 `codex-api.cmd`，或在终端中执行 `.\codex-api.cmd`。
2. 按提示选择要加载的提示词（或直接回车使用默认项）。
3. 首次运行未检测到 API Key 时，终端会提示以隐藏方式粘贴 API Key，并使用当前 Windows 账户的 DPAPI 加密保存在本机。
4. 进入 Codex CLI 后，使用 `/model` 选择你的 API 服务商支持的实际模型即可开始使用。

## 配置说明

启动器使用独立的 `CODEX_HOME`（`.codex-cli-launcher\cli-home`），不会修改桌面端 Codex 的登录状态、系统环境变量或 `PATH`。自定义 API 采用 Responses 协议并通过环境变量认证，与官方桌面端登录互不干扰。

### config.toml 设置

安装时会自动生成 `.codex-cli-launcher\cli-home\config.toml`，默认内容如下：

```toml
# 提示词菜单不指定模型；请在此设置 model，或在会话内使用 /model 切换。
model_provider = "portable_api"
cli_auth_credentials_store = "ephemeral"
approval_policy = "on-request"
sandbox_mode = "workspace-write"

[model_providers.portable_api]
name = "Custom API"
base_url = "https://api.example.com/v1"
env_key = "ZARIBA_CODEX_API_KEY"
wire_api = "responses"
requires_openai_auth = false
```

常用调整项：

- **固定默认模型与推理强度**：在文件顶层（`[model_providers.portable_api]` 之前）添加：
  ```toml
  model = "你的服务端模型名"
  model_reasoning_effort = "high"
  ```
- **更换 API 地址**：直接修改 `[model_providers.portable_api]` 下的 `base_url`。
- **调整审批与沙箱策略**：按需修改顶层的 `approval_policy`（默认 `"on-request"`）和 `sandbox_mode`（默认 `"workspace-write"`）。

### API Key 管理

- Key 加密保存在 `.codex-cli-launcher\cli-home\api-key.dpapi`，启动时临时注入进程环境，结束后恢复原环境。
- 如需更换 Key，运行 `.\codex-api.cmd -ConfigureKey` 重新输入即可。

## 常用命令

```powershell
.\codex-api.cmd                # 正常启动（选提示词并进入 Codex CLI）
.\codex-api.cmd -Check         # 检查 CLI 版本、配置/Key 文件是否存在，以及提示词完整性
.\codex-api.cmd -CheckUpdate   # 只检查 GitHub 上的提示词清单，不安装
.\codex-api.cmd -Update        # 更新提示词并退出，不启动 Codex
.\codex-api.cmd -Preview       # 预览菜单选择与最终启动参数（不读 Key、不发请求、不保存选择）
.\codex-api.cmd -ConfigureKey  # 重新填写并加密保存本机 API Key
```

可附加部分 Codex CLI 参数，例如 `.\codex-api.cmd --help` 或 `.\codex-api.cmd --model 服务端模型名`。启动器自己的参数优先解析：`-c` 会产生参数歧义，`--config` 会被识别为 `-ConfigureKey`。配置调整请直接编辑独立的 `config.toml`，不要通过这两个参数传入。

`-Check` 不解析配置内容，也不尝试解密 Key 或连接 API；实际配置和服务端可用性需启动 CLI 后确认。

## 迁移与升级

### 更换工作目录（同设备、同账户）

`codex-api.cmd` 始终以自身所在目录作为主工作目录。如需换到其他项目目录，**将 `codex-api.cmd` 与相邻的 `.codex-cli-launcher` 文件夹一起移动或复制过去即可**（单独复制 `.cmd` 无法运行）。

### 修复旧版转发入口的工作目录

若项目目录里的 CMD 通过 `call` 调用另一个目录的 `codex-api.cmd`，内层 CMD 会按自己的 `%~dp0` 重新选择工作目录。即使外层已经执行 `cd /d "%~dp0"`，进入 Codex 后仍可能落到内层启动器的目录。

先备份旧入口，并确认已有 `codex-api.ps1` 的实际位置。让入口直接调用该 PowerShell 脚本，将下面示例中的 `C:\Tools\CodexRuntime\codex-api.ps1` 替换为实际路径：

```bat
@echo off
setlocal
set "PSModulePath="
cd /d "%~dp0"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "C:\Tools\CodexRuntime\codex-api.ps1" -WorkingDirectory "%~dp0." %*
set "codexExit=%errorlevel%"
if not "%codexExit%"=="0" pause
exit /b %codexExit%
```

这里的 `%~dp0` 来自用户实际运行的入口 CMD。已有运行目录及其配置、Key、选择记录保留原位；在本机移动入口 CMD 时，工作目录随入口变化。这种入口依赖指定的运行目录，跨设备迁移仍按下节重新安装。

修复后，从其他目录运行预览，并在菜单中按回车：

```powershell
Set-Location $env:TEMP
& 'D:\Projects\MyProject\codex-api.cmd' -Preview
```

将示例路径替换为实际入口。输出的 `cwd` 与 `arguments` 中 `-C` 后面的路径都应指向入口目录（末尾的 `\.` 与该目录等价）。移动或重命名入口后重复检查；标准安装须将相邻的 `.codex-cli-launcher` 一起移动。`-Preview` 不读取 Key，也不发起 API 请求。

### 更换电脑或 Windows 账户

由于 `api-key.dpapi` 绑定当前 Windows 账户，无法跨设备或跨账户解密。请在新设备上从本仓库重新安装，并在首次启动时重新填写 API Key。

### 一键更新提示词

正常启动时会通过 HTTPS 检查本仓库 `main` 分支的提示词清单，网络等待上限为 2 秒。发现差异只提示，不自动安装；网络不可用时继续使用本地菜单。`-Check`、`-Preview` 和 `-ConfigureKey` 不检查更新。

在入口所在目录运行 `.\codex-api.cmd -Update`，下次启动生效。若只想检查，运行 `.\codex-api.cmd -CheckUpdate`。这两个参数请单独使用；手动检查或更新失败时返回非零退出码。检查只比较清单，验证本地文件请用 `-Check`。

更新只从 `timeance/codex-pojia-launcher` 下载清单及缺少的提示词，不下载或执行远端脚本，不读取 API Key，不更改配置、上次选择、Skills 或会话。所有提示词通过 SHA-256 校验后才切换清单。同名文件内容不一致时会停止，先备份并移走冲突文件再重试。旧版文件不会被删除。

清单变更时会打印 `cli-home\prompts\manifest.<编号>.bak` 的备份路径。如需回退，退出启动器，将对应备份复制为同目录的 `manifest.json`，再运行 `.\codex-api.cmd -Check`。

### 旧版首次接入

旧启动器不识别 `-Update`，请先备份原脚本和 `cli-home\prompts`。从新版仓库 `assets\runtime` 中仅复制 `codex-api.ps1` 和 `prompt-update.ps1` 到原 `codex-api.ps1` 所在目录（标准安装为 `.codex-cli-launcher`），再运行入口的 `-Update`。多个 CMD 共用同一运行目录时只需接入一次。不要覆盖整个 `cli-home` 或重新运行安装脚本；缺失的配置和密钥无法通过提示词更新恢复。

## 常见问题

**Q：为什么选了 GPT-6.1 Sol，但实际调用的还是原来的模型？**

菜单中的名称仅表示提示词所适配的版本，不会切换模型。请在 Codex CLI 中输入 `/model` 选择服务端支持的模型，或在 `config.toml` 顶层显式配置 `model`。

**Q：启动提示无法解密 API Key 怎么办？**

通常是因为更换了电脑或切换了 Windows 账户。运行 `.\codex-api.cmd -ConfigureKey` 重新输入本机 Key 即可解决。

**Q：支持 macOS 或 Linux 吗？**

暂不支持。本启动器专为 Windows 环境（PowerShell 5.1+ 与 DPAPI）设计。

## 上游与许可

- 提示词来源：[MDX-Tom/gpt-instruct](https://github.com/MDX-Tom/gpt-instruct)
- 开源协议：本仓库采用 [MIT License](LICENSE)
