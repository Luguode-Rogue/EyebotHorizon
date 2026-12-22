# 眼球机 · 地平线后勤 1.0.0

面向生存大修 v1.57、Fallout 4 1.10.163、Horizon 1.9.4、AutoLootEyebot 1.5.11 及其脚本依赖和 MCM。启用 EyebotHorizon.esp，顺序在主模组之后。扩展不替换主模组或 Horizon 的脚本。建议手动关闭威尔逊区域搜刮。危险事件默认开启，集中搬运后请注意安全。

搬运完成后自动搜集，默认每批每五具成功目标消耗一节工程电池，不足五具向上取整。自动离场搜刮、全部收集及常规收集触发野外回收，默认每个目标一份常用工具组件和一节工程电池。工具可从个人储藏室及主工房取用，电池只查眼球机仓库和背包。六页独立菜单提供库存、报告及设置。游戏内效果待用户验收。

构建使用 PowerShell 7、xmake、Python 3、FO4_DATA、PAPYRUS_COMPILER 和 PAPYRUS_IMPORTS（F4SE、原版、Garden of Eden、通用库与 MCM）。在仓库运行 ./build.ps1。api 仅用于编译，不可安装。插件生成器和编译宿主来自同一工作区的 AutoLootEyebot。
