# 🚗 ClutchTV — کلاچ برای تلویزیون اسنوا

شبیه‌ساز رانندگی ایرانی با کلاچ و دنده دستی، بهینه‌شده برای Android TV.

## 🎮 کنترل‌ها

### ریموت
| دکمه | عملکرد |
|---|---|
| D-Pad ↑ | گاز |
| D-Pad ↓ | ترمز |
| D-Pad ← → | فرمان |
| OK | دنده بالا / استارت |
| Back | بازگشت به منو |

### دسته بازی
| دکمه | عملکرد |
|---|---|
| A | گاز |
| B | ترمز |
| X | کلاچ |
| LB / RB | دنده پایین / بالا |
| START | استارت |
| BACK | منو |

### کیبورد
| دکمه | عملکرد |
|---|---|
| ↑ ↓ ← → | رانندگی |
| E / Q | دنده بالا / پایین |
| Shift | کلاچ |
| Enter | استارت / دنده بالا |
| M | ماموریت |
| ESC | خروج |

## 🚀 ساخت APK

1. Godot 4.3+ را نصب کن
2. **Editor → Manage Export Templates → Download**
3. **Project → Export** → پریست `Android TV (Saeva)` → **Export Project**
4. خروجی: `build/ClutchTV.apk`

## 📺 نصب روی اسنوا

**USB:** APK را روی فلش بریز → تلویزیون `Settings → Security → Unknown Sources` را روشن کن → نصب کن.

**ADB:**
```bash
adb connect 192.168.1.XXX:5555
adb install build/ClutchTV.apk
