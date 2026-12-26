import json
import io
import re

SRC = 'assets/adhkar/adhkar.json'
OUT = 'assets/adhkar/adhkar_meaning.json'

# بدايات التخريج: أول ما تظهر في الحاشية يبقى اللي قبلها كلام في الفضل.
CITATION_START = (
    'أخرجه', 'رواه', 'البخاري', 'مسلم', 'أبو داود', 'الترمذي', 'النسائي',
    'ابن ماجه', 'أحمد', 'الحاكم', 'البيهقي', 'ابن حبان', 'ابن خزيمة',
    'الطبراني', 'ابن السني', 'مالك', 'الدارمي', 'الشافعي', 'عبد الرزاق',
    'سعيد بن منصور', 'أبو يعلى', 'البزار', 'الخطيب', 'متفق عليه', 'برقم',
    'انظر:', 'وانظر:', 'ولفظ', 'واللفظ', 'بإسناد', 'صحيح الترمذي',
    'صحيح ابن', 'صحيح أبي', 'صحيح الجامع', 'صحيح الترغيب', 'مجمع الزوائد',
    'تحفة الأخيار', 'إرواء الغليل', 'الثمر المستطاب', 'صحيح الأدب المفرد',
    'صحيح الموارد', 'أبو نعيم', 'الديلمي', 'القضاعي', 'الحارث',
)

# كلام فضل واضح: أجر أو جزاء أو نتيجة مذكورة.
REWARD = (
    'من قال', 'من فعل', 'من قرأ', 'من قالها', 'من صلّى', 'من صلى', 'من عاد',
    'من ذكر', 'كان له', 'كانت له', 'غُفر', 'غفرت', 'غفر الله', 'دخل الجنة',
    'أعتقه', 'كفته', 'كفاه', 'أُجير', 'أجير', 'أعطاه', 'أعطي', 'بنى الله',
    'حُرم', 'لم يضره', 'لم تضره', 'حقاً على الله', 'حقًّا على الله',
    'أدركته', 'شفاعتي', 'غرست', 'غُرست', 'حُطّت', 'حطت', 'مُحيت', 'محيت',
    'كُتبت', 'كتب له', 'حرز', 'حرزاً', 'حرزًا', 'عُصم', 'عصم', 'خرفة',
    'أظله', 'درجة', 'أحبُّ', 'خير له', 'كان خيراً', 'لا يحرم', 'كُفي',
    'استجار', 'أجار', 'يظل', 'في ذمته', 'أجر', 'براءة', 'كنز', 'كنوز',
    'استجيب', 'وقاه', 'حفظه', 'رضي الله', 'زاده', 'أفضل', 'يُعصم',
)

SENT_SPLIT = re.compile(r'(?<=[.؛])\s+')
DIGITS = re.compile(r'[0-9\u0660-\u0669]')


def sentences(f: str):
    parts = SENT_SPLIT.split((f or '').strip())
    return [p.strip() for p in parts if p.strip()]


def has_reward(s: str) -> bool:
    return any(w in s for w in REWARD)


def citation_cut(s: str) -> int:
    """أول موضع يبدأ فيه التخريج داخل الجملة، أو -1."""
    best = -1
    for m in CITATION_START:
        i = s.find(m)
        if i > 0 and (best == -1 or i < best):
            best = i
    return best


def chunks(s: str):
    """تقسيم الجملة عند بدايات التخريج."""
    idxs = sorted({i for m in CITATION_START
                   for i in [s.find(m)] if i > 0})
    if not idxs:
        return [s]
    out, prev = [], 0
    for i in idxs:
        out.append(s[prev:i])
        prev = i
    out.append(s[prev:])
    return [c.strip(' ،:؛.') for c in out if c.strip(' ،:؛.')]


STRONG = (
    'لم يضره', 'لم تضره', 'كفته', 'كفاه', 'أُجير', 'أجير', 'أعتقه',
    'دخل الجنة', 'حرز', 'غُفر', 'غفرت', 'حُطّت', 'شفاعتي', 'كان خيراً',
    'كان له', 'كانت له', 'حقاً على الله', 'حقًّا على الله', 'أدركته',
    'كُتب', 'كتب له', 'غرست', 'غُرست', 'أظله', 'يظل', 'خرفة',
)

LEAD = '((«"\'،:. '


def looks_like_narration(c: str) -> bool:
    """جملة بتحكي فعل حد مش فضل للذكر."""
    if c.startswith('قال ') or c.startswith('وقال '):
        return True
    if c.startswith('كان ') or c.startswith('وكان '):
        return not ('النبي' in c[:60] or 'رسول الله' in c[:60])
    return False


def split_footnote(foot: str):
    """يرجّع (فضل, تخريج): الفضل من كلام الحاشية قبل التخريج أو بعده."""
    f = (foot or '').strip()
    if not f:
        return '', ''
    fadl_parts = []
    for s in sentences(f):
        for c in chunks(s):
            if len(fadl_parts) >= 2:
                break
            # لو الجزء فيه ترقيم، نشيل المقطع اللي فيه الرقم ونكمّل
            while DIGITS.search(c):
                parts_ = c.split('،')
                dropped = False
                for i, seg in enumerate(parts_):
                    if DIGITS.search(seg) and i < len(parts_) - 1:
                        c = '،'.join(parts_[i + 1:]).strip(' ،:؛.')
                        dropped = True
                        break
                if not dropped:
                    break
            lead = c.lstrip(LEAD).rstrip(' ))\u00bb\u061b')
            for pre in ('وفيه:', 'وفيه ', 'وفي حديث'):
                if lead.startswith(pre):
                    lead = lead[len(pre):].lstrip(LEAD).rstrip(' ))\u00bb')
            if 'من حديث' in c or lead.startswith('ومما'):
                continue
            ok_lead = lead.startswith('من ') and not lead.startswith('من السنة')
            if (has_reward(c) and not DIGITS.search(c) and len(c) >= 12
                    and not looks_like_narration(c)
                    and (ok_lead or any(w in c for w in STRONG))):
                fadl_parts.append(lead)
    fadl = ' '.join(fadl_parts).strip()
    source = f
    if fadl and fadl in source:
        # مانكررش الفضل في التخريج
        source = source.replace(fadl, ' ')
        source = re.sub(r'\s+', ' ', source).strip(' ،:؛.')
    return fadl, source or f


QUOTE = re.compile(r'\(\((.*?)\)\)|\{(.*?)\}', re.S)


def strip_quotes(f: str) -> str:
    """نشيل نص الحديث الطويل المنقول، ونسيب العبارات القصيرة زي
    «((صحيح الإسناد))» لأنها هي الدرجة نفسها."""
    def repl(m):
        body = m.group(1) or m.group(2) or ''
        return ' ' if len(body) >= 60 else m.group(0)
    return QUOTE.sub(repl, f or '')


WEAK = ('حديث ضعيف', 'إسناده ضعيف', 'إسناد ضعيف', 'ضعّفه', 'ضعفه',
        'الحديث ضعيف', 'لا يصح', 'لا يثبت', 'منكر', 'باطل', 'متروك',
        'فيه ضعف', 'ضعيفة', 'ضعيف الإسناد')
SAHIH = ('صححه', 'صحّحه', 'صحَّحه', 'صحح إسناده', 'صحّح إسناده',
         'صحَّح إسناده', 'بسند صحيح', 'بإسناد صحيح', 'إسناده صحيح',
         'إسناد صحيح', 'صحيح الإسناد', 'الصحيحة')
HASAN = ('حسّنه', 'حسنه', 'حسَّنه', 'حسّن إسناده', 'حسَّن إسناده',
         'حسن إسناده', 'إسناده حسن', 'إسناد حسن', 'حسن الإسناد',
         'حسّن', 'حسَّن')


def scholar(f: str) -> str:
    for name in ('الألباني', 'ابن باز', 'الذهبي', 'الأرناؤوط', 'الحاكم',
                 'النووي', 'ابن حجر'):
        if name in f:
            return name
    return ''


def grade_of(foot: str):
    f = strip_quotes(foot)
    if any(w in f for w in WEAK):
        return 'ضعيف', 'الكتاب نبّه على ضعفه.'
    if any(w in f for w in SAHIH):
        who = scholar(f)
        return 'صحيح', ('صححه ' + who + '.') if who else 'الكتاب نصّ على تصحيحه.'
    if any(w in f for w in HASAN):
        who = scholar(f)
        return 'حسن', ('حسّنه ' + who + '.') if who else 'الكتاب نصّ على تحسينه.'
    for coll in ('صحيح الترمذي', 'صحيح أبي داود', 'صحيح ابن ماجه',
                 'صحيح الجامع', 'صحيح الترغيب', 'صحيح الأدب المفرد',
                 'صحيح الموارد'):
        if coll in f:
            return 'صحيح', 'في «' + coll + '» للألباني.'
    if 'متفق عليه' in f:
        return 'صحيح', 'متفق عليه (البخاري ومسلم).'
    if 'البخاري' in f or 'مسلم' in f:
        return 'صحيح', ''
    return '', ''


def main():
    d = json.load(io.open(SRC, encoding='utf-8'))
    hisn = [c for c in d['collections'] if c['id'] == 'hisn'][0]
    try:
        existing = json.load(io.open(OUT, encoding='utf-8')).get('items', {})
    except Exception:
        existing = {}

    items = {}
    n_grade = n_fadl = n_meaning = 0
    for ch in hisn['chapters']:
        for it in ch['items']:
            foot = it.get('footnote') or ''
            fadl, source = split_footnote(foot)
            grade, note = grade_of(foot)
            prev = existing.get(it['id'], {})
            meaning = prev.get('meaning', '')
            items[it['id']] = {
                'meaning': meaning,
                'fadl': fadl,
                'source': source,
                'grade': grade,
                'gradeNote': note,
            }
            n_grade += 1 if grade else 0
            n_fadl += 1 if fadl else 0
            n_meaning += 1 if meaning else 0

    out = {
        'schema': 'ADHKAR-MEANING',
        'schemaVersion': 1,
        'note': ('التخريج والفضل منقولين بالحرف من حاشية حصن المسلم في الأصل. '
                 'الدرجة مستخرجة من نص الحاشية نفسه (تصحيح أو تحسين مذكور '
                 'بالاسم، أو تخريج في الصحيحين، أو إشارة الحاشية لكتاب من '
                 'كتب الألباني المصححة)، واللي مالهاش دليل بتفضل فاضية. '
                 'المعنى مكتوب عندنا بكلام بسيط.'),
        'items': items,
    }
    io.open(OUT, 'w', encoding='utf-8').write(
        json.dumps(out, ensure_ascii=False, indent=2) + '\n')
    print('items', len(items), 'meaning', n_meaning,
          'grade', n_grade, 'fadl', n_fadl)


if __name__ == '__main__':
    main()
