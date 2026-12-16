# GitHub Copilot 桌面程序 · 一键汉化包

把已验证可用的汉化启动器 + 补全字典打包成离线自包含目录，双击即可完成汉化，不修改官方程序本体。

## 目录内容

```
Copilot汉化一键包/
├─ 一键汉化.bat              双击运行（自动绕过执行策略）
├─ Install-CopilotZh.ps1     主脚本（安装 / 状态 / 卸载）
└─ payload/
   ├─ GitHubCopilotChinese.exe  汉化启动器（1.3.0）
   ├─ zh-CN.js                 外挂汉化字典（2106 词条，含本机漏翻补全）
   ├─ audit-ui.mjs             审计界面脚本
   └─ run-audit.ps1            遗漏文案巡检脚本
```

## 快速使用

### 安装 / 更新汉化
双击 **`一键汉化.bat`**，或在 PowerShell 中运行：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Install-CopilotZh.ps1
```

脚本会自动完成：
1. 检测本机 GitHub Copilot（`github.exe`），多安装时让你选择；
2. 关闭正在运行的 Copilot（可选择不关闭，下次重启生效）；
3. 部署启动器、外挂字典、配置与审计脚本到 `%LOCALAPPDATA%\GitHubCopilotChinese`；
4. 创建「GitHub Copilot 汉化」和「GitHub Copilot（原版）」桌面 / 开始菜单快捷方式；
5. 完成后启动汉化版。

### 查看状态
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Install-CopilotZh.ps1 -Action Status
```

### 卸载汉化（官方程序不受影响）
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Install-CopilotZh.ps1 -Action Uninstall
```
卸载会删除启动器、字典与汉化快捷方式，`github.exe` 原始安装保持不变。

## 常用参数

| 参数 | 说明 |
|---|---|
| `-AppPath "D:\path\to\github.exe"` | 手动指定 Copilot 主程序路径，跳过自动检测 |
| `-InstallDir "D:\CopilotZh"` | 自定义安装目录（默认 `%LOCALAPPDATA%\GitHubCopilotChinese`） |
| `-NoLaunch` | 安装后不自动启动 |
| `-ForceClose` | 直接关闭正在运行的 Copilot，不询问 |
| `-Action Status` / `-Action Uninstall` | 查看状态 / 卸载 |

## 工作原理

- 启动器以带 WebView2 调试参数的方式启动官方 `github.exe`，通过 CDP 协议把翻译字典注入页面；
- 字典采用外挂热换机制：`zh-CN.js` 放在启动器目录即优先于 exe 内嵌字典，**改字典无需重新编译**；
- 只翻译菜单、按钮、提示等界面文案，不改动代码块、对话正文与项目名。

## 常见问题

- **升级 Copilot 后字典失效**：把 `payload\zh-CN.js` 重新拷回 `%LOCALAPPDATA%\GitHubCopilotChinese\` 即可。
- **遇到新界面残留英文**：把界面文字发回，补进 `payload\zh-CN.js`，重新运行安装脚本即可。
- **想用回原版**：双击「GitHub Copilot（原版）」快捷方式，或卸载汉化包。
- **SmartScreen 提示**：启动器为社区第三方程序、无代码签名；确认来源可信后选择「仍要运行」。

## 环境要求

- Windows 10 / 11，PowerShell 5.1 及以上
- 已安装 GitHub Copilot 桌面版
- 无需 .NET SDK、无需联网（字典与启动器均在包内）
