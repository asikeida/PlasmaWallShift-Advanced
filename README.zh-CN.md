# WallShift 高级版

这是基于 [PlasmaWallShift](https://github.com/luwisp/PlasmaWallShift) 的 KDE Plasma 6 壁纸插件。支持本地图片、可选视频、20 种过渡和贝塞尔曲线。许可证为 GPL-3.0-or-later。

## 安装与更新

在 Arch Linux 上，从本地仓库执行 `makepkg -si` 可安装插件及命令行工具。已有用户目录版本时，先确认是否会覆盖系统版本。仅使用 KDE 壁纸压缩包时，包内不含命令行、KWin 脚本及 systemd 服务。

源码安装可使用 `make install`，更新使用 `make upgrade`。命令行需要 python-dbus 和 python-gobject，视频需要 Qt Multimedia 及对应解码器。新功能采用 Plasma 的 D-Bus QML 模块，旧版 Plasma 缺少该模块时，命令行与部分节能功能不可用。

## 使用

在桌面壁纸设置中选择 WallShift 高级版，添加文件夹并应用。按文件名、修改时间或随机顺序切换。扫描会跳过隐藏目录，递归扩展最多 1024 个文件夹，绝对路径的分段数须低于 48。循环链接可能产生重复条目。

- 右键菜单支持上一张、暂停、收藏、下一张收藏、复制路径及在 Dolphin 中定位。播放历史最多保存 50 个不同路径。历史、收藏和随机播放进度以路径形式保存在 Plasma 配置中。
- 移到回收站使用 gio，过渡期间不可用。更改目录后，只播放仍在当前列表中的收藏。
- 视频默认关闭、静音。可调节速度、音量、播放次数、片段起点和长度。长度为 0 表示播放到结尾。无法定位的媒体可能从头播放。
- 全屏和最大化窗口检测以任务管理器报告为准。可选择电池供电时暂停视频。暂停不会强制释放解码器。
- 在动画设置中保存一个预设，或复制 JSON 后导入。导入只接受动画参数。新增效果需在随机池中手动勾选。
- 自动强调色会调用 plasma-apply-colorscheme，影响整个桌面的强调色。建议只在一块屏幕启用。关闭功能后需自行恢复原配色。
- 切换脚本默认关闭。启用后执行自己创建的可执行文件 `~/.config/wallshift/on-change`，第一个参数为壁纸绝对路径，第二个参数为屏幕名。仅使用自己信任的脚本。

## 命令行

```sh
wallshift current
wallshift next --screen DP-1
wallshift previous
wallshift pause
wallshift resume
wallshift random
wallshift history
wallshift favorite
wallshift favorites
wallshift reload
wallshift show "/home/user/Pictures/example.jpg" --screen DP-1
wallshift sync "/home/user/Pictures/example.jpg"
wallshift spread
```

默认发送到所有加载了插件的屏幕。每块屏幕可分别配置文件夹和动画。sync 要求各屏幕列表中包含同一文件。静态全景需各屏均启用全景选项，使用相同填充模式，再同步到同一张图片。可先暂停自动轮播。spread 在各屏可播放文件相同且数量足够时分配不同壁纸。两者均为单次命令。

## 验证

`make integration` 运行 QtTest、临时 D-Bus 双向通信、模拟配置下的桌面交互及 FFmpeg 合成视频测试。`make release-check` 检查 Shader、翻译、QML、服务文件、打包结构和 AppStream 元数据。需要 Qt 工具、Qt Shader Tools、gettext、FFmpeg、systemd 和 AppStream。

真实桌面验收时，请分别检查锁屏、全屏游戏、电池、混合缩放多屏和高分辨率视频。对相同媒体记录静态、播放和遮挡后 plasmashell 的 CPU、内存、GPU 解码负载。不要用离屏测试耗时代替桌面功耗数据。
