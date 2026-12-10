<div align="center" dir="rtl">

![Serpantinum — بتعديل Eng: Zeyad Shehata](assets/banner.svg)

<br/>

[![English](https://img.shields.io/badge/Lang-English-7aa2f7?style=for-the-badge)](README.md)
[![العربية](https://img.shields.io/badge/اللغة-العربية-bb9af7?style=for-the-badge)](README.ar.md)
[![تعديل](https://img.shields.io/badge/تعديل-Eng%3A%20Zeyad%20Shehata-7dcfff?style=for-the-badge)](NOTICE.md)
[![المشروع الأصلي](https://img.shields.io/badge/مبني%20على-ilyamiro%2Fserpantinum-9ece6a?style=for-the-badge)](https://github.com/ilyamiro/serpantinum)

**أقوى تجربة سطح مكتب لينكس مبنية على Hyprland + Quickshell + Serpantinum — مع إضافات C++23 أصلية، وتقسيم شاشة ذكي من 2 إلى 10 تطبيقات بالسحب، وتجربة استخدام سلسة مثل أوبونتو، ودعم كامل لأوبونتو وآرش وفيدورا، ودعم عربي وإنجليزي متكامل.**

</div>

---

<div dir="rtl">

## ✨ ما الجديد في نسخة `Eng: Zeyad Shehata`؟

المشروع الأصلي **[ilyamiro/serpantinum](https://github.com/ilyamiro/serpantinum)** يقدم واجهة Shell رائعة، لكنه لا يشمل إعدادات Hyprland الكاملة ولا يدعم Ubuntu/Debian بشكل مباشر.
هذه النسخة المعدّلة (**بتعديل Eng: Zeyad Shehata**) تحوّله إلى **نظام متكامل جاهز للعمل اليومي بأمر واحد فقط** لأي شخص وعلى أي جهاز:

- **دعم مباشر وقوي لأوبونتو 24.04 / 26.04 LTS و Debian** (بالإضافة إلى Arch Linux و Fedora) — مع الحفاظ التام على واجهة GNOME الحالية كجلسة منفصلة آمنة.
- **إضافتان أصليتان بلغة C++23 لـ Hyprland** يتم بناؤهما تلقائياً حسب إصدار جهازك:
  - `hypr-snapzones` (**v3.0.0**): محرك تقسيم شاشة فائق السرعة بالسحب (من **2 إلى 10 نوافذ في نفس الوقت**) مع إعادة ترتيب تلقائية وحماية أقل عرض للنوافذ.
  - `hypr-minimize` (**v1.0.0**): تفعيل زر التصغير (Minimize) في شريط عنوان النوافذ (Wayland و XWayland) بشكل أصلي وسلس.
- **وحدتان مخصصتان بـ Quickshell QML**:
  - `snap-zones`: شريط علوي لإسقاط النوافذ + شبكة تقسيم كاملة للشاشة (2، 3، 3M، 4، 6، 8، 9، 10 أقسام) + مركز تحكم (`Super + Z`) + ترتيب تلقائي (`Super + Shift + Z`).
  - `ubuntu-overview`: عرض فوري لكل النوافذ المفتوحة بضغطة `Super` واحدة + مبدّل تطبيقات ذكي بالاستمرار على `Alt + Tab` أو `Super + Tab`.
- **تعرّف تلقائي على الهاردوير**: يكتشف كروت الشاشة تلقائياً (Intel / AMD / NVIDIA / Hybrid Optimus) مع أمر `prime-run` لتشغيل الألعاب والبرامج الثقيلة على كارت NVIDIA، ويكتشف المتصفح ومحرر الأكواد ومدير الملفات تلقائياً.
- **مزامنة ألوان حية**: تتغير ألوان حدود النوافذ و GTK و Qt و Kitty تلقائياً بمجرد تغيير الخلفية!
- **دعم عربي وإنجليزي كامل**: تبديل اللغة بـ `Alt + Shift` أو `Super + Space`، واستخراج النصوص من الشاشة (OCR) بالعربي والإنجليزي (`Super + O`)، ودليل اختصارات تفاعلي عربي/إنجليزي (`Super + /`).
- **نسخ احتياطي تلقائي وحذف نظيف**: يحفظ نسخة احتياطية من إعداداتك القديمة قبل أي تعديل، مع إمكانية الاسترجاع بضغطة زر.

---

## 🚀 طريقة التثبيت (لأي مستخدم وفي أمر واحد!)

### الطريقة الأولى — تثبيت مباشر بأمر واحد (الأسهل)

تعمل على **Ubuntu 24.04 / 26.04 LTS** و **Debian** و **Arch** و **Fedora**:

</div>

```bash
curl -fsSL https://raw.githubusercontent.com/zeyad-shehata/serpantinum/main/install.sh | bash
```

<div dir="rtl">

### الطريقة الثانية — تحميل الريبو وتثبيته محلياً

</div>

```bash
git clone https://github.com/zeyad-shehata/serpantinum.git
cd serpantinum
chmod +x install.sh
./install.sh
```

<div dir="rtl">

### خيارات التثبيت المتقدمة

</div>

```bash
# تثبيت كامل بدون أسئلة
./install.sh --yes

# تثبيت خفيف (الواجهة والإضافات فقط بدون تخصيصات التيرمنال)
./install.sh --profile minimal

# تثبيت الإعدادات فقط (إذا كانت الحزم مثبّتة مسبقاً)
./install.sh --profile dotfiles

# تثبيت كامل + تحسينات آمنة لأداء لينكس (TCP BBR + تقليل Swappiness + TRIM)
./install.sh --optimize

# معاينة الخطوات بدون تعديل أي ملف
./install.sh --dry-run
```

<div dir="rtl">

> **آمن تماماً:** التثبيت لا يحذف واجهة أوبونتو (GNOME) ولا يؤثر عليها. بعد الانتهاء، اعمل تسجيل خروج (Log out) واختر **`Hyprland (Serpantinum)`** من شاشة الدخول!

---

## 🧩 تقسيم الشاشة الذكي (2 إلى 10 تطبيقات)

</div>

<div align="center">

![تخطيطات تقسيم الشاشة](assets/snap-zones-showcase.svg)

</div>

<div dir="rtl">

- **اسحب أي نافذة لأعلى الشاشة**: يظهر شريط التقسيم العلوي لاختيار التوزيع فوراً.
- **اضغط `Shift` مع سحب النافذة**: تظهر شبكة التقسيم على كامل الشاشة (استخدم عجلة الماوس أو كليك يمين للتبديل بين 2..10 أقسام).
- **`Super + Z`**: فتح مركز تحكم تقسيم الشاشة.
- **`Super + Shift + Z`**: ترتيب كل النوافذ المفتوحة تلقائياً في شبكة متناسقة.
- **`Super + Alt + 1..9, 0`**: نقل النافذة الحالية مباشرة إلى القسم رقم 1..10.

---

## ⌨️ أهم الاختصارات (اضغط `Super + /` أو `Super + F1` لعرضها في أي وقت)

| الاختصار | الوظيفة |
| :--- | :--- |
| `Super` *(ضغطة واحدة)* | عرض كل النوافذ المفتوحة |
| `Alt + Tab` / `Super + Tab` | التبديل السريع بين التطبيقات (أو الاستمرار للاختيار) |
| `Super + A` أو `Super + D` | قائمة كل التطبيقات |
| `Super + U` | بحث سريع في الملفات |
| `Ctrl + Alt + T` أو `Super + Enter` | فتح تيرمنال Kitty |
| `Super + Left / Right` | تثبيت النافذة يمين / يسار الشاشة |
| `Super + Up` / `Super + Down` | تكبير / تصغير متدرج (إلغاء التكبير ← توسيط ← إخفاء) |
| `Super + H` / `Super + Shift + H` | تصغير النافذة / استرجاع آخر نافذة مصغّرة |
| `Super + W` | اختيار الخلفية (مع مزامنة الألوان تلقائياً) |
| `Print` / `Shift + Print` | لقطة شاشة / لقطة مع التعديل |
| `Ctrl + Alt + Shift + R` | تسجيل الشاشة فيديو |
| `Super + O` | استخراج النصوص من الشاشة (عربي + إنجليزي OCR) |
| `Super + Shift + X` | قراءة QR Code من الشاشة |
| `Alt + Shift` أو `Super + Space` | تبديل اللغة (عربي ↔ إنجليزي) |
| `Super + L` | قفل الشاشة |
| `Super + Shift + G` | تبديل وضع الطاقة (موفر / متوازن / أداء عالي) |

---

## 🛠️ أداة الإدارة الموحدة (`serp-ctl`)

| الأمر | الوظيفة |
| :--- | :--- |
| `serp-ctl health` | عرض لوحة صحة النظام الكاملة (الاختصار: `health`) |
| `serp-ctl keys` | فتح دليل الاختصارات (الاختصار: `keys`) |
| `serp-ctl update` | تحديث الريبو والواجهة وإعادة بناء إضافات C++ تلقائياً |
| `serp-ctl rebuild-plugins` | إعادة بناء `hypr-snapzones` و `hypr-minimize` بعد تحديث Hyprland |
| `serp-ctl doctor` | فحص كامل للحزم والملفات والإضافات |
| `serp-ctl reload` | إعادة تحميل الواجهة والوحدات فوراً |
| `serp-ctl uninstall` | إزالة نظيفة مع خيار استرجاع النسخة الاحتياطية |

---

## 🙏 الحقوق والترخيص

- **المشروع الأصلي:** [ilyamiro/serpantinum](https://github.com/ilyamiro/serpantinum)
- **التعديل والتطوير الهندسي:** **Eng: Zeyad Shehata** (`@zeyad-shehata`)
- **الرخصة:** GNU Affero General Public License v3.0 ([LICENSE](LICENSE) و [NOTICE.md](NOTICE.md))

</div>
