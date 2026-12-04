# 安卓设备远控 Windows：校园网连接与 UU 远程的免费替代方案

电脑留在宿舍，也能用安卓手机或平板在教室打开它的 Windows 桌面。电脑装 Sunshine，安卓端装 Moonlight，可以用触屏操作，也可以接键盘和鼠标。这套方案无需购买 UU 远程会员。局域网内直接连接；跨网时，两端使用 Tailscale 免费的个人方案。[Tailscale 个人方案](https://tailscale.com/pricing)

**已经配过对？** 把启动脚本保存到电脑桌面，双击运行，等窗口显示电脑地址。在安卓端连上 Tailscale，打开 Moonlight，点已保存的电脑，再选 **Desktop** 或恢复已有会话。[下载一键启动 CMD](https://github.com/onephantomcat/xiaomi-pad-remote-desktop/releases/latest/download/start-remote.cmd)

## 在校园网里怎么连

| 你在哪里 | 电脑上怎么启动 | 安卓端 Moonlight 里填什么 |
| --- | --- | --- |
| 在宿舍，两台设备接同一路由器，或手机连电脑热点 | 在 CMD 中运行 `start-remote.cmd --lan` | 电脑在这个局域网里的 IPv4 地址 |
| 都连校园网，但宿舍网线和教学楼 Wi-Fi 之间不能互访 | 两端登录同一 Tailscale 账号，双击 `start-remote.cmd` | 脚本显示的电脑 Tailscale 地址，形如 `100.x.y.z` |
| 手机用移动数据、手机热点或校外 Wi-Fi | 同上，宿舍电脑保持开机、联网且唤醒 | 已保存的同一个 Tailscale 地址 |

跨网连接无需向学校申请公网 IPv4 或配置路由器端口转发。Tailscale 会尝试点对点连接；如果校园网或移动网络的限制使直连失败，会尝试中继。中继距离远时，画面可能清楚，但点击、拖动仍会有延迟。具体体验取决于两端网络，可用下文的 `tailscale ping` 查看实际路径。[Tailscale 连接方式](https://tailscale.com/docs/reference/connection-types)

## 第一次安装

| 设备 | 软件 | 用途和下载 |
| --- | --- | --- |
| Windows 电脑 | Sunshine | 串流主机。普通 Intel/AMD 64 位电脑选择 Windows AMD64 安装包（MSI）。[官方发布页](https://github.com/SunshineStream/Sunshine/releases/latest) |
| 安卓手机或平板 | Moonlight | 在安卓设备自己的浏览器下载安装。小米 Pad 7 实测使用 [12.2 免 Root APK](https://github.com/moonlight-stream/moonlight-android/releases/download/v12.2/app-nonRoot-release.apk)，也可查看[新版](https://github.com/moonlight-stream/moonlight-android/releases/latest)。 |
| 电脑和安卓设备 | Tailscale | 跨网使用时，两端登录同一个个人账号。安卓端按提示允许 VPN 连接。[Windows 下载](https://tailscale.com/download/windows) · [安卓官方 APK 列表](https://pkgs.tailscale.com/stable/#android) |

### 1. 启动电脑端

安装软件后，双击 `start-remote.cmd`。脚本先检查 Sunshine 的串流接口。如果主机尚未就绪，它会启动已安装的 Windows 服务，或运行便携版，再等待编码器初始化。然后检查 Tailscale，显示供安卓端填写的电脑 IPv4 地址。启动已停止的系统服务时，Windows 可能弹出管理员确认窗口。

用便携版 Sunshine 时，可以把官方 ZIP 解压到 `%LOCALAPPDATA%\Programs\Sunshine-LAN`，使可执行文件位于 `Sunshine-LAN\Sunshine\sunshine.exe`。如果放在其他目录，可在 CMD 中指定路径后运行：

```bat
set "SUNSHINE_EXE=D:\Apps\Sunshine\sunshine.exe"
start-remote.cmd
```

脚本优先复用已就绪的主机，然后查找 `SunshineService`，最后才使用便携版路径。便携版沿用程序目录下的 `config\sunshine.conf`。首次创建此文件时，管理页限本机访问，UPnP 关闭。脚本按 Sunshine 的默认端口工作。

### 2. 在电脑上创建 Sunshine 管理账号

在 **Windows 电脑的浏览器**打开 [Sunshine 本机设置](https://localhost:47990/)。首次访问可能看到本机自签名证书提示，核对地址是这台电脑的 `localhost:47990`。看到 **Welcome to Sunshine!** 后，填写自己选的用户名、密码和确认密码，点 **Login**。如果浏览器再次要求登录，就输入刚设置的凭据。

这个账号用于管理这台电脑上的 Sunshine。Tailscale 使用单独的登录。若在安卓浏览器打开 `localhost`，访问的是安卓设备本身。

### 3. 在安卓手机或平板上配对

1. 跨网时先打开 Tailscale，确认电脑和安卓设备都在线。打开 Moonlight，点右上角 **＋**，填上表中适合当前网络的**电脑**地址。
2. 点 Moonlight 中的电脑图标，安卓端会显示四位配对码。让 Moonlight 停留在这个页面。
3. 在电脑浏览器打开 [Sunshine 的 PIN 页面](https://localhost:47990/pin)，输入四位码和自选的设备名，点 **Send**。
4. 回到 Moonlight，选择 **Desktop**。如果接了实体键盘和鼠标，打开 Windows 记事本，分别轻点 `a`、`b`、`c`，再试右键和滚轮。正常情况下会看到 `abc`。

两端的网络可随后切换。外出前要在电脑上完成首次配对，保持电脑开机、唤醒并联网。

### 只在同一路由器或电脑热点下使用

电脑和安卓设备在同一局域网时，可在 CMD 中运行 `start-remote.cmd --lan`。它会启动 Sunshine 并列出本机网卡地址。手机或平板连路由器 Wi-Fi 时填电脑有线或无线网卡的地址；连电脑的移动热点时填热点网卡地址。多块网卡中要选安卓设备能访问的那一块。部分校园网或访客 Wi-Fi 会隔离设备。

## 安卓端画质和鼠标设置

回到 Moonlight 首页点齿轮。先选分辨率和帧数，**最后调码率**，再进入 Desktop。下面这组适合先试远程写代码、看文档：

| Moonlight 安卓设置 | 起始值 |
| --- | --- |
| 视频分辨率 | 1080p |
| 视频帧数 | 30 fps |
| 视频码率 | 6 Mbps |
| 视频编码 | 自动；本次测试协商到 HEVC 硬件编码 |

在小米 Pad 7 外接键盘控制 Windows 11 的实测中，Moonlight 会话里的 A、B、C 各收到一次按下和松开，各写入一个字母。同一次异地测试中，把客户端码率从 12 调到 6 Mbps 后，使用者反馈画面清楚、滚动平稳。Tailscale 当时仍经中继，连续 12 次网络往返约 86–94 毫秒，鼠标点击的反馈仍有延迟。这个结果对应当时的网络。

- **小字模糊**：先看 Moonlight 的“视频分辨率”。电脑桌面分辨率与实际传到安卓设备的分辨率可能不同。局域网稳定后，可逐档提高分辨率和码率。
- **画面会停顿**：在 Moonlight 打开“启用性能信息”，滚动网页时观察网络丢帧和解码耗时。保持分辨率，先降码率作对照。
- **指针慢半拍**：接了实体键盘和鼠标时，在串流画面按 `Ctrl+Alt+Shift+C` 切换本地光标，再按一次可还原。它能改变指针的显示方式，远程点击结果仍要经网络返回。[Moonlight 快捷键](https://github.com/moonlight-stream/moonlight-android/releases)

## 连不上时

**Moonlight 找不到电脑。** 跨网时在 Moonlight 手动添加电脑的 Tailscale IPv4。在电脑的 CMD 里运行下面三行，按提示输入**安卓设备**的 Tailscale 地址。

```bat
tailscale status
set /p "ANDROID_IP=安卓设备的 Tailscale IPv4 地址："
tailscale ping "%ANDROID_IP%"
```

输出出现 `via DERP(...)` 表示经中继；出现对端网络地址表示点对点直连。能 ping 通说明两端 Tailscale 互通。如果 Moonlight 仍超时，再检查 Sunshine 是否就绪、Windows 防火墙规则和 tailnet 访问规则。[Tailscale 连接方式](https://tailscale.com/docs/reference/connection-types)

**便携版能打开管理页，安卓端却连不进来。** 确认入站规则允许 Sunshine 可执行文件。按地址手动添加时，串流所用的端口包括 TCP `47984、47989、48010` 和 UDP `47998–48000、48002、48010`。可在 Windows 防火墙高级设置中将规则限定到安卓设备的 Tailscale 地址；通过热点连接时要用安卓设备在热点下的地址。管理端口 `47990` 留给本机浏览器。使用 Tailscale 时，无需在路由器上向公网转发这些端口。[Moonlight 官方连接指南](https://github.com/moonlight-stream/moonlight-docs/wiki/Setup-Guide)

**配完对仍然输入异常。** 先在安卓设备自己的便签里轻点 `abc`，然后在 **Moonlight → Desktop → Windows 记事本**里重复一次。若同时开着 RustDesk 或 ToDesk，先确认正在操作的窗口属于 Moonlight。测试用的电脑曾在 RustDesk 会话里收到多次按下，换到 Moonlight 后复测正常。

**重启电脑后之前的页面显示拒绝连接。** 双击 CMD，等出现“Sunshine 已就绪”，再刷新电脑上的管理页。配对信息保存在 Sunshine 配置目录里；重复运行脚本会复用它。若命令行提示需要登录或设备审批，按提示在 Tailscale 完成后重试。

## 启动命令

| 命令 | 行为 |
| --- | --- |
| `start-remote.cmd` | 启动 Sunshine、检查或连接 Tailscale，显示电脑地址，保留窗口便于阅读 |
| `start-remote.cmd --lan` | 启动 Sunshine，列出局域网地址 |
| `start-remote.cmd --no-pause` | 相同流程，运行后直接退出，适合在已有终端调用 |

脚本返回 `0` 表示所选模式就绪，`1` 表示组件未就绪，`2` 表示参数错误。关掉脚本窗口后，串流服务继续运行。这个项目只发布启动脚本与教程；Sunshine、Moonlight 和 Tailscale 均从各自的官方渠道安装。

## 许可

本项目的脚本和教程使用 [MIT 许可](LICENSE)。上游软件按各自条款分发。
