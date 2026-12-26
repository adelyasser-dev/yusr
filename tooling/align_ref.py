"""مرجع المحاذاة: اللي اتسمع ← النص المتوقع، والحكم لكل كلمة + عدّات المد.

دي النسخة اللي هتتكتب في الكوتلن بنفس القواعد، ومكتوبة هنا عشان تتجرّب
على بيانات معروفة قبل ما تدخل التطبيق.
"""
import difflib, json, sys

LONG = set('او يٲۦۥ'.replace(' ',''))  # حروف المد الطويلة
MIN_PROB = 0.3      # تحته: الرمز بيتشال (سكوت أحسن من تصحيح غلط)
MIN_PROB_JALI = 0.7 # تحته: مش بنقول «غلط واضح»


def load_expected(path):
    out = {}
    for line in open(path, encoding='utf-8'):
        k, ph, sp = line.rstrip('\n').split('\t')
        spans = [tuple(int(x) for x in p.split('-')) for p in sp.split(',')]
        out[k] = (ph, spans)
    return out


def madd_runs(ph, min_len=2):
    """كل مقطع مد: (بداية، طول، الحرف). [min_len] للجانب اللي بيتقاس."""
    runs, i, n = [], 0, len(ph)
    while i < n:
        if ph[i] in LONG:
            j = i
            while j < n and ph[j] == ph[i]:
                j += 1
            if j - i >= min_len:
                runs.append((i, j - i, ph[i]))
            i = j
        else:
            i += 1
    return runs


def verdict(expected_ph, spans, heard, probs, min_prob=MIN_PROB):
    """بيرجّع (حكم كل كلمة، فروق الحروف، فروق المد)."""
    # 1) الرموز اللي الموديل مش واثق فيها بتتشال قبل أي حكم.
    keep = [i for i, p in enumerate(probs) if p >= min_prob]
    h = ''.join(heard[i] for i in keep)
    dropped = len(heard) - len(h)
    # المواضع اللي اتشالت في الجانب المسموع (بعد الحذف) — أي فرق جاي منها
    # بيتساب من غير حكم: الموديل مش واثق، والسكوت أحسن من تصحيح غلط.
    dropped_at = set()
    removed = 0
    for i, p in enumerate(probs):
        if p < min_prob:
            dropped_at.add(i - removed)
            removed += 1

    # 2) محاذاة على مستوى الرمز.
    sm = difflib.SequenceMatcher(a=expected_ph, b=h, autojunk=False)
    per_word = [{'ok': True, 'notes': []} for _ in spans]

    def word_of(idx):
        for w, (a, b) in enumerate(spans):
            if a <= idx < b:
                return w
        return len(spans) - 1 if spans else 0

    for tag, i1, i2, j1, j2 in sm.get_opcodes():
        if tag == 'equal':
            continue
        # الفرق بيلمس رمز اتشال لثقة واطية؟ يبقى مفيش حكم.
        if any(j in dropped_at for j in range(j1, j2 + 1)):
            continue
        w = word_of(i1 if i1 < len(expected_ph) else len(expected_ph) - 1)
        per_word[w]['ok'] = False
        per_word[w]['notes'].append({
            'kind': tag,                       # replace / delete / insert
            'expected': expected_ph[i1:i2],
            'heard': h[j1:j2],
            'at': i1,
        })

    # 3) المد: نفس الموضع في المتوقع والمسموع، والفرق في العدّات.
    madd = []
    for (start, count, ch) in madd_runs(expected_ph):
        # نافذة صغيرة حوالي الموضع في المسموع بعد المحاذاة
        lo = max(0, start - 2)
        hi = min(len(h), start + count + 2)
        heard_run = 0
        for (hs, hc, hch) in madd_runs(h, min_len=1):
            if lo <= hs <= hi and hch == ch:
                heard_run = max(heard_run, hc)
        if heard_run == 0:
            madd.append({'at': start, 'expected': count, 'heard': 0,
                         'word': word_of(start)})
        elif heard_run != count:
            madd.append({'at': start, 'expected': count, 'heard': heard_run,
                         'word': word_of(start)})
    return per_word, madd, dropped


if __name__ == '__main__':
    exp = load_expected('/tmp/kp/tooling/expected_phonemes.txt')
    ph, spans = exp['1:1']
    print('expected 1:1:', ph)
    print('words:', len(spans), '| madd runs:', madd_runs(ph))

    # حالة ١: تلاوة صح — المسموع = المتوقع، ثقة عالية.
    probs = [0.95] * len(ph)
    pw, madd, dropped = verdict(ph, spans, ph, probs)
    print('\n[صح] كلمات عليها ملاحظات:', sum(1 for w in pw if not w['ok']),
          '| فروق مد:', madd, '| رموز مشالة:', dropped)

    # حالة ٢: غلطة حرف في الكلمة التالتة + مد قصير في الكلمة التانية.
    heard = list(ph)
    # اقصر المد في «الرحمن» (اا -> ا)
    i = heard.index('ا')
    heard[i + 1] = ''  # نحذف واحدة
    heard = ''.join(heard)
    probs = [0.95] * len(heard)
    pw, madd, dropped = verdict(ph, spans, heard, probs)
    print('\n[مد قصير] كلمات عليها ملاحظات:',
          [k for k, w in enumerate(pw) if not w['ok']], '| مد:', madd)

    # حالة ٣: ثقة واطية — الموديل مش متأكد، فلازم يسكت.
    heard2 = ph[:8] + 'ب' + ph[9:]
    probs2 = [0.95] * len(heard2)
    probs2[8] = 0.12
    pw, madd, dropped = verdict(ph, spans, heard2, probs2)
    print('\n[ثقة واطية] رموز مشالة:', dropped, '| كلمات عليها ملاحظات:',
          [k for k, w in enumerate(pw) if not w['ok']])
