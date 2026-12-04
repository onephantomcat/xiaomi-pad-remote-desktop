# 第一次把安卓设备和电脑配对

准备好两台设备。电脑先运行 `start-remote.cmd`，等它显示 Sunshine 已就绪和电脑地址。跨网时先在安卓端打开 Tailscale 并连接。图中的用户名、地址和 PIN 仅用来演示，操作时用自己设备上显示的值。

## 1．在 Windows 创建 Sunshine 账号

在**被远控的电脑**上打开 [Sunshine 管理页](https://localhost:47990/)。第一次使用时，在 **Username** 中填自选用户名，在 **Password** 和 **Confirm password** 中输入同一个新密码，点 **Login**。浏览器再次要求登录时输入刚设置的账号。已经登录的人直接做下一步。

![Windows 上的 Sunshine 首次账号表单，依次是用户名、密码、确认密码和 Login](images/sunshine-account.png)

## 2．在安卓 Moonlight 添加电脑

打开 Moonlight 首页，点 **＋**。横屏平板的加号可能在左侧栏；竖屏设备通常在顶部。进入“手动添加电脑”后，填启动脚本显示的**电脑 IPv4**，点“确定”。跨网用电脑的 Tailscale 地址；连 Windows 移动热点时，可在安卓 Wi-Fi 详情里核对网关。

![安卓 Moonlight 手动添加电脑页面，在输入框填电脑地址后点确定](images/moonlight-add.png)

回到 Moonlight 首页，点刚出现的电脑图标。安卓屏幕会显示一个**四位 PIN**。让这个窗口保持打开。

## 3．在 Windows 输入安卓上显示的 PIN

在**电脑浏览器**直接打开 [Sunshine 配对页](https://localhost:47990/pin)。在有设备下拉框的版本中，选刚才发起请求的设备，再填安卓上当前显示的四位码，给它起个便于认出的名字，点 **Send**。若列表为空，回到安卓端重新点一次电脑图标。这样即使找不到顶部 PIN 标签也能配对。

![Windows 上的 PIN Pairing 表单，设备选择框下方依次为 PIN、设备名和 Send](images/sunshine-pin.png)

## 4．回到安卓，点 Desktop

进入刚配对的电脑，点显示器图案的 **Desktop**。打开远程 Windows 记事本，外接键盘轻点 `a`、`b`、`c` 各一次，确认出现 `abc`。下次从 Moonlight 选同一台电脑即可。

![安卓 Moonlight 已配对的应用列表，左侧为 Desktop，右侧为 Steam](images/moonlight-desktop.png)

安卓截图取自运行官方 Moonlight 12.2 APK 的横屏模拟器，Desktop 来自与独立 Sunshine 实例完成配对后的应用列表。Windows 两图取自 Sunshine 管理界面，表单使用演示数据。界面与图标属于各上游项目。[Sunshine](https://github.com/SunshineStream/Sunshine) · [Moonlight Android](https://github.com/moonlight-stream/moonlight-android)
