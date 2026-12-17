# AHU-AIO

安徽大学校园多合一客户端。课表、成绩、一卡通、通知，一个 App 搞定。

[![Release](https://img.shields.io/github/v/release/MoeclubM/AHU-AIO)](https://github.com/MoeclubM/AHU-AIO/releases)
[![License](https://img.shields.io/github/license/MoeclubM/AHU-AIO)](LICENSE)
[![Flutter](https://img.shields.io/badge/Flutter-3.50+-02569B?logo=flutter&logoColor=white)](https://flutter.dev)

## 功能

| 模块 | 说明 |
|------|------|
| 课表 | 周次切换、当前周高亮、过滤未知课程 |
| 成绩 / 培养方案 | 教务与微教务双通道查询 |
| 一卡通 | 一码通支付、余额查询、充值 |
| 空闲教室 | 按校区 / 教学楼 / 时段检索 |
| 通知公告 | 教务通知与校内公告同步 |

新安装默认使用 [Prism UI](https://github.com/chen08209/prism_ui)，升级时保留原先的 Miuix / Material 3 选择。可在「设置 → 主题设置 → 界面风格」切换：

- Prism UI：浮动导航、分段控件与独立的玻璃效果开关，横屏和平板使用侧栏。
- Material 3：使用 Flutter 官方 NavigationBar / NavigationRail、TabBar、列表、表单、日期选择器和对话框。
- Miuix：沿用原有的悬浮和贴底两种导航，表单、滑块、下拉刷新、日期选择与通知使用 Miuix 组件。

## 安装

从 [Releases](https://github.com/MoeclubM/AHU-AIO/releases) 下载最新 `AHU-AIO-Beta-Android-arm64.apk` 安装到 Android 设备。

**登录**

| 入口 | 凭据 |
|------|------|
| 微教务 / 一卡通 | 统一身份认证（学号） |
| 安大教务 | 统一身份认证（支持独立密码） |

已保存密码时，微教务、安大教务与一卡通会各自恢复过期会话。独立模式优先使用该平台的密码；只有允许保存统一密码时才使用统一密码兜底。并发请求合并认证，失败后冷却 30 秒。主动退出后停止自动登录，未保存凭据或学校要求验证时仍须手动完成认证。

余额、课表等只读请求至多自动重试一次。下单、支付、发码、绑定和选退课不会自动再次提交，请先核对操作结果。

## 开发

```bash
# 依赖
flutter pub get

# 运行
flutter run

# 静态检查（提交前请确保通过）
flutter analyze

# 测试
flutter test
```

要求：Flutter `>=3.50`，Dart `>=3.13`。CI 使用 Flutter 3.50.3，依赖版本见 `pubspec.lock`。

发布流程见 [CI 说明](.github/CI_README.md)。

## 贡献

Issue / PR 均欢迎。改代码前请跑通 `flutter analyze` 与 `flutter test`。
