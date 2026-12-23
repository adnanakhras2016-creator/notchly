<div align="center" dir="rtl">

<img src="docs/images/icon-256.png" width="128" alt="أيقونة Notchly">

# Notchly

**الموسيقى ومواقيت الصلاة والمهام وClaude، في نوتش جهاز MacBook.**

[English](README.md) · [التنزيل](https://github.com/adnanakhras2016-creator/notchly/releases/latest) · [الإبلاغ عن مشكلة](https://github.com/adnanakhras2016-creator/notchly/issues) · [الخصوصية](PRIVACY.md) · [الأمان](SECURITY.md)

</div>

![Notchly مفتوح على سطح المكتب](docs/images/cover.png)

![لوحة الرئيسية مفتوحة](docs/screenshots/notch-home.png)

<div dir="rtl">

يحوّل Notchly النوتش إلى لوحة زجاجية صغيرة. مرّر المؤشر فوقه لترى يومك بنظرة واحدة، ثم أبعده فتختفي اللوحة. صُممت الواجهة من اليمين إلى اليسار، والعربية لغتها الأولى.

## المزايا

- **الرئيسية:** لوحة واحدة تجمع الأغنية الحالية، والصلاة القادمة، ومهام اليوم، واستهلاك Claude، وتقويم الشهر، وآخر ثلاثة عناصر نسختها.
- **الموسيقى:** الغلاف والتقدّم وأزرار التحكم لأي مشغّل على جهازك. اختر ما يظهر في النوتش المغلق: الغلاف والموجة الصوتية، أو اسم الأغنية، أو الموجة فقط، أو لا شيء.
- **مواقيت الصلاة:** تُحسب على جهازك وفق مدينتك، مع تذكير قبل الصلاة بثلاث ساعات وبساعتين وبساعة، وعند الأذان. ولا يظهر التذكير ما لم يدخل وقت الصلاة السابقة.
- **المهام:** مهام اليوم من Todoist وNotion وتذكيرات Apple في قائمة واحدة. أنجز مهمة أو أضف أخرى دون مغادرة النوتش.
- **Claude Code:** اعرف أي الجلسات قيد العمل، وأيها اكتمل، وأيها ينتظر موافقتك، مع استهلاك آخر 5 ساعات واستهلاك الأسبوع.
- **الحافظة:** روابط وشيفرات وألوان ونصوص، مصنّفة وقابلة للبحث. أما كلمات المرور التي يميّزها مدير كلمات المرور فتظهر مخفية، ولا تُحفظ على القرص، وتُحذف بعد دقيقة.
- **التقويم:** أسبوعك ومواعيدك من تقويم Apple.
- **الصوت والسطوع:** يظهران في النوتش بدلًا من مؤشر النظام.

</div>

![علامات تبويب الصلاة وClaude والمهام والحافظة](docs/images/tabs.png)

![حالات النوتش المغلق](docs/images/alerts.png)

## الإعدادات

لقطات من التطبيق الفعلي.

| **عام** | **الرئيسية** |
| --- | --- |
| ![عام](docs/screenshots/settings-general.png) | ![الرئيسية](docs/screenshots/settings-home.png) |
| **الموسيقى** | **التنبيهات** |
| ![الموسيقى](docs/screenshots/settings-music.png) | ![التنبيهات](docs/screenshots/settings-alerts.png) |
| **الصلاة** | **المهام** |
| ![الصلاة](docs/screenshots/settings-prayer.png) | ![المهام](docs/screenshots/settings-tasks.png) |
| **الربط** | **Claude** |
| ![الربط](docs/screenshots/settings-integrations.png) | ![Claude](docs/screenshots/settings-claude.png) |
| **الحافظة** | **حول المشروع** |
| ![الحافظة](docs/screenshots/settings-clipboard.png) | ![حول المشروع](docs/screenshots/settings-about.png) |

## المتطلبات

- نظام macOS 14 Sonoma أو أحدث.
- أي جهاز Mac. إن لم يكن في الشاشة نوتش، يرسم Notchly واحدًا أعلاها.
- لمزايا Claude: برنامج [Claude Code](https://code.claude.com). تتطلب نسب الاستهلاك اشتراكًا في Claude، ولا تتوفر عند استخدام مفتاح API.

## التثبيت

1. نزّل أحدث إصدار من صفحة [الإصدارات](https://github.com/adnanakhras2016-creator/notchly/releases/latest).
2. انقل **Notchly** إلى مجلد التطبيقات ثم افتحه.
3. إن منعه النظام أول مرة، فافتح **إعدادات النظام › الخصوصية والأمن** واختر **فتح على أي حال**.

### البناء من المصدر

تحتاج إلى Xcode 16 أو أحدث، وإلى [XcodeGen](https://github.com/yonaskolb/XcodeGen).

</div>

```bash
git clone https://github.com/adnanakhras2016-creator/notchly.git
cd notchly
brew install xcodegen
xcodegen generate
open Notchly.xcodeproj
```

<div dir="rtl">

اختر فريقك في **Signing & Capabilities**، ثم اضغط **Run**.

## الأذونات

يطلب Notchly الإذن عند تشغيل الميزة التي تحتاج إليه فقط. وإن رفضت، تبقى بقية المزايا عاملة.

| الإذن | الغرض |
| --- | --- |
| التقويم | عرض مواعيدك |
| التذكيرات | عرض مهام تذكيرات Apple وإنجازها |
| تسهيلات الاستخدام | استبدال مؤشر النظام للصوت والسطوع |

## ربط Claude Code

افتح **الإعدادات › Claude** واختر **ربط**. يعرض لك Notchly التعديل الذي سيجريه على الملف `~/.claude/settings.json`، ويحتفظ بنسخة احتياطية، ولا يكتب شيئًا قبل موافقتك. وتبقى إعداداتك السابقة عاملة، ويزيل **إلغاء الربط** ما أضافه Notchly فقط.

## ربط المهام

افتح **الإعدادات › المهام** واربط مصدرًا واحدًا أو أكثر.

- **Todoist:** الصق رمز API الشخصي من إعدادات التكامل في Todoist.
- **Notion:** أنشئ اتصالًا داخليًا في Notion، وشارك معه قاعدة بيانات مهامك، والصق رمزه، ثم اختر القاعدة وحدّد أعمدة العنوان والتاريخ والحالة.
- **تذكيرات Apple:** اسمح بالوصول عندما يطلب النظام ذلك.

تُحفظ الرموز في سلسلة مفاتيح macOS، ولا تُرسل إلا إلى الخدمة التي تخصّها.

</div>

![نافذة الإعدادات](docs/images/settings.png)

<div dir="rtl">

## الخصوصية

لا يحتاج Notchly إلى حساب، ولا يجمع إحصاءات، وليس له خادم. تبقى حافظتك وتقويمك ونشاط Claude على جهازك، ولا يحفظ التطبيق ما تكتبه لـ Claude ولا ردوده. ولا يتصل بالإنترنت إلا لمزامنة خدمات المهام التي تربطها ولا شيء غيرها.

## المساهمة

نرحّب بالبلاغات وطلبات الدمج. وإن كان التغيير كبيرًا، فافتح بلاغًا أولًا لنتفق على الطريقة. يشرح `PROJECT.md` بنية المشروع وقواعد التصميم.

## الشكر

فكرة وتصميم **Adnan Akhras**: [Behance](https://www.behance.net/adnanakhras) · [Instagram](https://www.instagram.com/adnanakhras_design) · [LinkedIn](https://www.linkedin.com/in/adnan-akhras)

يعتمد المشروع على [adhan-swift](https://github.com/batoulapps/adhan-swift) (رخصة MIT) و[mediaremote-adapter](https://github.com/ungive/mediaremote-adapter) (رخصة BSD-3-Clause).

مشروع مستقل، لا يتبع Apple ولا Anthropic ولا خدمات المهام المذكورة.

## الرخصة

[MIT](LICENSE) © 2026 Adnan Akhras

</div>
