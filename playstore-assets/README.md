# DebitWatch — Google Play Store Assets

All assets in this folder match Google Play Console specifications (RGB PNG with no alpha for store graphics; H.264 `yuv420p` MP4 for video) and DebitWatch's brand palette (`#0F3D2E` deep forest green, `#7FD1AE` mint, `#F5B301` gold, Space Grotesk + Inter typography).

- **App Name:** DebitWatch
- **Suggested Play Store Title:** `DebitWatch: AutoPay Tracker` *(27 / 30 chars)*
- **Package Name (`applicationId`):** `com.debitwatch.app`

## Ready to upload

| Asset | File | Spec | Where to upload in Play Console |
|---|---|---|---|
| **App icon** | [debitwatch_icon_512.png](icon/debitwatch_icon_512.png) | `512 × 512` PNG (RGB, no alpha) | Store listing → App icon |
| **Icon master** | [debitwatch_icon_1024.png](icon/debitwatch_icon_1024.png) | `1024 × 1024` PNG | Archival / press / web |
| **Feature graphic** | [feature_graphic_1024x500.png](feature-graphic/feature_graphic_1024x500.png) | `1024 × 500` PNG (RGB, no alpha) | Store listing → Feature graphic |
| **Phone screenshots (7)** | [screenshots/01_home.png](screenshots/01_home.png) – [07_dark_home.png](screenshots/07_dark_home.png) | `1080 × 1920` PNG (9:16, RGB) | Store listing → Phone screenshots |
| **Raw screenshots** | [screenshots/raw/](screenshots/raw/) | `1280 × 2856` unframed captures | Backup / re-framing |
| **Preview video (16:9)** | [video/debitwatch_preview_1920x1080.mp4](video/debitwatch_preview_1920x1080.mp4) | `1920 × 1080` MP4, ~26.6s, 30fps, H.264 | Upload to YouTube, paste URL into Store listing → Video |
| **Preview video (9:16)** | [video/debitwatch_preview_1080x1920.mp4](video/debitwatch_preview_1080x1920.mp4) | `1080 × 1920` MP4, ~26.6s, 30fps, H.264 | YouTube Shorts / Reels / vertical ads |

## Android in-app icons & splash

- Adaptive icon + Android 13+ monochrome themed icon (`mipmap-anydpi-v26/ic_launcher.xml`, `drawable/ic_launcher_background.xml`, `drawable/ic_launcher_foreground.xml`, `drawable/ic_launcher_monochrome.xml`).
- Legacy launcher icons (`mipmap-{mdpi,hdpi,xhdpi,xxhdpi,xxxhdpi}/ic_launcher.png`).
- Branded splash logo (`drawable/ic_splash_logo.xml`, `launch_background.xml`).

## Notes for Play Console video upload

- Google Play does **not** accept direct `.mp4` uploads for the promo video — upload `debitwatch_preview_1920x1080.mp4` to YouTube (Public or Unlisted, ads/monetization turned **off**) and paste the YouTube URL into **Main store listing → Video**.
- For the **`READ_SMS` Permissions Declaration Form**, record a **separate short screen recording** on a real phone showing: the Prominent Disclosure dialog → OS permission prompt → SMS scan → Review screen adding recurring payments.
