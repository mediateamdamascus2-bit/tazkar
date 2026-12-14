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

# ---- security headers (CSP with hashes of the inline scripts) ----
import re, hashlib, base64
html = open('index.html', encoding='utf8').read()
hashes = ["'sha256-" + base64.b64encode(hashlib.sha256(m.encode('utf8')).digest()).decode() + "'"
          for m in re.findall(r'<script>(.*?)</script>', html, re.S)]
sb_host = cfg.get('url', '').replace('https://', '')
csp = "; ".join([
    "default-src 'self'",
    "script-src 'self' " + " ".join(hashes),
    "style-src 'self' 'unsafe-inline' https://fonts.googleapis.com",
    "font-src 'self' https://fonts.gstatic.com",
    "img-src 'self' data: blob:" + (f" https://{sb_host}" if sb_host else ""),
    "media-src 'self'",
    "connect-src 'self'" + (f" https://{sb_host} wss://{sb_host}" if sb_host else ""),
    "frame-src 'none'", "frame-ancestors 'none'", "object-src 'none'",
    "base-uri 'self'", "form-action 'self'", "upgrade-insecure-requests"])
sec = [
    {"key": "Content-Security-Policy", "value": csp},
    {"key": "Strict-Transport-Security", "value": "max-age=63072000; includeSubDomains; preload"},
    {"key": "X-Content-Type-Options", "value": "nosniff"},
    {"key": "X-Frame-Options", "value": "DENY"},
    {"key": "Referrer-Policy", "value": "strict-origin-when-cross-origin"},
    {"key": "Permissions-Policy", "value": "camera=(), microphone=(), geolocation=(), payment=(), usb=(), interest-cohort=()"},
    {"key": "Cross-Origin-Opener-Policy", "value": "same-origin"},
]
vj = {"cleanUrls": True, "headers": [
    {"source": "/(.*)", "headers": sec},
    {"source": "/a/(.*)", "headers": [{"key": "Cache-Control", "value": "public, max-age=604800"}]},
    {"source": "/supabase/(.*).sql", "headers": [{"key": "X-Robots-Tag", "value": "noindex"}]}]}
json.dump(vj, open('vercel.json', 'w'), indent=2)
print('csp hashes', len(hashes))
