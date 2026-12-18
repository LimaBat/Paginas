"""Gera a versão web do Páginas (iPad, iPhone, navegador) a partir do que o preparar.py montou.

Uso: python ferramentas/web.py [pasta de saída]     (padrão: docs/app, publicada no GitHub Pages)
Precisa rodar DEPOIS do preparar.py. Usa VERSAO e SOCIAL_URL (o servidor do Páginas na Cloudflare).
"""
import json, os, shutil, sys

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WEB = os.path.join(RAIZ, "ferramentas", "web")
saida = sys.argv[1] if len(sys.argv) > 1 else os.path.join(RAIZ, "docs", "app")
assets = os.path.join(RAIZ, "android", "app", "src", "main", "assets")
cfg = json.load(open(os.path.join(assets, "config.json"), encoding="utf-8"))
html = open(os.path.join(assets, "index.html"), encoding="utf-8").read()
versao = cfg.get("versao") or "1.0"
social = (os.environ.get("SOCIAL_URL") or cfg.get("socialUrl") or "").strip().rstrip("/")
if not social: sys.exit("faltou SOCIAL_URL: sem ele a versão web não busca livros nem usa a IA")

ponte = open(os.path.join(WEB, "ponte.js"), encoding="utf-8").read().replace("__SOCIAL__", social)
cabeca = ('<meta name="apple-mobile-web-app-capable" content="yes">\n'
          '<meta name="mobile-web-app-capable" content="yes">\n'
          '<meta name="apple-mobile-web-app-status-bar-style" content="default">\n'
          '<meta name="apple-mobile-web-app-title" content="Páginas">\n'
          '<meta name="theme-color" content="#f6f1e7">\n'
          '<link rel="manifest" href="manifest.webmanifest">\n'
          '<link rel="apple-touch-icon" href="icone.png">\n'
          '<script>' + ponte + '</script>\n')
i = html.find('<meta charset="utf-8">')
if i < 0: sys.exit("não achei o <head> do Paginas")
i += len('<meta charset="utf-8">\n')
html = html[:i] + cabeca + html[i:]
html = html.replace('content="width=device-width, initial-scale=1"', 'content="width=device-width, initial-scale=1, viewport-fit=cover"', 1)
html = (html.replace("__TOKEN__", "web").replace("__VERSAO__", versao).replace("__REPO__", "")
            .replace("__PLAT__", "web").replace("__SOCIAL__", social))
for marca in ("__TOKEN__", "__PLAT__", "__SOCIAL__"):
    if marca in html: sys.exit("sobrou " + marca)

os.makedirs(saida, exist_ok=True)
open(os.path.join(saida, "index.html"), "w", encoding="utf-8", newline="\n").write(html)
open(os.path.join(saida, "sw.js"), "w", encoding="utf-8", newline="\n").write(
    open(os.path.join(WEB, "sw.js"), encoding="utf-8").read().replace("__VERSAO__", versao))
shutil.copyfile(os.path.join(RAIZ, "docs", "icone-512.png"), os.path.join(saida, "icone.png"))
json.dump({"name": "Páginas", "short_name": "Páginas", "description": "Hábito de leitura e biblioteca virtual",
           "start_url": "./", "scope": "./", "display": "standalone", "orientation": "any", "lang": "pt-BR",
           "background_color": "#f6f1e7", "theme_color": "#f6f1e7",
           "icons": [{"src": "icone.png", "sizes": "512x512", "type": "image/png", "purpose": "any"}]},
          open(os.path.join(saida, "manifest.webmanifest"), "w", encoding="utf-8"), ensure_ascii=False)
print("ok: versão web", versao, "em", saida, "| servidor:", social)
