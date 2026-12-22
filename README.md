# 五中装备牌 · iOS 版（原生 Swift / SwiftUI）

> **五中装备牌**是一款学生自制的校园卡牌对战游戏：垃圾桶盖、实心球、百岁山、红笔、铲车——学校里能抓到的东西全被画成了牌，谁先把对手的十点血打空，谁就是校园里的老大。274 张手绘牌，经典、极寒、操场草坪、排球场、狂轰乱炸、大秦、河流战争七种玩法，安卓 / Windows / Linux / iOS 三端同口径同步。

官网与安装包下载：https://4mf5d1wpcqtn0.doubao.link/app/app_17hmrwsftvg

**GitHub Release 也放了安装包**：[最新未签名 IPA（build-29）](https://github.com/ZhangMingzr/wuzhong-ios/releases/latest)，在 Releases 页面下载 `wuzhong-ios-1.0-sync29.ipa`，需自签安装。

关键词：五中装备牌、五中装备牌下载、校园卡牌对战、安卓卡牌游戏、学生自制卡牌游戏、五中战旗、卡牌对战。

## 这个版本有什么

- 纯 SwiftUI 原生 App，没有网页壳，iOS 13.0 及以上
- 完整对局：对手头像血条、战场牌、手牌、仓库、暂停、训练场、结算、市场三栏、设置、图鉴、段位与升段动画
- 卡牌图鉴：274 张全牌库，搜索牌名/编号，按攻击/防御/控制/装备/功能/大秦/三国/红星筛选
- 牌详情：牌面大图、星级、标签、逐条技能文案、编号
- 局内状态标签（晋/诸侯、冻手、集火、练肌肉、复活等），进对局带安卓同款入场动画
- 274 张牌数据与贴图全部由安卓原有素材导出转格式，没有重新画任何美术

## 仓库结构

- `Sources/` 原生 Swift 源码（App / Engine / Model / Theme / Battle / Gallery 等）
- `Resources/cards.json` 274 张牌的完整数据
- `Resources/Images/` 牌面贴图（构建时铺到 bundle 根目录）
- `.github/workflows/build.yml` GitHub Actions 在 macOS Runner 上出未签名 ipa

## 出包步骤（GitHub Actions）

1. 打开 github.com，新建一个仓库（名字随意，比如 `wuzhong-ios`）
2. 把本仓库所有文件（含 `.github` 文件夹）拖进仓库页面的上传区，点 Commit
   - 注意 `.github/workflows/build.yml` 必须传上去，这是出包脚本
3. 进仓库的 **Actions** 标签，左边选 `build-ios`，右边点 **Run workflow** → 绿色按钮
4. 等 3–5 分钟，任务变绿后点进去，页面最下方 **Artifacts** 里下载 `wuzhong-ios-ipa`，解开就是未签名 ipa

> 第一次点 Actions 时如果提示需要启用 workflow，点一下确认就行。

## 装到 iPhone 上

这是**未签名** ipa，必须自己签一次才能装（免费签名有效期 7 天，到期重签）：

- **Windows**：装 [Sideloadly](https://sideloadly.io)，插上 iPhone，把 ipa 拖进去，填你的 Apple ID，点 Start。装完在手机上「设置 → 通用 → VPN与设备管理」信任一下开发者
- **Mac**：同样用 Sideloadly，或用 Xcode 的 Devices 窗口装
- 想长期不掉签，需要 99 美元/年的 Apple Developer 账号，那时可以直接上 TestFlight

## 目录说明

```
Sources/            原生 Swift 源码
  App.swift         入口、主菜单、模式列表、关于、设置
  Model.swift       牌与技能的模型、牌库加载、贴图别名
  Theme.swift       配色、按钮样式、牌面卡片
  Gallery.swift     图鉴网格、搜索与筛选、牌详情
Resources/
  cards.json        274 张牌的完整数据
  Images/           296 张牌面贴图（jpg，构建时铺到 bundle 根目录）
  Icon-60@2x.png    App 图标（主菜单底图居中裁切）
  Icon-60@3x.png
  Info.plist        Bundle 配置（com.wuzhong.zhuangbeipai / 最低 iOS 15）
build.sh            一条命令编译 + 组 app + 签 + 打成 ipa
.github/workflows/build.yml   GitHub Actions 出包流程
```

## 本地编（有完整 Xcode 的 Mac）

```bash
bash build.sh
# 产物 build/wuzhong-ios-0.1.0-unsigned.ipa
```
