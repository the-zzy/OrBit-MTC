# 安装与交接

把压缩包中的 `mes-video` 目录解压到助手的技能目录，也可以从解压目录直接运行脚本。命令在 `mes-video` 目录执行。运行环境为 Windows 交互式桌面、Windows PowerShell、Python 3.12 和已登录的 OrBit 客户端。

```powershell
py -3.12 -m venv .venv
.venv\Scripts\python.exe -m pip install -r requirements.txt
.venv\Scripts\python.exe -I scripts\orbit_smoke.py
```

## 配置测试环境识别

复制 `examples/catalog.example` 到指定目录，以测试环境简称命名，例如 `site-test`。填写客户端状态栏显示的服务器地址和库名。每个地址与库名组合只保留一个环境条目。配置文件只存身份信息，数据库账号和密码由团队各自管理。

```powershell
$env:ORBIT_MES_CATALOG_DIR = 'C:\path\to\catalog'
.venv\Scripts\python.exe -I scripts\orbit_smoke.py
.venv\Scripts\python.exe -I scripts\orbit_smoke.py SITE --env site-test
```

无用例参数时只识别窗口。运行用例前需要唯一一个可验证的、非最小化的测试客户端。可先选一个已部署的命令做冒烟。命令支持 PCNF、WKCT、PCNQR、DSSS、SITE、PQPN、SMTK。WKCT-read 另验证列表与详情结构。不同工厂部署的插件可能不同。

遇到阻塞弹窗，先根据提示处理，再确认窗口、环境和当前页面。若测试客户端已停在 PLUG，可加 `--from-plug` 从该页重新执行单个插件的定位与预览。

## 录制及可选能力

基础导航依赖 pywin32。截图和录制需要 Pillow 和 ffmpeg，依赖文件包含 imageio-ffmpeg。中文配音需要本机中文 SAPI 语音。录制业务窗口前先核对它是测试窗口。

```powershell
.venv\Scripts\python.exe -I scripts\mes_video.py probe
```

截图可用 `video_capture.py snapshot`。命令先核验测试环境，默认截主窗口。独立弹窗用 `--hwnd` 指定，同一进程内才会截取。已有文件会保留。

```powershell
.venv\Scripts\python.exe -I scripts\video_capture.py snapshot --env site-test --out var\evidence\site.png
```

主窗口录屏只包含该窗口自己的画面。插件预览等独立弹窗需要单独截图。边操作边录时先等 `.ready`，操作结束写入 `--stop-file` 优雅收尾，再按实际时间点生成配音字幕。验收 MP4 时检查视频能完整解码、配音轨有声音、抽帧能看到字幕。外挂字幕文件可随成片保留。

完整 OrBitMES 仓库可通过 `ZHUO_E2E_WORKSPACE` 连接现有元数据工具。独立技能包提供本地客户端驱动和录制。依赖仓库的现场元数据拉取需要团队自己的工作区与配置。
