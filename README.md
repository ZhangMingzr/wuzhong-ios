# 五中装备牌 · iPhone 版（GitHub Actions 出包）

这台 Mac 上的 Xcode 装不起来（下载到的安装包本身 SDK 残缺，连 `@import Darwin` 都过不去），所以改成用 GitHub 的 macOS 机器出包——它自带完整 Xcode，免费，不占你电脑。

## 现在这个版本有什么

- 纯 SwiftUI 原生 App，没有网页壳
- 主菜单（水墨底图 + 描金按钮）
- 卡牌图鉴：274 张全牌库，搜索牌名/编号，9 个筛选（攻击/防御/控制/装备/功能/大秦/三国/红星）
- 牌详情：牌面大图、星级、标签、逐条技能文案、编号
- 模式列表：9 个模式入口，没接引擎的置灰写「开发中」，但都能点进去看说明
- 设置（音效/音乐/震动开关）、关于

牌库数据是从安卓版 `CardLibrary` 直接导出的 `cards.json`（274 张），296 张贴图全部由安卓原有素材转格式得到，没有重新画任何美术。**对局引擎还没移植**，这是下一步的主要工作量。

## 出包步骤（三分钟）

1. 打开 github.com，新建一个仓库（Private 也行，名字随意，比如 `wuzhong-ios`）
2. 把本压缩包解压后，**把里面所有文件（含 `.github` 文件夹）拖进仓库页面的上传区**，点 Commit
   - 注意 `.github/workflows/build.yml` 必须传上去，这是出包脚本
3. 进仓库的 **Actions** 标签，左边选 `build-ios`，右边点 **Run workflow** → 绿色按钮
4. 等 3–5 分钟，任务变绿后点进去，页面最下方 **Artifacts** 里下载 `wuzhong-ios-ipa`，解开就是 `wuzhong-ios-0.1.0-unsigned.ipa`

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
