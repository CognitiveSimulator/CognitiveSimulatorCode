# Cognitive Simulator — 无 Mac 云端打包上架 iOS App Store 全流程指南

本指南适用于 **只有 Windows 电脑 + 一部 iPhone（没有 Mac）** 的开发者，使用 **Codemagic 免费 M2 Mac 云端编译** 将本项目直接推送至 iPhone `TestFlight` 并提交 App Store 审核。

---

## 第一步：在 iPhone 上开通 Apple 开发者账号（只需一次）

1. 在 iPhone 的 App Store 搜索并安装苹果官方 **`Apple Developer`** 应用。
2. 登录你的 Apple ID，点击 **Account（账户）→ Enroll Now（立即注册）**。
3. 填写个人姓名、地址、手机与身份证验证信息，使用支付宝或微信支付年费 **¥688/年（约 \$99/年）**。
4. 通常 **24–48 小时** 内审核通过。

---

## 第二步：在网页端创建 App ID 与 `.p8` 云端签名密钥

在 Windows 浏览器中完成，全程无需 Mac：

1. **创建 Bundle ID**：
   - 登录 [developer.apple.com](https://developer.apple.com/account) → **Certificates, Identifiers & Profiles** → **Identifiers** → 点击 `+` → 选择 **App IDs** → **App**。
   - Description 填 `Cognitive Simulator`，Bundle ID 选 Explicit 并填入 `com.cognitivesimulator.app`（如被占用可改为 `com.你的拼音.cognitivesimulator` 并同步修改 `codemagic.yaml` 和 `ios/Runner.xcodeproj/project.pbxproj` 中的 Bundle ID）。
2. **在 App Store Connect 新建应用**：
   - 登录 [appstoreconnect.apple.com](https://appstoreconnect.apple.com) → **Apps** → `+` → **New App**。
   - 平台选 **iOS**，名称填 `Cognitive Simulator`，主语言选 **English (U.S.)**，Bundle ID 选刚创建的 ID，SKU 填 `cognitive-simulator-01`。
   - 进入该 App 页面 → **App Information**，记下页面里的数字 **Apple ID**（例如 `6741234567`），填入本项目根目录 [codemagic.yaml](file:///D:/ab/CognitiveSimulator/codemagic.yaml) 的 `APP_STORE_APPLE_ID`。
3. **生成 App Store Connect API 密钥（`.p8`）**：
   - 在 App Store Connect 顶部点 **Users and Access → Integrations → App Store Connect API → Team Keys → `+`**。
   - 名称填 `codemagic_asc_key`，权限选 **Admin**。
   - 点击 **Download API Key** 下载 `.p8` 文件（仅能下载一次，请妥善保存），同时记下页面的 **Issuer ID** 和 **Key ID**。

---

## 第三步：推送代码到 GitHub 并用 Codemagic 一键云端编译

### 配置 Google AdMob 激励广告

首次测试时将两个变量都留空，构建会使用 Google 的 iOS 测试广告。正式投放前，在 AdMob 中为本应用创建 iOS 应用和激励广告单元，配置“隐私权和消息”，并在 Codemagic 的工作流环境变量或 GitHub Actions 的仓库变量中设置下列两项。

| 变量 | 在 AdMob 中复制的内容 |
| --- | --- |
| `ADMOB_IOS_APP_ID` | iOS 应用 ID，包含 `~` |
| `ADMOB_IOS_REWARDED_ID` | 激励广告单元 ID，包含 `/` |

两条云端工作流都通过 `bash scripts/build_ios.sh ipa --release` 注入配置。只填一项或发布商编号不匹配会中止构建。直接运行 `flutter build ipa` 默认使用测试 ID。使用测试广告在真机检查取消、提前关闭、断网重试、完整观看后单项解锁和重启存档。使用自己的 ID 调试时，请先在 AdMob 注册测试设备。提交前确认构建已采用正式 ID。

1. 在 GitHub 创建一个私有仓库（例如 `cognitive-simulator`），在 Windows 终端推送本项目：
   ```powershell
   git init
   git add .
   git commit -m "Initial release of Cognitive Simulator"
   git branch -M main
   git remote add origin https://github.com/你的用户名/cognitive-simulator.git
   git push -u origin main
   ```
2. 用 GitHub 账号登录 [codemagic.io](https://codemagic.io)（免费额度 **500 分钟/月 M2 Mac**，私有仓库免费可用）。
3. 进入 **Teams → Personal Account → Integrations → Developer Portal → Connect**，填入上一步的：
   - Integration name：`codemagic_asc_key`（与 `codemagic.yaml` 保持一致）
   - Issuer ID、Key ID、上传 `.p8` 文件。
4. 点击 **Add application** 导入你的 GitHub 仓库，选择 **`codemagic.yaml`** 模式，点击 **Start new build** → 选择 `ios-appstore-release`。
5. 等待约 **6–8 分钟**，Codemagic 会自动在云端 M2 Mac 上签发证书、编译签名 `.ipa` 并直接上传到你的 App Store Connect `TestFlight`！

---

## 第四步：在 iPhone 和 iPad 上真机测试并提交 App Store 审核

1. 在 iPhone 和 iPad 上用 **TestFlight** 安装构建。检查冷启动、游戏中旋转设备和从后台恢复时，游戏始终保持正向竖屏。确认 iPhone 大厅为两列、iPad 大厅为三列，返回、暂停和底栏按钮都在安全区内。
   - 仅向 iPhone 和 iPad 分发时，在 App Store Connect 的 **定价与销售范围** 中分别取消 [Apple 芯片 Mac](https://developer.apple.com/help/app-store-connect/manage-your-apps-availability/manage-availability-of-iphone-and-ipad-apps-on-macs-with-apple-silicon/) 和 [Apple Vision Pro](https://developer.apple.com/help/app-store-connect/manage-your-apps-availability/manage-availability-of-iphone-and-ipad-apps-on-apple-vision-pro/) 的可用性并保存。Xcode 运行目标和商店销售范围需要分别设置。
2. 将 `tools/privacy_site/index.html` 托管到免费的 GitHub Pages（仓库 Settings → Pages），获得你的隐私政策网址（Privacy Policy URL）与支持网址（Support URL）。
3. 回到网页端 **App Store Connect → 你的 App → 1.0 Prepare for Submission**：
   - **Screenshots**：按[苹果截图规格](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications)分别准备 iPhone 和 13 英寸 iPad 的竖屏截图。运行 `flutter test test/screenshots_test.dart` 可在 `assets/store_screenshots/` 和它的 `ipad/` 子目录中生成两组预览。提交前核对真机效果，确保上传的图片没有透明通道。
   - **Build**：选中刚刚 TestFlight 构建成功的 `1.0.0` 版本。
   - **App Privacy** 按实际广告设置、归档隐私报告及 [Google SDK 数据披露说明](https://developers.google.com/admob/ios/privacy/data-disclosure) 填写。核对广告数据、标识符、粗略位置、互动和诊断信息。
   - **Age Rating** 按实际内容及广告情况填写问卷，并在 AdMob 核对广告内容分级。
   - 点击 **Add for Review → Submit to App Review**，通常 24–48 小时内完成苹果审核上架！

---

## 附：可直接粘贴的 App Store 英文商店文案（含防拒审免责声明）

- **Name**: `Cognitive Simulator`
- **Subtitle**: `16 Mind Tests & Skill Drills`
- **Keywords**: `reaction time,aim trainer,memory test,stroop,schulte table,cps test,brain training,focus,cognitive`
- **Description**:
  > Train speed, precision, memory, attention, perception, and spatial thinking in one portrait app.
  >
  > **11 Core Assessments (6-Domain Cognitive Profile)**
  > - Reaction Time · CPS Click Speed (Speed)
  > - Aim Trainer · Schulte Table 4×4–8×8 (Precision)
  > - Sequence Memory · Number Memory (Memory)
  > - Object Tracking · Stroop Test (Attention)
  > - Time Perception · Colour Discs (Perception)
  > - Mental Rotation (Spatial)
  >
  > **5 Bonus Skill Games**
  > - Tap Counter, Tap Clicker, Key Check, Coreball (Levels 1–80), and Dino Run.
  >
  > **Built for Privacy & Focus**
  > - No account required. Scores stay on your device. Watch a rewarded ad online to unlock each bonus game.
  > - Native haptics, custom synthesized sound effects, and per-mode local leaderboards.
  >
  > *Disclaimer: Cognitive Simulator is a collection of cognitive exercises and casual skill games for personal practice and entertainment. It is not a medical device and does not diagnose medical or visual conditions.*
