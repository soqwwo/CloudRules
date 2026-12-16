# 云端规则（CloudRules）

一个极简 iOS 应用：分别从云端拉取「免白规则」和「离线规则」，取到后可预览、导出到「文件」App、或直接分享。

## 功能

- 两个选项：**获取免白规则** / **获取离线规则**
- 获取成功后分别显示「免白规则已获取」/「离线规则已获取」，并显示大小、行数、更新时间
- 一键**查看**全文、**导出**为 .txt、**分享**给他人（微信/QQ/AirDrop 等）
- 拉到的规则自动保存在本机，下次打开还在
- 设置里可以改接口地址（主地址 + 备用地址），服务器换了地址也能自己改，不用重装

## 默认接口

| 规则 | 默认主地址 | 备用地址 |
| --- | --- | --- |
| 免白规则 | `http://zf.yyyxs.asia/jyp/hs` | `https://pastebin.com/raw/DE6BAkh4` |
| 离线规则 | `http://zf.yyyxs.asia/jyp/pz` | `https://pastebin.com/raw/Si437sH5` |

主地址取不到时会自动回落备用地址（可在设置里关掉）。

## 自行编译

需要 macOS + Xcode，以及 [XcodeGen](https://github.com/yonaskolb/XcodeGen)：

```bash
brew install xcodegen
xcodegen generate
open CloudRules.xcodeproj
```

或者直接推到 GitHub，仓库自带 Actions 工作流，push 后自动构建，产物在 Actions 的 Artifacts 里（`CloudRules-ipa`）。

## 安装（未签名 IPA）

工作流产出的 IPA 是**未签名**的，需要自己签名安装：

- **Sideloadly**（Windows / macOS）：拖入 IPA，登录 Apple ID，签名安装
- **AltStore / SideStore**：导入 IPA 后安装
- 有开发者证书的，用 Xcode 打开工程直接真机运行也可以

首次打开需要在 iOS「设置 → 通用 → VPN与设备管理」里信任对应描述文件。

## 说明

应用只做三件事：请求接口、保存文本、导出/分享。没有账号、没有统计、没有后台。
