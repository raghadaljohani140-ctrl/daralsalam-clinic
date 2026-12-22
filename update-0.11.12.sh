#!/usr/bin/env bash
# تحديث خادم دار السلام إلى 0.11.12 بخطوة واحدة (من كونسول السيرفر كـ root):
#   تنزيل الإصدار والتحقق من بصمته ← الترقية (deploy/upgrade.sh: نسخة احتياطية قبلها، وتراجع تلقائي عند أي خلل) ← فحص من الخارج.
# يتوقف عند أول خطأ ولا يكمل. آمن لإعادة التنفيذ. لا يحذف شيئاً من بيانات الموقع.
set -Eeuo pipefail
V="0.11.12"
SHA="f2ff33aefa0bb9a9e20408a58b37963cb72337a8856ebd66f386ed53fa453350"
APP="${APP_DIR:-/opt/daralsalam}"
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

if [ "$(ver "$APP")" = "$V" ]; then
  say "== التطبيق على $V أصلاً"
else
  STEP="1/2 تنزيل الإصدار $V والتحقق منه"
  say "== $STEP"
  mkdir -p "$WORK"
  cd "$WORK"
  rm -f "$ZIP"
  curl -fsSL --retry 3 -o "$ZIP" "$URL"
  echo "$SHA  $ZIP" | sha256sum -c -
  rm -rf dar-alsalam
  python3 -m zipfile -e "$ZIP" .
  STEP="2/2 الترقية إلى $V"
  say ""
  say "== $STEP"
  bash dar-alsalam/deploy/upgrade.sh
fi

STEP="الفحص الأخير من الخارج"
seen=""
for _ in 1 2 3 4 5 6 7 8; do
  seen="$(curl -fsS --max-time 8 "$SITE/app/config.js" 2>/dev/null | sed -n 's/.*version: *"\([^"]*\)".*/\1/p' | head -n1 || true)"
  [ "$seen" != "$V" ] || break
  sleep 3
done
say ""
if [ "$seen" = "$V" ]; then
  say "✔ تم كل شيء: الموقع يعمل على $V."
else
  say "✗ اكتملت الترقية لكن الفحص الأخير لم ينجح (الإصدار الظاهر للناس: ${seen:-لا رد}). أرسل لي لقطة لهذه الشاشة."
  exit 1
fi
