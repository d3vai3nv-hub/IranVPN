# IranVPN

[فارسی](#فارسی) · [English](#english)

<p align="center">
  <img src="./home.png" width="200" alt="Home">
  <img src="./connected.png" width="200" alt="Connected">
  <img src="./places.png" width="200" alt="Countries">
  <img src="./profile-speed-all.png" width="200" alt="Profiles">
</p>

<div dir="rtl">

## فارسی

یک برنامهٔ ویندوز برای دسترسی به اینترنت آزاد. یک دکمه دارد و خودش اتصالی را پیدا می‌کند که روی اینترنت تو جواب می‌دهد.

### دانلود

فایل `IranVPN-1.4.0.exe` را از بخش [Releases](../../releases/latest) بگیر و باز کن. نصب لازم نیست. ویندوز ۱۰ یا ۱۱، ۶۴ بیتی.

فایل امضای دیجیتال ندارد، برای همین ممکن است ویندوز هشدار بدهد. برای مطمئن شدن از سالم بودن فایل، SHA-256 آن را با مقدار صفحهٔ دانلود مقایسه کن:

```powershell
Get-FileHash .\IranVPN-1.4.0.exe
```

### شروع

۱. اگر VPN دیگری روشن است، خاموشش کن.
۲. روی دکمهٔ وسط بزن.
۳. در حالت «کل سیستم» ویندوز اجازه می‌خواهد. «Yes» را بزن.

### امکانات

- **سه حالت اتصال:** کل سیستم، مرورگرها، یا فقط پراکسی.
- **انتخاب کشور:** فهرست اتصال‌های آزمایش‌شده با کشور خروج و پینگ.
- **کانفیگ خودت:** لینک VLESS، VMess، Trojan، Shadowsocks، Hysteria2، TUIC، لینک ساب https، و فایل JSON یا Clash.
- **پینگ و سرعت** برای هر کانفیگ. هر آزمایش تا حدود ۲۰ مگابایت مصرف دارد.
- **دیدن و ویرایش تنظیمات** کانفیگ‌هایی که خودت اضافه کرده‌ای.
- **عوض کردن خودکار اتصال** وقتی سایت‌ها باز نمی‌شوند.

### حریم خصوصی

- کانفیگ‌های تو رمزشده و فقط روی کامپیوتر خودت ذخیره می‌شوند.
- کانفیگ‌های رایگان را دیگران اداره می‌کنند، نه ما. ترافیکت از سرور آن‌ها، Cloudflare WARP یا شبکهٔ Psiphon رد می‌شود. برای کارهای حساس از کانفیگ خودت استفاده کن.

### سورس و لایسنس

فقط بخشی از سورس IranVPN اینجاست: ظاهر برنامه در [app](app) و ذخیره‌سازی رمزشده، تنظیمات و قوانین مسیر در [core](core). بخش اتصال منتشر نشده است، پس با این فایل‌ها نمی‌شود برنامهٔ کامل را ساخت.

برنامه از هسته‌های متن‌باز استفاده می‌کند. نام، نسخه، لایسنس و آدرس سورس همهٔ آن‌ها در [licenses](licenses/README.md) است.

### ارتباط

[چنل تلگرام](https://t.me/DEV_ENV_tech) · [چنل یوتیوب](https://www.youtube.com/@DEV_ENV_i)

</div>

## English

A Windows program for access to the open internet. It has one button and finds a connection that works on your network by itself.

### Download

Get `IranVPN-1.4.0.exe` from [Releases](../../releases/latest) and open it. No installation. Windows 10 or 11, 64-bit.

The file has no digital signature, so Windows may show a warning. To check that the file is intact, compare its SHA-256 with the value on the download page:

```powershell
Get-FileHash .\IranVPN-1.4.0.exe
```

### Start

1. Turn off any other VPN.
2. Press the button in the middle.
3. In "Whole system" mode Windows asks for permission. Choose Yes.

### Features

- **Three modes:** whole system, browsers, or proxy only.
- **Choice of country:** a list of tested connections with exit country and ping.
- **Your own configs:** VLESS, VMess, Trojan, Shadowsocks, Hysteria2 and TUIC links, https subscriptions, JSON and Clash files.
- **Ping and speed** of each config. One test uses up to about 20 MB.
- **See and edit the settings** of the configs you added.
- **Automatic change of connection** when sites do not open.

### Privacy

- Your configs are stored encrypted, on your computer only.
- The free configs are run by other people, not by us. Your traffic passes through their servers, Cloudflare WARP or the Psiphon network. For sensitive work use a config of your own.

### Source and licences

Only a part of the source of IranVPN is here: the interface in [app](app), and the encrypted storage, settings and routing rules in [core](core). The connection part is not published, so the complete program cannot be built from these files.

The program uses open source engines; the name, version, licence and source address of each one is in [licenses](licenses/README.md).

### Contact

[Telegram channel](https://t.me/DEV_ENV_tech) · [YouTube channel](https://www.youtube.com/@DEV_ENV_i)
