# يبني index.html لنسخة Vercel من ملف الموقع الأصلي
import sys, json
src = sys.argv[1]
cfg = json.load(open('supabase/config.json', encoding='utf8'))
s = open(src, encoding='utf8').read()
head = '''<!doctype html>
<html lang="ar" dir="rtl">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover">
<meta name="description" content="تَذكار: هدايا دمشقية مصنوعة يدوياً. صدف وموزاييك، نحاسيات، بروكار، أقلام، عطور، دروع تكريمية وشارات. هديّةُ اليوم، وذكرى في كلّ يوم.">
<meta property="og:title" content="تَذكار | هدايا دمشقية">
<meta property="og:description" content="هديّةُ اليوم، وذكرى في كلّ يوم.">
<meta property="og:image" content="https://tazkar.vercel.app/a/hero.jpg">
<meta property="og:url" content="https://tazkar.vercel.app/">
<meta property="og:type" content="website">
<meta name="twitter:card" content="summary_large_image">
<meta name="theme-color" content="#303D30">
<link rel="icon" href="/a/jasmine.png">
'''
lines = s.split('\n'); title = lines[0]
body = '\n'.join(l for l in lines[1:] if not l.startswith('<meta name="claude:'))
i = body.index('</style>') + len('</style>')
sb = ''
if cfg.get('url') and cfg.get('key'):
    sb = ('<script src="/vendor/supabase.js"></script>\n<script>window.TAZKAR_CONFIG=' + json.dumps(cfg) + ';</script>\n'
          '<script src="/supabase/shim.js"></script>\n')
body = body[:i] + body[i:].replace('<script>\n{', sb + '<script>\n{', 1)
open('index.html', 'w', encoding='utf8').write(head + title + '\n' + body[:i] + '\n</head>\n<body>\n' + body[i:] + '\n</body>\n</html>\n')
print('built', 'with supabase' if sb else 'static')
