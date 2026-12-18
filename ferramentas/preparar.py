"""Prepara os arquivos de distribuição a partir de Paginas.bat (o programa inteiro).

Gera:
  build/Paginas.bat                          versão para Windows, com a configuração abaixo
  android/app/src/main/assets/index.html     a mesma tela, para o app Android
  android/app/src/main/assets/config.json    a mesma configuração, para o app Android
  android/app/src/main/assets/icone.png

Variáveis de ambiente (todas opcionais; na publicação vêm dos segredos do GitHub):
  VERSAO          ex.: 1.2 ou v1.2
  ATUALIZA_REPO   "usuario/repositorio" do GitHub (aviso de versão nova e atualização em um clique)
  IA_PROXY_URL    endereço do intermediário de IA (o mesmo do Investe.AI)
  IA_PROXY_TOKEN  a senha APP_TOKEN do intermediário
  SOCIAL_URL      endereço do servidor social (Comunidade); o GitHub Actions publica e preenche sozinho
  GOOGLE_CLIENT_ID / GOOGLE_CLIENT_SECRET   cliente OAuth do Google, tipo "App para computador" (pode ser o mesmo do Investe.AI)
"""
import json, os, re, shutil, sys

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
src = open(os.path.join(RAIZ, "Paginas.bat"), encoding="utf-8").read().replace("\r\n", "\n")

env = lambda k: (os.environ.get(k) or "").strip()
cfg = {
    "versao": env("VERSAO").lstrip("vV").lstrip(". -"),
    "repo": env("ATUALIZA_REPO"),
    "iaProxyUrl": env("IA_PROXY_URL").rstrip("/"),
    "iaProxyToken": env("IA_PROXY_TOKEN"),
    "googleClientId": env("GOOGLE_CLIENT_ID"),
    "googleClientSecret": env("GOOGLE_CLIENT_SECRET"),
    "socialUrl": env("SOCIAL_URL").rstrip("/"),
}
nomes = {"versao": "APP_VERSAO", "repo": "ATUALIZA_REPO", "iaProxyUrl": "IA_PROXY_URL", "iaProxyToken": "IA_PROXY_TOKEN",
         "googleClientId": "G_CLIENT_ID", "googleClientSecret": "G_CLIENT_SECRET", "socialUrl": "SOCIAL_URL"}

for chave, nome in nomes.items():
    m = re.search(rf"^\${nome} = '((?:[^']|'')*)'$", src, re.M)
    if not m: sys.exit(f"não achei ${nome} no Paginas.bat")
    if cfg[chave]:
        val = cfg[chave].replace("'", "''")
        src = src[:m.start()] + f"${nome} = '{val}'" + src[m.end():]
    else:
        cfg[chave] = m.group(1).replace("''", "'")  # mantém o que está no arquivo

if cfg["iaProxyUrl"] and not re.match(r"https?://", cfg["iaProxyUrl"]):
    cfg["iaProxyUrl"] = "https://" + cfg["iaProxyUrl"]
    m = re.search(r"^\$IA_PROXY_URL = '.*'$", src, re.M)
    src = src[:m.start()] + "$IA_PROXY_URL = '" + cfg["iaProxyUrl"].replace("'", "''") + "'" + src[m.end():]
if cfg["socialUrl"] and not re.match(r"https?://", cfg["socialUrl"]):
    cfg["socialUrl"] = "https://" + cfg["socialUrl"]
    m = re.search(r"^\$SOCIAL_URL = '.*'$", src, re.M)
    src = src[:m.start()] + "$SOCIAL_URL = '" + cfg["socialUrl"].replace("'", "''") + "'" + src[m.end():]
if not cfg["socialUrl"]: print("AVISO: sem SOCIAL_URL: a aba Comunidade fica desativada.")
if not cfg["iaProxyUrl"]: print("AVISO: sem IA_PROXY_URL: a IA só funciona se a pessoa colocar a própria chave em Ajustes.")
if not (cfg["googleClientId"] and cfg["googleClientSecret"]): print("AVISO: sem GOOGLE_CLIENT_ID/SECRET: o login com Google fica desativado.")

# leitura de PDF: embute o pdf.js (Mozilla, Apache 2.0) no lugar da marca <!--PDFJS-->, sem executar até ser usado
pdfjs = os.path.join(RAIZ, "ferramentas", "pdfjs")
if "<!--PDFJS-->" in src:
    def _js(nome):
        t = open(os.path.join(pdfjs, nome), encoding="utf-8").read().replace("\r\n", "\n")
        if "</script" in t.lower(): sys.exit(nome + " contém </script")
        return t
    tags = ('<script type="text/plain" id="pdfjs-lib">' + _js("pdf.min.js") + '</script>\n'
            '<script type="text/plain" id="pdfjs-worker">' + _js("pdf.worker.min.js") + '</script>')
    src = src.replace("<!--PDFJS-->", tags, 1)
else:
    print("AVISO: sem a marca <!--PDFJS-->: a importação de PDF fica desativada.")

marca = "\n::HTML_START\n"
i = src.find(marca)
if i < 0 or "#PS_START\n" not in src: sys.exit("Paginas.bat incompleto (marcas #PS_START / ::HTML_START)")
html = src[i + len(marca):]

os.makedirs(os.path.join(RAIZ, "build"), exist_ok=True)
with open(os.path.join(RAIZ, "build", "Paginas.bat"), "wb") as f:
    f.write(src.replace("\n", "\r\n").encode("utf-8"))

assets = os.path.join(RAIZ, "android", "app", "src", "main", "assets")
os.makedirs(assets, exist_ok=True)
with open(os.path.join(assets, "index.html"), "w", encoding="utf-8", newline="\n") as f:
    f.write(html)
with open(os.path.join(assets, "config.json"), "w", encoding="utf-8") as f:
    json.dump(cfg, f, ensure_ascii=False)
shutil.copyfile(os.path.join(RAIZ, "icone.png"), os.path.join(assets, "icone.png"))
mr = re.search(r'<script type="application/json" id="reflexoes">(.*?)</script>', html, re.S)
if not mr: sys.exit("faltou a lista de reflexões no Paginas.bat")
json.loads(mr.group(1))
with open(os.path.join(assets, "reflexoes.json"), "w", encoding="utf-8") as f:
    f.write(mr.group(1))

print("ok: build/Paginas.bat e assets do Android, versão", cfg["versao"],
      "| IA:", "intermediário" if cfg["iaProxyUrl"] else "sem", "| Google:", "sim" if cfg["googleClientId"] else "não")
