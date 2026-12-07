[中文](README.md) · [English](README.en.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Português](README.pt-BR.md)

# AirPlay 自动接受

用 Windows 上的 TuneBlade 等工具把音频投到这台 Mac 时，每次连接 macOS 都会弹一个「是否允许 AirPlay」的确认框，必须手点「接受」。这个工具帮你自动点。

- 弹窗一出现就点，通常 0.1 秒内
- 装一次，登录后自动运行，重启电脑也不用管
- 支持 Intel 和 Apple Silicon 两种 Mac（macOS 13 及以上）

## 使用场景

- **主要用途：Windows → Mac 投音频。** 在 Windows 上用 [TuneBlade](https://www.tuneblade.com/)（或其它第三方 AirPlay 发送端）连到这台 Mac，macOS 每次都会弹确认框，用本工具免去手点。
- **Apple 设备（iPhone / iPad / Mac）**：一般不需要——系统通常会直接接受或已有信任；偶尔弹框时本工具同样能处理。
- 凡是会弹出「接受 / 拒绝」确认框的 AirPlay 接收请求，都适用。

## 安装（3 步）

### 1. 下载

到 [Releases](https://github.com/JesseBa1/airplay-accept/releases/latest) 下载 `airplay-accept-v1.0.1.zip`，解压到**一个固定的文件夹**（例如「文稿」里新建一个 `AirPlay自动接受`）。

> 解压后**不要挪动**这个文件夹，后面挪动需要重新授权。

### 2. 运行安装脚本

在解压出来的文件夹里，**右键**点 `install.command`（安装）→ 选「打开」→ 再点一次「打开」。

会弹出一个终端窗口，自动完成注册和环境检查，并打开「辅助功能」设置页。看到 **3/3 完成** 就可以关掉终端窗口。

### 3. 授权

在刚打开的「系统设置 > 隐私与安全性 > 辅助功能」里：

1. 点左下角的 **＋**
2. 选中解压文件夹里的 `airplay-accept`（终端里也打印了完整路径）
3. 把 **airplay-accept** 的开关打开

做完这三步就生效了。之后投屏时弹窗会自己消失，不需要你点。

## 怎么确认装好了

投一次屏试试：

- 弹窗一闪而过、直接连上 → 成功
- 想知道细节，可看日志：

```sh
tail -f ~/Library/Logs/airplay-accept.log
```

看到下面这行说明程序在运行：

```
[airplay-accept] 就绪（自动接受），监听 AirPlayUIAgent / ControlCenter / NotificationCenter
```

每次自动点击还会留一行记录（`按钮="Accept" … -> 已点击`）。

## 卸载

在文件夹里**右键** `uninstall.command` → 「打开」。

或者手动执行：

```sh
launchctl bootout "gui/$(id -u)/com.local.airplay-accept"
rm ~/Library/LaunchAgents/com.local.airplay-accept.plist
```

最后到「系统设置 > 隐私与安全性 > 辅助功能」里删除 **airplay-accept**。

## 常见问题

**双击 `install.command`，提示「无法打开，因为来自身份不明的开发者」**

右键 → 打开 → 再点「打开」。如果还不行，打开「终端」，粘贴（把路径换成你的解压位置）：

```sh
xattr -dr com.apple.quarantine ~/Documents/AirPlay自动接受
```

**投屏还是弹窗，日志也没有新行**

先确认辅助功能里 `airplay-accept` 的开关是打开的；然后在终端执行一次让程序重新读权限：

```sh
launchctl kickstart -k "gui/$(id -u)/com.local.airplay-accept"
```

仍不行就把 `~/Library/Logs/airplay-accept.log` 最后几行发到 Issues。

**每次还要在发送端输 4 位密码**

系统设置 > 通用 > 隔空播放与接力 > 隔空播放接收器，关掉「要求密码」。验证码只能手动输，脚本代替不了。

**日志在哪里**

`~/Library/Logs/airplay-accept.log`

**换 Mac / 移动了文件夹**

重新执行一次 `install.command`，并在辅助功能里重新勾选（授权是按文件路径记的）。

## 从源码构建（开发者）

```sh
./build.sh          # 生成 universal 二进制（x86_64 + arm64）到当前目录
OUT=dist/airplay-accept ./build.sh   # 或输出到指定位置
```

需要 Xcode Command Line Tools（`xcode-select --install`）。

## 原理与说明

- 用 macOS 自带的「辅助功能」接口监听系统确认框并点击「Accept」，不注入任何系统进程、不改系统文件。
- 实测本机的确认框由 `NotificationCenter` 的 `AXSystemDialog` 承载，按钮文案在 `description` 里（标题为空），程序对这种情况做了兼容。
- 同时监听 `AirPlayUIAgent`、`ControlCenter`、`NotificationCenter`；窗口一出现立即点击，另有 0.5 秒轮询兜底。
- 不依赖发送设备的名称，也不依赖系统语言：优先按本地化的「接受 / 允许 / Accept…」按钮匹配；文字里没有 AirPlay 字样时，只要有成对的「拒绝」按钮且是系统对话框也认。iPhone、iPad、Mac 等名称不同的设备都能处理。
- 只处理本机的确认框；第三方投屏软件自带的接收器不适用。

## 安全提醒

自动接受意味着**同一网络下、被允许的设备可以直接投屏**，不再询问你。建议「允许隔空播放」保持「仅限当前用户 / 联系人」，或只在需要时打开本工具。

## 贡献者

- [JesseBa1](https://github.com/JesseBa1) — 需求、测试与发布
- DeepSeek — 代码协作

## 维护注意

- 辅助功能授权绑定**绝对路径**：文件夹移动、二进制重新编译都会失效，需要重新勾选一次。
- 日志实时输出依赖 LaunchAgent 里的 `NSUnbufferedIO=YES`，去掉会卡缓冲。
