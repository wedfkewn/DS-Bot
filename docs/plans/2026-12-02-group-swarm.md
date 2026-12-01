# 群聊蜂群

群管理员可以通过同一 DSH profile 中启用的 [dsh-agent-swarm](https://github.com/ase-sketch/dsh-agent-swarm) 补充批量并行能力。群成员和现有团队派活方式不变；蜂群工人是临时 DSH 子代理。

- 建议验证版本：插件 Git 提交 `c39ce50ef7544ef9b53da4f19f1fda12d7d99be8`。在运行 DS Bot 的同一 profile 安装并启用上游插件，重启 DSH。Web 模式可用 `dsh plugin --profile web add github:ase-sketch/dsh-agent-swarm#c39ce50ef7544ef9b53da4f19f1fda12d7d99be8`。
- 在模型 Bot 担任管理员的群里发「用蜂群分别检查 A、B、C 的文档，汇报每个模块缺失的安装步骤」。当前入口是群消息；`/swarm` 前缀是给管理员的文字提示，不注册为宿主命令。
- DS Bot 工具 guard 只允许群管理员从群会话调用，每批 2–8 项，禁止复制群聊上下文。首版用于只读分析；只读是管理员提示约定，插件本身并不因此获得文件系统沙箱。仅在可信工作区启用，并按宿主权限配置限制工人。
- 插件负责原生调度、取消信号和结果汇总；DS Bot 无新增进度 UI。用群聊普通的停止操作停止所属回复，取消行为仍需在目标 DSH 宿主中验收。
- 要限制同时运行的工人数，可将插件的 `maxConcurrency` 设为 3。

更新 DS-Bot 上游时，见[同步 DS-Bot 上游](2026-12-02-fork-sync.md)。
