# airplay-accept — 自动接受 AirPlay 投屏请求

iPhone / iPad / Mac 投屏到本机时，macOS 的 `AirPlayUIAgent` 会弹确认框。本工具自动按下「接受 / Accept」。

## 为什么快

- **通知驱动**：注册 AX 窗口创建 / 焦点 / 激活通知，窗口一出现立刻扫描点击，典型延迟 < 100ms
- **连扫**：通知到达后按 0 / 50 / 120 / 250 / 500 / 1000ms 补扫，防止窗口刚创建、按钮还没进 AX 树
- **慢轮询兜底**：0.5s 一次全量扫描，通知丢了也不会漏
- 日志每行带 `[+x.xxx s]` 时间戳，可直接看到从启动到点击的真实耗时

## 为什么可靠

- 双重匹配：先按本地化的「接受 / 允许 / Accept…」标题精确匹配（忽略大小写、空白，标题为空时读 `description`）；找不到就用对话框默认按钮（默认按钮就是接受）
- 监听 `AirPlayUIAgent`、`ControlCenter`、`NotificationCenter`（实测本机确认框由 NotificationCenter 的 AXSystemDialog 承载，按钮文案在 description 里）
- 只在 `AirPlayUIAgent` 上使用默认按钮兜底；`ControlCenter` 必须出现明确的「接受」按钮才点；`NotificationCenter` 还要求窗口文字含 AirPlay/隔空播放/镜像等关键字，避免误点别的系统弹窗
- 窗口用 `AXWindowNumber` 做身份，同一窗口 2 秒内只点一次；点击失败不记录，下一次补扫自动重试
- 监听 App 启动事件，`AirPlayUIAgent` 按需拉起时立刻挂上观察者
- 未授权时等待授权（最多 120s）而不是直接退出，配合 launchd 不会反复重启刷屏

## 使用

```sh
./build.sh                          # 编译
./airplay-accept --dry-run --once   # 演练：看能否识别窗口/按钮，不点击
./airplay-accept                    # 常驻自动接受，Ctrl-C 退出
./airplay-accept --once             # 只扫一次
```

首次运行会要求「辅助功能」权限：

> 从 Release 下载的二进制若被 Gatekeeper 拦截，先执行 `xattr -d com.apple.quarantine ./airplay-accept`。

系统设置 > 隐私与安全性 > 辅助功能 → 点 `+` 加入本目录的 `airplay-accept`（或允许运行它的终端）并勾选。

> 重新编译后如果失效，把辅助功能里的旧条目删掉再加一次。

## 系统侧前提

系统设置 > 通用 > 隔空播放与接力 > **隔空播放接收器**：打开，「允许隔空播放」选「当前用户」或「所有人」。

如果开了「要求密码」，Mac 会显示 4 位验证码、需在发送端输入，这一步脚本代替不了；要全自动就关掉密码。

## 开机自启（可选，需你自己执行）

```sh
./install.sh
tail -f ~/Library/Logs/airplay-accept.log    # 平时只看日志，不用反复手动跑程序
```

卸载：

```sh
launchctl bootout "gui/$(id -u)/com.local.airplay-accept"
rm ~/Library/LaunchAgents/com.local.airplay-accept.plist
```

## 维护注意

- 辅助功能授权绑定**绝对路径**：LaunchAgent 的 `ProgramArguments` 必须指向被勾选的那份二进制，换路径会失效
- **不要再重编译**：新 cdhash 会被 TCC 当成另一个程序，需要在辅助功能里重新勾一次
- 日志实时依赖 plist 里的 `NSUnbufferedIO=YES`，去掉会卡缓冲
- 改代码前先 `cp airplay-accept airplay-accept.bak` 备份当前已授权二进制；新版本需要重新勾选辅助功能

## 局限

- 只处理 `AirPlayUIAgent`（兜底再看 `ControlCenter`）的可见窗口；第三方 App 自带的接收器不适用。
- 「要求密码」的验证码无法代输。
- 全自动接受意味着**同一网络内被允许的设备都能直接投屏**，不需要你确认；建议「允许隔空播放」保持「仅限当前用户 / 联系人」，或只在需要时启动本工具。
