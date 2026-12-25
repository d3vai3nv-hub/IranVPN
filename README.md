# IranVPN

[فارسی](#فارسی) · [English](#english)

<p align="center">
  <img src="./home.png" width="200" alt="Home">
  <img src="./connected.png" width="200" alt="Connected">
  <img src="./places.png" width="200" alt="Countries">
  <img src="./profile-speed-all.png" width="200" alt="Profiles">
</p>

<p align="center">
  <img src="./android-start.png" width="200" alt="Android: first start">
  <img src="./android-connected.png" width="200" alt="Android: connected">
  <img src="./android-apps.png" width="200" alt="Android: choice of apps">
</p>

<div dir="rtl">

## فارسی

یک برنامهٔ ویندوز و اندروید برای دسترسی به اینترنت آزاد. یک دکمه دارد و خودش اتصالی را پیدا می‌کند که روی اینترنت تو جواب می‌دهد.

### دانلود

- **ویندوز:** [IranVPN-1.4.0.exe](https://github.com/d3vai3nv-hub/IranVPN/releases/tag/v1.4.0)
- **اندروید:** [IranVPN-Android-1.4.5.apk](https://github.com/d3vai3nv-hub/IranVPN/releases/tag/android-v1.4.5)

### ویندوز

فایل exe را بگیر و باز کن. نصب لازم نیست. ویندوز ۱۰ یا ۱۱، ۶۴ بیتی.

فایل امضای دیجیتال ندارد، برای همین ممکن است ویندوز هشدار بدهد. برای مطمئن شدن از سالم بودن فایل، SHA-256 آن را با مقدار صفحهٔ دانلود مقایسه کن:

```powershell
Get-FileHash .\IranVPN-1.4.0.exe
```

### شروع در ویندوز

۱. اگر VPN دیگری روشن است، خاموشش کن.
۲. روی دکمهٔ وسط بزن.
۳. در حالت «کل سیستم» ویندوز اجازه می‌خواهد. «Yes» را بزن.

### اندروید

اندروید ۱۰ به بالا، گوشی ۶۴ بیتی (arm64).

۱. فایل APK را روی گوشی دانلود و باز کن. اگر گوشی پرسید، نصب از مرورگر را برای همین بار اجازه بده.
۲. برنامه را باز کن و «شروع» را بزن. یک بار شرایط Cloudflare WARP و Psiphon را می‌پرسد. اگر قبول نکنی، برنامه بدون آن‌ها کار می‌کند.
۳. دکمهٔ وسط را بزن و اجازهٔ VPN اندروید را قبول کن.

- **انتخاب برنامه‌ها:** در تنظیمات می‌توانی بگویی کدام برنامه‌های گوشی از VPN رد شوند.
- **مصرف اینترنت:** برنامه بعد از وصل شدن، بقیهٔ روش‌ها را در پس‌زمینه آزمایش می‌کند. این کار حدود ۷ دقیقه و تا حدود ۶۵ مگابایت مصرف دارد.
- **نسخهٔ تازه:** این اولین نسخهٔ اندروید است. در شبیه‌ساز و روی یک گوشی واقعی آزمایش شده، ولی نه روی همهٔ مدل‌ها. اگر ایرادی دیدی، در [چنل تلگرام](https://t.me/DEV_ENV_tech) بگو.

### امکانات

- **سه حالت اتصال:** کل سیستم، مرورگرها، یا فقط پراکسی. در اندروید: کل گوشی یا فقط پراکسی.
- **انتخاب کشور:** فهرست اتصال‌های آزمایش‌شده با کشور خروج و پینگ.
- **کانفیگ خودت:** لینک VLESS، VMess، Trojan، Shadowsocks، Hysteria2، TUIC، لینک ساب https، و فایل JSON یا Clash.
- **پینگ و سرعت** برای هر کانفیگ. هر آزمایش تا حدود ۲۰ مگابایت مصرف دارد.
- **دیدن و ویرایش تنظیمات** کانفیگ‌هایی که خودت اضافه کرده‌ای.
- **عوض کردن خودکار اتصال** وقتی سایت‌ها باز نمی‌شوند.

### حریم خصوصی

- کانفیگ‌های تو رمزشده و فقط روی دستگاه خودت ذخیره می‌شوند.
- کانفیگ‌های رایگان را دیگران اداره می‌کنند، نه ما. ترافیکت از سرور آن‌ها، Cloudflare WARP یا شبکهٔ Psiphon رد می‌شود. برای کارهای حساس از کانفیگ خودت استفاده کن.

### سورس و لایسنس

فقط بخشی از سورس IranVPN اینجاست: ظاهر برنامه در [app](app)، بخش مخصوص اندروید در [android](android)، و ذخیره‌سازی رمزشده، تنظیمات و قوانین مسیر در [core](core). بخش اتصال منتشر نشده است، پس با این فایل‌ها نمی‌شود برنامهٔ کامل را ساخت.

برنامه از هسته‌های متن‌باز استفاده می‌کند. نام، نسخه، لایسنس و آدرس سورس همهٔ آن‌ها در [licenses](licenses/README.md) است، و برای اندروید در [licenses/android](licenses/android/README.md).

### ارتباط

[چنل تلگرام](https://t.me/DEV_ENV_tech) · [چنل یوتیوب](https://www.youtube.com/@DEV_ENV_i)

</div>

## English

A Windows and Android app for access to the open internet. It has one button and finds a connection that works on your network by itself.

### Download

- **Windows:** [IranVPN-1.4.0.exe](https://github.com/d3vai3nv-hub/IranVPN/releases/tag/v1.4.0)
- **Android:** [IranVPN-Android-1.4.5.apk](https://github.com/d3vai3nv-hub/IranVPN/releases/tag/android-v1.4.5)

### Windows

Get the exe file and open it. No installation. Windows 10 or 11, 64-bit.

The file has no digital signature, so Windows may show a warning. To check that the file is intact, compare its SHA-256 with the value on the download page:

```powershell
Get-FileHash .\IranVPN-1.4.0.exe
```

### Start on Windows

1. Turn off any other VPN.
2. Press the button in the middle.
3. In "Whole system" mode Windows asks for permission. Choose Yes.

### Android

Android 10 or later, 64-bit phone (arm64).

1. Download the APK on the phone and open it. If the phone asks, allow the installation from your browser this time.
2. Open the app and press Start. It asks once for the terms of Cloudflare WARP and Psiphon. If you do not accept them, the app works without them.
3. Press the button in the middle and accept Android's VPN permission.

- **Choice of apps:** in the settings you can say which apps of the phone use the VPN.
- **Data use:** after connecting, the app tests the other methods in the background. This takes about 7 minutes and up to about 65 MB.
- **New:** this is the first Android version. It has been tested in an emulator and on one real phone, but not on every model. If you see a problem, tell us in the [Telegram channel](https://t.me/DEV_ENV_tech).

### Features

- **Three modes:** whole system, browsers, or proxy only. On Android: whole phone or proxy only.
- **Choice of country:** a list of tested connections with exit country and ping.
- **Your own configs:** VLESS, VMess, Trojan, Shadowsocks, Hysteria2 and TUIC links, https subscriptions, JSON and Clash files.
- **Ping and speed** of each config. One test uses up to about 20 MB.
- **See and edit the settings** of the configs you added.
- **Automatic change of connection** when sites do not open.

### Privacy

- Your configs are stored encrypted, on your device only.
- The free configs are run by other people, not by us. Your traffic passes through their servers, Cloudflare WARP or the Psiphon network. For sensitive work use a config of your own.

### Source and licences

Only a part of the source of IranVPN is here: the interface in [app](app), the Android part in [android](android), and the encrypted storage, settings and routing rules in [core](core). The connection part is not published, so the complete program cannot be built from these files.

The program uses open source engines; the name, version, licence and source address of each one is in [licenses](licenses/README.md), and for Android in [licenses/android](licenses/android/README.md).

### Contact

[Telegram channel](https://t.me/DEV_ENV_tech) · [YouTube channel](https://www.youtube.com/@DEV_ENV_i)
