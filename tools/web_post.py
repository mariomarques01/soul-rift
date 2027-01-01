"""Ajusta o app instalável depois da exportação do Godot: python3 tools/web_post.py build/web"""
import json,sys,pathlib
d=pathlib.Path(sys.argv[1]); p=d/'index.service.worker.js'; s=p.read_text()
for a,b in (
    # versão nova assume na hora e nunca mistura arquivos velhos do cache do navegador
    ("cache.addAll(CACHED_FILES)))","cache.addAll(CACHED_FILES.map((f) => new Request(f, { cache: 'reload' })))).then(() => self.skipWaiting()))"),
    ("return ('navigationPreload' in self.registration) ? self.registration.navigationPreload.enable() : Promise.resolve();","return self.clients.claim();"),
    ("await self.fetch(event.request)","await self.fetch(event.request.url, { cache: 'no-cache' })"),
    ("if (isCacheable) {\n\t\t// And","if (isCacheable && response.ok) {\n\t\t// And"),
    ("let cached = await cache.match(event.request);","let cached = await cache.match(isNavigate ? CACHED_FILES[0] : event.request);"),
    ('"index.html",','"index.html","index.512x512.png",'),
):
    assert s.count(a)==1,('o service worker do Godot mudou',a); s=s.replace(a,b)
p.write_text(s)
p=d/'index.manifest.json'; m=json.loads(p.read_text())
m.update(id='./',scope='./',start_url='./index.html',short_name='Soul Rift',lang='pt-BR',description='Terror sobrenatural em 3D: invada a mansão, capture as entidades e use os poderes delas.',theme_color='#03030a',categories=['games'])
m['icons'].append({**m['icons'][-1],'purpose':'maskable'}); p.write_text(json.dumps(m,ensure_ascii=False))
