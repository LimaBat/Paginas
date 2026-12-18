package br.paginas.app;

import android.app.Activity;
import android.app.PendingIntent;
import android.content.pm.PackageInstaller;
import android.provider.Settings;
import android.content.ContentValues;
import android.content.Intent;
import android.graphics.Color;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.os.Environment;
import android.provider.MediaStore;
import android.util.Log;
import android.view.View;
import android.view.WindowInsets;
import android.view.WindowInsetsController;
import android.view.WindowManager;
import android.webkit.JavascriptInterface;
import android.webkit.ValueCallback;
import android.webkit.WebChromeClient;
import android.webkit.WebResourceRequest;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import android.widget.FrameLayout;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.io.InputStream;
import java.io.OutputStream;
import java.nio.charset.StandardCharsets;

/** Tela do Páginas: liga o servidor local (Servidor.java) e mostra a mesma interface do Windows num WebView. */
public class MainActivity extends Activity {
    static final String FUNDO = "#f6f1e7";
    static final int ESCOLHER_ARQUIVO = 7;
    static Servidor servidor;            // continua vivo enquanto o processo do app existir
    static volatile String erroServidor;
    WebView web;
    ValueCallback<Uri[]> escolhaPendente;
    String loginPendente;          // volta do login do Google (paginas://login?code=...&state=...)
    volatile boolean paginaPronta;

    /** Ajustes que só existem no celular (vão no fim da página). */
    static final String EXTRA_ANDROID = "<script>\n"
            + "(function(){\n"
            + "  var A = window.PaginasAndroid; if (!A) return;\n"
            + "  try { exportData = function(){ var m = A.salvarBackup(JSON.stringify(state, null, 2), 'paginas-backup-' + todayStr() + '.json'); toast(m); }; } catch (e) {}\n"
            + "  window.paginasSalvar = function(){ try { flushReading(false); } catch (e) {} try { flushSave(); } catch (e) {} try { if (window.Sync) Sync.push(); } catch (e) {} };\n"
            + "  window.paginasVoltar = function(){\n"
            + "    var d = document.getElementById('dlg'); if (d && d.open) { d.close(); return true; }\n"
            + "    var r = document.getElementById('reader');\n"
            + "    if (typeof R !== 'undefined' && R && r && !r.hidden) {\n"
            + "      if ((typeof HS !== 'undefined' && HS.panel) || document.getElementById('rtool')) document.dispatchEvent(new KeyboardEvent('keydown', {key: 'Escape', bubbles: true}));\n"
            + "      else closeReader();\n"
            + "      return true;\n"
            + "    }\n"
            + "    return false;\n"
            + "  };\n"
            + "})();\n"
            + "</script>\n";

    @Override
    protected void onCreate(Bundle estado) {
        super.onCreate(estado);
        web = new WebView(this);
        web.setBackgroundColor(Color.parseColor(FUNDO));
        WebSettings s = web.getSettings();
        s.setJavaScriptEnabled(true);
        s.setDomStorageEnabled(true);
        s.setSupportMultipleWindows(false);
        s.setMediaPlaybackRequiresUserGesture(true);
        s.setUserAgentString(s.getUserAgentString() + " PaginasAndroid/1");
        web.addJavascriptInterface(new Ponte(), "PaginasAndroid");
        web.setWebViewClient(new WebViewClient() {
            @Override
            public void onPageFinished(WebView v, String url) {
                if (url != null && url.startsWith("http://127.0.0.1")) { paginaPronta = true; entregarLogin(); }
            }

            @Override
            public boolean shouldOverrideUrlLoading(WebView v, WebResourceRequest req) {
                Uri u = req.getUrl();
                if ("127.0.0.1".equals(u.getHost())) return false;
                try { startActivity(new Intent(Intent.ACTION_VIEW, u)); } catch (Exception e) { Log.w("Paginas", e); }
                return true;  // links de fora abrem no navegador do celular
            }
        });
        web.setWebChromeClient(new WebChromeClient() {  // necessário para confirm() e para "Importar backup"
            @Override
            public boolean onShowFileChooser(WebView v, ValueCallback<Uri[]> cb, FileChooserParams p) {
                if (escolhaPendente != null) escolhaPendente.onReceiveValue(null);
                escolhaPendente = cb;
                Intent i = new Intent(Intent.ACTION_GET_CONTENT);
                i.addCategory(Intent.CATEGORY_OPENABLE);
                // importar livro em PDF abre direto nos PDFs; o backup continua aceitando qualquer arquivo
                boolean pdf = false;
                for (String t : p.getAcceptTypes()) if (t != null && (t.contains("pdf"))) pdf = true;
                i.setType(pdf ? "application/pdf" : "*/*");
                try { startActivityForResult(Intent.createChooser(i, pdf ? "Escolha o livro em PDF" : "Escolha o backup"), ESCOLHER_ARQUIVO); }
                catch (Exception e) { escolhaPendente = null; return false; }
                return true;
            }
        });

        FrameLayout raiz = new FrameLayout(this);
        raiz.setBackgroundColor(Color.parseColor(FUNDO));
        raiz.addView(web, new FrameLayout.LayoutParams(FrameLayout.LayoutParams.MATCH_PARENT, FrameLayout.LayoutParams.MATCH_PARENT));
        if (Build.VERSION.SDK_INT >= 30) {  // Android 15 desenha atrás das barras: deixa o espaço delas livre
            raiz.setOnApplyWindowInsetsListener((v, ins) -> {
                android.graphics.Insets b = ins.getInsets(WindowInsets.Type.systemBars() | WindowInsets.Type.displayCutout() | WindowInsets.Type.ime());
                v.setPadding(b.left, b.top, b.right, b.bottom);
                return WindowInsets.CONSUMED;
            });
        }
        setContentView(raiz);
        guardarLogin(getIntent());
        web.loadDataWithBaseURL(null, "<html><body style='background:" + FUNDO + "'></body></html>", "text/html", "utf-8", null);
        abrir();
    }

    void abrir() {
        new Thread(() -> {
            try {
                Servidor sv = ligarServidor();
                runOnUiThread(() -> { paginaPronta = false; web.loadUrl(sv.endereco()); });
            } catch (Throwable t) {
                Log.e("Paginas", "servidor", t);
                String msg = "Não consegui abrir o Páginas. Feche o app e abra de novo. (" + t + ")";
                runOnUiThread(() -> web.loadDataWithBaseURL(null,
                        "<html><body style='font-family:sans-serif;padding:24px;background:" + FUNDO + "'><p>" + android.text.Html.escapeHtml(msg) + "</p></body></html>",
                        "text/html", "utf-8", null));
            }
        }, "paginas-inicio").start();
    }

    synchronized Servidor ligarServidor() throws Exception {
        if (servidor != null && servidor.vivo()) return servidor;
        File pasta = getFilesDir();
        File icone = new File(pasta, "icone.png");
        if (!icone.exists()) {
            try (InputStream is = getAssets().open("icone.png"); OutputStream os = new FileOutputStream(icone)) { copiar(is, os); }
        }
        String html;
        try (InputStream is = getAssets().open("index.html")) {
            ByteArrayOutputStream b = new ByteArrayOutputStream();
            copiar(is, b);
            html = b.toString("UTF-8");
        }
        Object dist = null;
        try (InputStream is = getAssets().open("config.json")) {
            ByteArrayOutputStream b = new ByteArrayOutputStream();
            copiar(is, b);
            dist = Servidor.Json.ler(b.toString("UTF-8"));
        } catch (Exception e) { Log.w("Paginas", "sem assets/config.json", e); }
        Servidor sv = new Servidor(pasta, html, EXTRA_ANDROID, dist instanceof java.util.Map ? (java.util.Map<?, ?>) dist : null);
        sv.iniciar(Servidor.PORTA_PADRAO);
        servidor = sv;
        return sv;
    }

    static void copiar(InputStream is, OutputStream os) throws java.io.IOException {
        byte[] buf = new byte[16384];
        int n;
        while ((n = is.read(buf)) > 0) os.write(buf, 0, n);
    }

    /** Funções que a página pode chamar (window.PaginasAndroid). */
    // tela cheia (modo imersivo): esconde a barra de status e a de navegação; um deslize na borda mostra por um instante
    boolean telaCheiaLigada;
    void aplicarTelaCheia(boolean liga) {
        telaCheiaLigada = liga;
        if (Build.VERSION.SDK_INT >= 30) {
            WindowInsetsController c = getWindow().getInsetsController();
            if (c != null) {
                if (liga) { c.setSystemBarsBehavior(WindowInsetsController.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE); c.hide(WindowInsets.Type.systemBars()); }
                else c.show(WindowInsets.Type.systemBars());
            }
        } else {
            getWindow().getDecorView().setSystemUiVisibility(liga
                    ? (View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY | View.SYSTEM_UI_FLAG_FULLSCREEN | View.SYSTEM_UI_FLAG_HIDE_NAVIGATION
                        | View.SYSTEM_UI_FLAG_LAYOUT_STABLE | View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION | View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN)
                    : 0);
        }
        if (Build.VERSION.SDK_INT >= 28) {  // usa a área do recorte da câmera só em tela cheia
            WindowManager.LayoutParams lp = getWindow().getAttributes();
            lp.layoutInDisplayCutoutMode = liga ? WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES : WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_DEFAULT;
            getWindow().setAttributes(lp);
        }
    }

    @Override
    public void onWindowFocusChanged(boolean foco) {
        super.onWindowFocusChanged(foco);
        if (foco && telaCheiaLigada) aplicarTelaCheia(true);   // volta ao imersivo depois de um aviso ou da troca de app
    }

    class Ponte {
        @JavascriptInterface
        public void telaCheia(boolean liga) { runOnUiThread(() -> aplicarTelaCheia(liga)); }

        @JavascriptInterface
        public void atualizarApp(String url) { new Thread(() -> baixarEInstalar(url)).start(); }

        @JavascriptInterface
        public void agendarReflexoes(String cfg) { Reflexoes.agendar(getApplicationContext(), cfg); }

        @JavascriptInterface
        public void reflexaoAgora() { Reflexoes.mostrar(getApplicationContext()); }

        @JavascriptInterface
        public void agendarLembrete(String cfg) { Reflexoes.agendarLembrete(getApplicationContext(), cfg); }

        @JavascriptInterface
        public void lembreteAgora() { Reflexoes.lembrete(getApplicationContext(), true); }

        @JavascriptInterface
        public void pedirPermissao() {
            if (Build.VERSION.SDK_INT >= 33 && checkSelfPermission("android.permission.POST_NOTIFICATIONS") != android.content.pm.PackageManager.PERMISSION_GRANTED)
                runOnUiThread(() -> requestPermissions(new String[]{"android.permission.POST_NOTIFICATIONS"}, 7));
        }

        @JavascriptInterface
        public String salvarBackup(String json, String nome) {
            try {
                byte[] b = json.getBytes(StandardCharsets.UTF_8);
                if (Build.VERSION.SDK_INT >= 29) {
                    ContentValues v = new ContentValues();
                    v.put(MediaStore.Downloads.DISPLAY_NAME, nome);
                    v.put(MediaStore.Downloads.MIME_TYPE, "application/json");
                    v.put(MediaStore.Downloads.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS);
                    Uri u = getContentResolver().insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, v);
                    if (u == null) throw new Exception("sem acesso a Downloads");
                    try (OutputStream os = getContentResolver().openOutputStream(u)) { os.write(b); }
                    return "Backup salvo em Downloads: " + nome;
                }
                File d = getExternalFilesDir(Environment.DIRECTORY_DOWNLOADS);
                if (d == null) d = getFilesDir();
                d.mkdirs();
                File f = new File(d, nome);
                try (OutputStream os = new FileOutputStream(f)) { os.write(b); }
                return "Backup salvo em " + f.getAbsolutePath();
            } catch (Exception e) {
                return "Não consegui salvar o backup: " + e.getMessage();
            }
        }
    }

    /* ---------- atualização por dentro do app: baixa o APK novo e abre a janela "Atualizar" do Android ---------- */
    static final String ACAO_INSTALOU = "br.paginas.app.INSTALOU";

    void atuJs(String estado, String valor) {
        runOnUiThread(() -> { if (web != null) web.evaluateJavascript("window.atuAndroid&&atuAndroid(" + Servidor.Json.str(estado) + "," + Servidor.Json.str(valor == null ? "" : valor) + ")", null); });
    }

    void baixarEInstalar(String url) {
        try {
            // o Android pede, uma vez, a permissão de "instalar apps desconhecidos" para o Páginas
            if (!getPackageManager().canRequestPackageInstalls()) {
                atuJs("permissao", "");
                runOnUiThread(() -> {
                    try { startActivity(new Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:" + getPackageName()))); } catch (Exception e) { }
                });
                return;
            }
            File f = new File(getCacheDir(), "atualizacao.apk");
            HttpURLConnection c = null;
            String u = url;
            for (int pulo = 0; pulo < 5; pulo++) {   // o GitHub redireciona para outro endereço
                c = (HttpURLConnection) new URL(u).openConnection();
                c.setInstanceFollowRedirects(false);
                c.setConnectTimeout(20000);
                c.setReadTimeout(30000);
                c.setRequestProperty("User-Agent", "Paginas-Android");
                int cod = c.getResponseCode();
                if (cod / 100 == 3 && c.getHeaderField("Location") != null) { u = new URL(new URL(u), c.getHeaderField("Location")).toString(); c.disconnect(); continue; }
                if (cod != 200) throw new Exception("o servidor respondeu " + cod);
                break;
            }
            long total = c.getContentLengthLong(), lido = 0;
            int ultimo = -1;
            try (InputStream in = c.getInputStream(); OutputStream out = new FileOutputStream(f)) {
                byte[] buf = new byte[65536];
                int n;
                while ((n = in.read(buf)) > 0) {
                    out.write(buf, 0, n);
                    lido += n;
                    int pct = total > 0 ? (int) (lido * 100 / total) : -1;
                    if (pct != ultimo && (pct % 4 == 0 || pct == 100)) { ultimo = pct; atuJs("progresso", String.valueOf(pct)); }
                }
            } finally { c.disconnect(); }
            byte[] cab = new byte[2];
            try (InputStream in = new FileInputStream(f)) { if (in.read(cab) != 2) throw new Exception("arquivo vazio"); }
            if (f.length() < 100000 || cab[0] != 'P' || cab[1] != 'K') throw new Exception("o arquivo baixado veio incompleto");
            atuJs("instalando", "");
            PackageInstaller pi = getPackageManager().getPackageInstaller();
            PackageInstaller.SessionParams sp = new PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL);
            sp.setAppPackageName(getPackageName());
            if (Build.VERSION.SDK_INT >= 31) sp.setRequireUserAction(PackageInstaller.SessionParams.USER_ACTION_NOT_REQUIRED);
            int id = pi.createSession(sp);
            try (PackageInstaller.Session s = pi.openSession(id)) {
                try (OutputStream o = s.openWrite("paginas.apk", 0, f.length()); InputStream in = new FileInputStream(f)) {
                    byte[] buf = new byte[65536];
                    int n;
                    while ((n = in.read(buf)) > 0) o.write(buf, 0, n);
                    s.fsync(o);
                }
                Intent volta = new Intent(this, MainActivity.class).setAction(ACAO_INSTALOU).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP);
                int fl = PendingIntent.FLAG_UPDATE_CURRENT | (Build.VERSION.SDK_INT >= 31 ? PendingIntent.FLAG_MUTABLE : 0);
                s.commit(PendingIntent.getActivity(this, 7, volta, fl).getIntentSender());
            }
        } catch (Exception e) {
            Log.w("Paginas", "atualizar", e);
            atuJs("erro", e.getMessage());
        }
    }

    // resposta do instalador do Android
    boolean resultadoInstalacao(Intent i) {
        if (i == null || !ACAO_INSTALOU.equals(i.getAction())) return false;
        int st = i.getIntExtra(PackageInstaller.EXTRA_STATUS, -999);
        if (st == PackageInstaller.STATUS_PENDING_USER_ACTION) {
            Intent conf = i.getParcelableExtra(Intent.EXTRA_INTENT);
            if (conf != null) { conf.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK); try { startActivity(conf); atuJs("confirmar", ""); } catch (Exception e) { atuJs("erro", e.getMessage()); } }
        } else if (st == PackageInstaller.STATUS_SUCCESS) atuJs("ok", "");
        else atuJs(st == PackageInstaller.STATUS_FAILURE_ABORTED ? "cancelado" : "erro", i.getStringExtra(PackageInstaller.EXTRA_STATUS_MESSAGE));
        return true;
    }

    @Override
    protected void onNewIntent(Intent i) {
        super.onNewIntent(i);
        if (resultadoInstalacao(i)) return;
        setIntent(i);
        guardarLogin(i);
        entregarLogin();
    }

    void guardarLogin(Intent i) {
        Uri u = i == null ? null : i.getData();
        if (u != null && "paginas".equals(u.getScheme()) && "login".equals(u.getHost()) && u.getEncodedQuery() != null) loginPendente = u.getEncodedQuery();
    }

    /** Passa o código do Google para a página, que conclui o login pelo servidor local. */
    void entregarLogin() {
        if (loginPendente == null || !paginaPronta || web == null) return;
        String qs = loginPendente;
        loginPendente = null;
        web.evaluateJavascript("(function f(n){if(window.googleVoltou)googleVoltou(" + Servidor.Json.str(qs) + ");else if(n<50)setTimeout(function(){f(n+1)},200)})(0)", null);
    }

    @Override
    protected void onActivityResult(int req, int res, Intent dados) {
        super.onActivityResult(req, res, dados);
        if (req != ESCOLHER_ARQUIVO || escolhaPendente == null) return;
        Uri[] r = (res == RESULT_OK && dados != null && dados.getData() != null) ? new Uri[]{dados.getData()} : null;
        escolhaPendente.onReceiveValue(r);
        escolhaPendente = null;
    }

    @Override
    protected void onPause() {
        if (web != null) web.evaluateJavascript("window.paginasSalvar&&paginasSalvar()", null);
        super.onPause();
    }

    @Override
    protected void onResume() {
        super.onResume();
        if (servidor != null && !servidor.vivo()) abrir();  // o sistema fechou o servidor: liga de novo
    }

    @Override
    public void onBackPressed() {
        web.evaluateJavascript("window.paginasVoltar?paginasVoltar():false", v -> {
            if ("true".equals(v)) return;
            if (web.canGoBack()) web.goBack();
            else moveTaskToBack(true);
        });
    }
}
