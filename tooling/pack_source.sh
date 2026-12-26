#!/usr/bin/env bash
# تعبئة أرشيف المصدر — بيفشل مقفول (fail closed).
#
# ليه: أرشيف 1.13.1 طلع وفيه `android/key.properties` بكلمات السر الحقيقية،
# لأن الاستثناء كان معتمد على إن اللي بيضغط يفتكر. السكربت ده بيفحص قبل ما
# يكتب الملف النهائي، ولو لقى أي أثر لمفتاح أو كلمة سر بيمسح الأرشيف ويخرج
# بكود غير صفري.
#
# الاستخدام:
#   tooling/pack_source.sh 1.13.2
#
# المخرَج: /downloads/yusr-<version>-source.zip + بصمة sha256.

set -euo pipefail

VERSION="${1:-}"
if [[ -z "$VERSION" ]]; then
  echo "الاستخدام: tooling/pack_source.sh <version>" >&2
  exit 2
fi

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="/downloads/yusr-${VERSION}-source.zip"
TMP="$(mktemp -u "/tmp/yusr-${VERSION}-source.XXXXXX.zip")"
cd "$ROOT"

# ── ١) فحص المحتوى قبل الكتابة ───────────────────────────────────────────────
# بنفحص الشجرة اللي هتتضغط، مش الشجرة كلها: الملفات المستثناة مش هتدخل أصلًا.
# بنطبع أسماء الملفات بس — مفيش أي قيمة سر بتتطبع.
echo "== فحص الأسرار قبل الضغط =="
FAIL=0

# ملفات المفتاح نفسها: بتتخطى عن قصد (الضغط بيستثنيها بالاسم)، فوجودها في
# الشجرة مش سبب فشل — بس بنقولها بصوت عالي عشان تبقى معروفة مش مخفية.
while IFS= read -r f; do
  [[ -z "$f" ]] && continue
  echo "  متخطّى (مش هيدخل الأرشيف): $f"
done < <(find . \( -path ./build -o -path ./.dart_tool -o -path ./android/.gradle \
           -o -path ./.idea -o -path ./.git \) -prune -o \
           -type f \( -name 'key.properties' -o -name '*.jks' -o -name '*.keystore' \) -print)

# وأي ملف مفتاح باسم غير متوقع هيدخل الأرشيف فعلًا = فشل.
while IFS= read -r f; do
  [[ -z "$f" ]] && continue
  case "$f" in
    *key.properties.example|*.jks|*.keystore) continue ;;
  esac
  echo "  مرفوض: ملف مفتاح هيدخل الأرشيف: $f"
  FAIL=1
done < <(find . \( -path ./build -o -path ./.dart_tool -o -path ./android/.gradle \
           -o -path ./.idea -o -path ./.git \) -prune -o \
           -type f \( -iname '*.p12' -o -iname '*.pfx' -o -iname '*.bks' \
              -o -iname '*.jceks' -o -iname '*.pem' -o -iname '*.key' \) -print)

# ملفات فيها كلمة سر حقيقية مكتوبة (مش قالب فاضي ولا placeholder)
while IFS= read -r f; do
  [[ -z "$f" ]] && continue
  echo "  مرفوض: كلمة سر مكتوبة جوه: $f"
  FAIL=1
done < <(grep -rIl --exclude-dir=build --exclude-dir=.dart_tool \
           --exclude-dir=.gradle --exclude-dir=.idea --exclude-dir=.git \
           --exclude-dir=tooling --exclude='*.example' \
           --exclude='key.properties' --exclude='*.jks' --exclude='*.keystore' \
           -E '^[[:space:]]*(storePassword|keyPassword)[[:space:]]*=[[:space:]]*[^[:space:]<]' . || true)

if [[ "$FAIL" -ne 0 ]]; then
  echo "فشل: فيه أسرار في الشجرة. الأرشيف ماتعملش." >&2
  exit 1
fi
echo "  نضيف."

# ── ٢) الضغط ─────────────────────────────────────────────────────────────────
echo "== الضغط =="
zip -qr "$TMP" . \
  -x "build/*" \
  -x ".dart_tool/*" \
  -x "android/local.properties" \
  -x "android/key.properties" \
  -x "android/key.properties.example" \
  -x "android/.gradle/*" \
  -x ".idea/*" \
  -x ".git/*" \
  -x "*.iml" \
  -x "*.jks" \
  -x "*.keystore" \
  -x ".flutter-plugins-dependencies" \
  -x "MANIFEST-*.md" \
  -x "*.bak"

# ── ٣) فحص الأرشيف نفسه بعد الكتابة (fail closed) ────────────────────────────
echo "== فحص الأرشيف الناتج =="
LEAK="$(unzip -l "$TMP" | grep -E "android/key\.properties$|\.jks$|\.keystore$" || true)"
if [[ -n "$LEAK" ]]; then
  echo "فشل: الأرشيف فيه ملفات ممنوعة:" >&2
  echo "$LEAK" >&2
  rm -f "$TMP"
  echo "الأرشيف اتمسح. مفيش ملف خرج." >&2
  exit 1
fi
echo "  الأرشيف نضيف: مفيش key.properties ولا .jks ولا .keystore."

mv "$TMP" "$OUT"
echo
echo "الأرشيف: $OUT"
echo "الحجم:   $(stat -c %s "$OUT") بايت"
echo "sha256:  $(sha256sum "$OUT" | cut -d' ' -f1)"
