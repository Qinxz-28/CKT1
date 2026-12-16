# jianying-editor v1.0.0

**剪映 (JianYing) AI 自动化剪辑 Skill。** 通过自然语言告诉 AI 你想做什么视频，它帮你完成从写文案、配音、加字幕、选音乐、上特效到最终导出的整套流程。

## 功能特性

- **素材导入** - 视频、音频、图片一句话丢进时间轴
- **AI 配音** - 输入文案自动生成语音
- **字幕生成** - 根据配音自动拆句、逐句对齐字幕
- **自动配乐** - 本地音乐或剪映云端曲库
- **特效/转场/滤镜** - 按名字搜索剪映自带特效库
- **录屏 + 智能变焦** - 录制屏幕并自动添加缩放和红圈标记
- **网页动效转视频** - HTML/JS/Canvas 动画录屏变视频素材
- **自动导出** - 一键导出 MP4 (1080P~4K)

## 支持环境

| 平台 | 状态 | 说明 |
|:----:|:----:|------|
| Windows | ✅ | 完全支持，包括自动导出 |
| macOS | ✅ | 支持 (导出需通过 Windows Agent) |

## 安装

复制以下命令发给 AI Agent：

```
帮我安装 jianying-editor skill：
cd <workspace>/skills && git clone https://github.com/isYangs/jianying-editor-skill.git jianying-editor && cd jianying-editor && pip install -r requirements.txt
```

## 依赖要求

- Python 3.8+
- ffmpeg (录屏功能必需)
- 剪映专业版 (自动导出需要 5.9 或更低版本)

## 相关链接

- [GitHub](https://github.com/isYangs/jianying-editor-skill)
- [SKILL.md](SKILL.md) - AI 说明书

---

# solidworks-cad

**SolidWorks CAD 自动化建模 Skill。** 通过自然语言或 YAML 计划驱动 AI，在本机 SolidWorks（2018–2027）中完成零件建模、装配配合、焊件框架、工程图发布、可制造性审查与质量校验，配合 `solidworks` MCP 服务使用。

## 功能覆盖

- **零件设计** - 草图、拉伸/旋转/扫描/放样、孔向导、阵列、圆角/倒角、抽壳、材质、配置、钣金、曲线、曲面
- **装配集成** - 基准件固定、其余件配合（同心、重合、距离、角度、齿轮/凸轮/槽等机械配合）、Toolbox 标准件、爆炸视图
- **焊件框架** - 方管/圆管/角钢/槽钢沿 3D 草图路径生成，角接/对接、端头盖、加强筋、焊缝、焊件切割清单
- **工程图发布** - 图幅与格式、视图、模型尺寸、中心线、孔标注、注释、BOM/孔表/修订表/切割清单，导出 PDF/DXF/STEP
- **制造审查（DFM）** - 只读批量取证，给出证据、工艺影响、严重程度与改进建议
- **质量校验** - 重建检查、体积/特征核对、版本间几何与质量比对，输出通过/不通过/未校验结论
- **环境管理** - 服务健康检测、内存与打开文档管理、插件加载、宏运行、单位设置

## 目录结构

```
solidworks-cad/
├── SKILL.md                  # 统一技能定义（工作流、分领域规则、路由顺序）
└── references/                # 各操作组的字段与参数参考
    ├── part-ops.md           # 实体零件特征
    ├── assembly-ops.md       # 装配配合与标准件
    ├── drawing-ops.md        # 工程图视图、标注与表格
    ├── hole-ops.md           # 孔向导与高级孔
    ├── weldment-ops.md       # 焊件结构件、修剪、端盖、加强筋、焊缝
    ├── sheet-metal-ops.md    # 钣金法兰、折边、平板
    ├── surface-ops.md        # 曲面与加厚
    ├── curve-ops.md          # 曲线（螺旋线、分割线、组合路径）
    ├── reference-ops.md     # 基准面/轴/点/坐标系、3D 草图
    ├── selectors.md          # 面/边选择器与草图实体
    └── output-ops.md         # 属性、保存、导出、渲染、场景、贴图、宏、插件
```

## 运行方式

1. 先在本机安装并注册 `solidworks` MCP 服务（依赖 Python 3.10+、pywin32、已安装的 SolidWorks）。
2. 将 `solidworks-cad/` 目录放入 AI Agent 的技能目录。
3. 用自然语言描述需求，或编写 YAML 计划（单文档计划 / 多文档项目），由 `execute_cad_plan` 一次性执行；读取与对比类操作通过 `run_batch` 批量完成。

## 适用场景

- 新建或修改 SolidWorks 零件、装配体、焊件、工程图
- 按尺寸参数生成安装板、支架、轴类、框架等零件并导出 STEP/STL
- 装配配合检查、标准件调用、工程图出图与表格导出
- 出图前的可制造性审查和模型质量比对

## 相关链接

- [SKILL.md](solidworks-cad/SKILL.md) - AI 说明书
- [操作参考目录](solidworks-cad/references) - 各 op 字段说明

---

# copilot-zh-pack

**GitHub Copilot 桌面版一键汉化包（Windows，离线自包含）。** 通过第三方汉化启动器 + 外挂翻译字典，在不修改官方程序本体的前提下，把 Copilot 桌面端的菜单、按钮、提示等界面文案翻译成简体中文。

## 功能特性

- **自动检测** Copilot 主程序 `github.exe`，支持多安装选择与手动指定路径
- **一键部署** 启动器、外挂字典、配置与遗漏巡检脚本到 `%LOCALAPPDATA%\GitHubCopilotChinese`
- **双语快捷方式**：「汉化」启动加载字典，「原版」直接启动官方程序
- **外挂字典热换**：`zh-CN.js` 放在启动器目录即优先于内嵌字典，补词条无需重新编译
- **可卸载还原**：卸载只删启动器、字典与快捷方式，不动官方安装文件
- **离线可用**：无需 .NET SDK、无需联网（启动器与字典均在包内）

## 目录结构

```
copilot-zh-pack/
├─ 一键汉化.bat              # 双击入口，自动绕过执行策略
├─ Install-CopilotZh.ps1     # 主脚本：安装 / 状态 / 卸载
├─ README.md                  # 使用说明与参数表
├─ 用途说明.md                # 用途、功能清单与工作原理
└─ payload/
   ├─ GitHubCopilotChinese.exe  # 汉化启动器（社区第三方）
   ├─ zh-CN.js                 # 外挂翻译字典（2106 词条）
   ├─ audit-ui.mjs             # 审计界面脚本
   └─ run-audit.ps1            # 遗漏文案巡检脚本
```

## 运行方式

- 安装：解压后双击 `一键汉化.bat`，或 `powershell -ExecutionPolicy Bypass -File .\Install-CopilotZh.ps1`
- 查看状态：`-Action Status`；卸载：`-Action Uninstall`
- 自定义目录：`-InstallDir "D:\CopilotZh"`；指定主程序：`-AppPath "D:\GitHub\GitHub Copilot\github.exe"`

## 备注

- 启动器为社区第三方程序、未做代码签名，SmartScreen 可能提示，确认来源可信后选择「仍要运行」。
- Copilot 升级后若字典被覆盖，把 `payload/zh-CN.js` 重新拷回安装目录即可恢复。
- 遇新界面残留英文，把文案补进 `payload/zh-CN.js` 后重跑安装脚本。

