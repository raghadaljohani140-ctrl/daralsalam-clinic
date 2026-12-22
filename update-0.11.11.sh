#!/usr/bin/env bash
# تحديث خادم دار السلام إلى 0.11.11 بخطوة واحدة (من كونسول السيرفر كـ root):
#   1) تنزيل الإصدار والتحقق من بصمته، ثم الترقية (deploy/upgrade.sh: نسخة احتياطية قبلها، وتراجع تلقائي عند أي خلل)
#   2) تنظيف محتوى الموقع (manage.py fix-content: إخفاء وتصحيح بلا حذف، بنسخة احتياطية وتراجع)
#   3) حذف نسخة العرض نهائياً (بيانات وهمية فقط) وقاعدة الجدار الناري التي فُتحت لها
# يتوقف عند أول خطأ ولا يكمل. آمن لإعادة التنفيذ: ما اكتمل يُتخطّى. لا يحذف شيئاً من بيانات الموقع الحي.
set -Eeuo pipefail
V="0.11.11"
SHA="bc4c1d3811ee050809a31b4f920b10a7c023d524127e1ef782711fde3ccd8437"
APP="${APP_DIR:-/opt/daralsalam}"
DEMO="${DEMO_DIR:-/opt/daralsalam-demo}"
WORK="${DS_WORK:-/root/ds-upgrade}"
SITE="https://daralsalamclinic.duckdns.org"
ZIP="dar-alsalam-v$V.zip"
URL="https://raw.githubusercontent.com/raghadaljohani140-ctrl/daralsalam-clinic/main/$ZIP"
STEP="البداية"
say() { printf '%s\n' "$*"; }
trap 'say ""; say "✗ توقّف عند: $STEP. لم أكمل ما بعده. أرسل لي لقطة لهذه الشاشة."' ERR
ver() { sed -n 's/.*version: *"\([^"]*\)".*/\1/p' "$1/web/config.js" 2>/dev/null | head -n1 || true; }

if [ "$(id -u)" -ne 0 ]; then say "نفّذه بصلاحية root من كونسول السيرفر."; exit 1; fi
if [ ! -f "$APP/data/clinic.db" ]; then say "لا يوجد تثبيت لدار السلام في $APP. لم يتغير شيء."; exit 1; fi

STEP="1/3 ترقية التطبيق"
if [ "$(ver "$APP")" = "$V" ]; then
  say "== $STEP: هو على $V أصلاً"
else
  say "== $STEP إلى $V"
  mkdir -p "$WORK"
  cd "$WORK"
  rm -f "$ZIP"
  curl -fsSL --retry 3 -o "$ZIP" "$URL"
  echo "$SHA  $ZIP" | sha256sum -c -
  rm -rf dar-alsalam
  python3 -m zipfile -e "$ZIP" .
  bash dar-alsalam/deploy/upgrade.sh
fi

STEP="2/3 تنظيف محتوى الموقع"
say ""
say "== $STEP"
cd "$APP"
sudo -u daralsalam python3 server/manage.py fix-content --yes

STEP="3/3 حذف نسخة العرض"
say ""
say "== $STEP"
cd /
if [ -f "$DEMO/deploy/demo.sh" ]; then
  bash "$DEMO/deploy/demo.sh" remove --yes
else
  say "   غير موجودة (محذوفة من قبل)."
fi
if command -v ufw >/dev/null 2>&1 && ufw delete allow from 172.18.0.0/16 to 172.18.0.1 port 8432 proto tcp >/dev/null 2>&1; then
  say "   أُزيلت قاعدة الجدار الناري الخاصة بها."
fi

STEP="الفحص الأخير من الخارج"
seen=""
for _ in 1 2 3 4 5 6 7 8; do
  seen="$(curl -fsS --max-time 8 "$SITE/app/config.js" 2>/dev/null | sed -n 's/.*version: *"\([^"]*\)".*/\1/p' | head -n1 || true)"
  [ "$seen" != "$V" ] || break
  sleep 3
done
say ""
if [ "$seen" = "$V" ] && [ ! -e "$DEMO" ]; then
  say "✔ تم كل شيء: الموقع يعمل على $V، والمحتوى نظيف، ونسخة العرض محذوفة."
else
  say "✗ اكتملت الخطوات لكن الفحص الأخير لم ينجح (الإصدار الظاهر للناس: ${seen:-لا رد}). أرسل لي لقطة لهذه الشاشة."
  exit 1
fi
