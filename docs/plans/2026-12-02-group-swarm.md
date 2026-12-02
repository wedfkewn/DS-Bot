# 群聊蜂群

群管理员可以通过同一 DSH profile 中启用的 [dsh-agent-swarm](https://github.com/ase-sketch/dsh-agent-swarm) 补充批量并行能力。群成员和现有团队派活方式不变；蜂群工人是临时 DSH 子代理。

- 在运行 DS Bot 的同一 profile 安装并启用插件，重启 DSH。安装版本由 [swarm-upstream.rev](../../scripts/swarm-upstream.rev) 固定。
- 在模型 Bot 担任管理员的群里发「用蜂群分别检查 A、B、C 的文档，汇报每个模块缺失的安装步骤」。当前入口是群消息；`/swarm` 前缀是给管理员的文字提示，不注册为宿主命令。
- DS Bot 工具 guard 只允许群管理员从群会话调用，每批 2–8 项，禁止复制群聊上下文。首版用于只读分析；只读是管理员提示约定，插件本身并不因此获得文件系统沙箱。仅在可信工作区启用，并按宿主权限配置限制工人。
- 插件负责原生调度、取消信号和结果汇总；DS Bot 无新增进度 UI。用群聊普通的停止操作停止所属回复，取消行为仍需在目标 DSH 宿主中验收。
- 要限制同时运行的工人数，可将插件的 `maxConcurrency` 设为 3。

更新 DS-Bot 上游时，见[同步 DS-Bot 上游](2026-12-02-fork-sync.md)。

## 安装与跟踪插件更新

**Arch 安装包和独立桌面版**：打开 DS-Bot 自己的「设置 → 插件 → 添加插件」，输入 `github:ase-sketch/dsh-agent-swarm#<SHA>`，其中 `<SHA>` 填 [锁定文件](../../scripts/swarm-upstream.rev) 第一行的完整提交号，然后安装并启用。有源代码时，也可以用下面命令生成完整地址。插件会进入桌面应用自己的 `ds-bot` profile 和数据目录。

```sh
sh scripts/swarm-upstream.sh --install-spec
```

**DSH Web**：如果是在 DSH Web 里使用 DS-Bot 插件，在该 DSH 环境安装：

```sh
dsh plugin --profile web add "$(sh scripts/swarm-upstream.sh --install-spec)"
```

在仓库根目录运行 `sh scripts/swarm-upstream.sh --check` 比较上游版本。准备升级时，用输出的正式发行标签和完整 SHA 执行 `sh scripts/swarm-upstream.sh --pin <发行标签> <完整SHA>`，再把候选版本安装到测试 profile。

在测试群验证管理员能批量派发两项任务、普通成员无调用权限，以及任务运行时停止群聊回复能取消子代理。若工具接口有变化，调整 DS-Bot 的接入代码，在 `ds-bot/` 目录运行下列检查：

```sh
npm run harness
node --import ./test/harness-resolve.mjs --test --test-force-exit test/scoped-tools-creation.test.js test/group-goal.test.js
npm run lint
```

将 `scripts/swarm-upstream.rev` 和必要的接入改动一起提交。插件升级与 DS-Bot 发行版合并各用一个提交，方便定位兼容问题。

## 群聊中的蜂群面板

打开群聊详情并展开「蜂群」，可以看到当前批次、执行模型、完成进度和每项任务的状态。面板展开时读取插件的实时状态，折叠后停止请求。批次在 DSH 的内存中，重启后面板不会恢复旧记录。

面板的「停止群聊工作」沿用群级停止入口。后端只在该面板选中的批次仍在当前群运行时执行停止。执行时会停止该群正在进行的其他工作。子代理数据目前只有任务状态和模型路由，面板不依赖成员之间的通信事件。
