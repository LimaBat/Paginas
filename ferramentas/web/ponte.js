/* Páginas na web (iPad, iPhone, qualquer navegador): faz o papel do programa do computador.
   Responde às chamadas /api/... dentro da própria página: guarda tudo no aparelho (IndexedDB)
   e busca as bibliotecas e a IA pelo servidor do Páginas na Cloudflare. */
(function () {
  'use strict';
  var SOCIAL = '__SOCIAL__'.replace(/\/+$/, '');
  var MODELO = 'claude-haiku-5-5';
  var BANCO = null;
  function banco() {
    if (BANCO) return BANCO;
    BANCO = new Promise(function (ok, erro) {
      var r = indexedDB.open('paginas', 1);
      r.onupgradeneeded = function () { var d = r.result; ['kv', 'livros', 'arquivos'].forEach(function (n) { if (!d.objectStoreNames.contains(n)) d.createObjectStore(n); }); };
      r.onsuccess = function () { ok(r.result); };
      r.onerror = function () { BANCO = null; erro(r.error || new Error('Não consegui abrir o armazenamento do navegador.')); };
    });
    return BANCO;
  }
  function op(loja, modo, fn) {
    return banco().then(function (d) {
      return new Promise(function (ok, erro) {
        var t = d.transaction(loja, modo), s = t.objectStore(loja), req = fn(s), res;
        if (req) req.onsuccess = function () { res = req.result; };
        t.oncomplete = function () { ok(res); };
        t.onerror = t.onabort = function () { erro(t.error || new Error('O navegador não deixou guardar (espaço cheio?).')); };
      });
    });
  }
  var ler = function (l, k) { return op(l, 'readonly', function (s) { return s.get(k); }); };
  var gravar = function (l, k, v) { return op(l, 'readwrite', function (s) { return s.put(v, k); }); };
  var apagar = function (l, k) { return op(l, 'readwrite', function (s) { return s.delete(k); }); };
  try { if (navigator.storage && navigator.storage.persist) navigator.storage.persist(); } catch (e) {}

  function resp(corpo, status, tipo) {
    return new Response(corpo, { status: status || 200, headers: { 'Content-Type': tipo || 'application/json; charset=utf-8' } });
  }
  var js = function (o, status) { return resp(JSON.stringify(o), status); };
  var ORIG = window.fetch.bind(window);
  function pelaPonte(u) {
    if (!SOCIAL || SOCIAL.charAt(0) === '_') return Promise.reject(new Error('A versão web ainda não está ligada ao servidor do Páginas.'));
    return ORIG(SOCIAL + '/web/proxy?u=' + encodeURIComponent(u)).catch(function () { throw new Error('Sem conexão com a internet.'); });
  }
  // primeiro tenta direto do aparelho (alguns sites bloqueiam servidores, mas liberam navegadores);
  // se o site não deixar (CORS), vai pelo servidor do Páginas
  var semDireto = { 'www.gutenberg.org': 1, 'gutenberg.org': 1 };
  function ponte(u) {
    var url;
    try { url = new URL(u); } catch (e) { return pelaPonte(u); }
    if (/wikisource\.org$/.test(url.hostname) && /api\.php$/.test(url.pathname) && !url.searchParams.has('origin')) url.searchParams.set('origin', '*');
    if (semDireto[url.hostname] || /\.us\.archive\.org$/.test(url.hostname) || /\/download\//.test(url.pathname)) return pelaPonte(u);
    return ORIG(url.toString(), { mode: 'cors', credentials: 'omit' })
      .then(function (r) { if (r.ok) return r; throw new Error('HTTP ' + r.status); })
      .catch(function () { semDireto[url.hostname] = 1; return pelaPonte(u); });
  }
  function repassa(r) {
    return r.text().then(function (t) {
      if (r.ok) return resp(t, 200, r.headers.get('Content-Type') || 'application/json; charset=utf-8');
      var m = '';
      try { var j = JSON.parse(t); m = j.error || j.erro || ''; } catch (e) {}
      return js({ error: m || ('Erro ' + r.status + ' na biblioteca.') }, 502);
    });
  }
  // o Gutendex às vezes bloqueia servidores: aí a busca vai direto no catálogo do Projeto Gutenberg (OPDS)
  function catalogoGutenberg(q) {
    var termos = [q.get('search') || '', q.get('topic') || ''].join(' ').trim();
    var ls = (q.get('languages') || '').split(',').filter(Boolean);
    if (ls.length === 1) termos += ' l.' + ls[0];
    if (q.get('ids')) return Promise.resolve(js({ count: 0, next: null, results: [] }));
    var pg = Math.max(1, parseInt(q.get('page') || '1', 10) || 1);
    var u = 'https://www.gutenberg.org/ebooks/search.opds/?sort_order=downloads&start_index=' + ((pg - 1) * 25 + 1) + (termos.trim() ? '&query=' + encodeURIComponent(termos.trim()) : '');
    return pelaPonte(u).then(function (r) { if (!r.ok) throw new Error('O Projeto Gutenberg não respondeu agora.'); return r.text(); }).then(function (x) {
      var d = new DOMParser().parseFromString(x, 'application/xml'), out = [];
      Array.prototype.forEach.call(d.getElementsByTagName('entry'), function (e) {
        var id = '', links = e.getElementsByTagName('link');
        for (var i = 0; i < links.length && !id; i++) { var m = /\/ebooks\/(\d+)/.exec(links[i].getAttribute('href') || ''); if (m) id = m[1]; }
        var idt = (e.getElementsByTagName('id')[0] || {}).textContent || '', m2 = /ebooks\/(\d+)/.exec(idt);
        if (!id && m2) id = m2[1];
        if (!id) return;
        var tit = ((e.getElementsByTagName('title')[0] || {}).textContent || '').trim();
        var aut = ((e.getElementsByTagName('content')[0] || {}).textContent || '').trim();
        if (!tit) return;
        out.push({ id: +id, title: tit, authors: aut ? [{ name: aut }] : [], languages: [], subjects: [], bookshelves: [], download_count: 0,
          formats: { 'text/plain; charset=utf-8': 'https://www.gutenberg.org/ebooks/' + id + '.txt.utf-8', 'image/jpeg': 'https://www.gutenberg.org/cache/epub/' + id + '/pg' + id + '.cover.medium.jpg' } });
      });
      return js({ count: out.length + (out.length >= 25 ? 25 : 0), next: out.length >= 25 ? 'mais' : null, previous: null, results: out });
    });
  }
  var ARQ = /^[A-Za-z0-9_\-]{4,60}\.(pdf|mp3|ogg|oga|m4a|aac|wav|opus|flac|webm)$/;
  var TIPOS = { pdf: 'application/pdf', mp3: 'audio/mpeg', m4a: 'audio/mp4', oga: 'audio/ogg', opus: 'audio/ogg', ogg: 'audio/ogg', aac: 'audio/aac', wav: 'audio/wav', flac: 'audio/flac', webm: 'audio/webm' };
  var corpoDe = function (init) { return init.body == null ? Promise.resolve(new Blob([])) : new Response(init.body).blob(); };

  function rota(url, init) {
    var u = new URL(url, location.href), c = u.pathname, q = u.searchParams, metodo = (init.method || 'GET').toUpperCase();
    switch (c) {
      case '/api/ping': case '/api/bye': case '/api/notif': case '/api/notif/teste': case '/api/lembrete':
        return Promise.resolve(js({ ok: true }));
      case '/api/load':
        return ler('kv', 'dados').then(function (t) { return resp(t || '{}'); });
      case '/api/save':
        return corpoDe(init).then(function (b) { return b.text(); }).then(function (t) {
          if (t.length < 2 || t.charAt(0) !== '{') return js({ error: 'dados invalidos' }, 400);
          return ler('kv', 'dados').then(function (ant) { return ant ? gravar('kv', 'dados.ant', ant) : null; })
            .then(function () { return gravar('kv', 'dados', t); }).then(function () { return js({ ok: true }); });
        });
      case '/api/catalog': {
        var p = new URLSearchParams();
        ['search', 'languages', 'topic', 'page', 'sort', 'ids'].forEach(function (k) { if (q.get(k)) p.set(k, q.get(k)); });
        return ponte('https://gutendex.com/books/?' + p.toString())
          .then(function (r) { if (!r.ok) throw new Error('HTTP ' + r.status); return r.text(); })
          .then(function (t) { JSON.parse(t); return resp(t); })
          .catch(function () { return catalogoGutenberg(q); });
      }
      case '/api/cover': {
        var t = q.get('title') || '', a = q.get('author') || '';
        if (!t || t.length > 200) return Promise.resolve(js({ error: 'titulo invalido' }, 400));
        return ponte('https://openlibrary.org/search.json?limit=5&fields=cover_i,title,author_name&title=' + encodeURIComponent(t) + (a && a.length <= 200 ? '&author=' + encodeURIComponent(a) : '')).then(repassa);
      }
      case '/api/remote':
        return ponte(q.get('u') || '').then(repassa);
      case '/api/book': {
        var gid = q.get('gid') || '';
        if (!/^[A-Za-z0-9_.:\-]{1,120}$/.test(gid)) return Promise.resolve(js({ error: 'livro invalido' }, 400));
        if (metodo === 'POST') return corpoDe(init).then(function (b) { return b.text(); }).then(function (t) {
          if (t.length < 200) return js({ error: 'texto invalido' }, 400);
          return gravar('livros', gid, t).then(function () { return js({ ok: true }); });
        });
        return ler('livros', gid).then(function (t) {
          if (t) return resp(t, 200, 'text/plain; charset=utf-8');
          var fonte = q.get('u') || '';
          if (!fonte) return js({ error: 'livro ainda nao baixado' }, 404);
          if (!/^https?:\/\/([^\/]*\.)?(gutenberg\.org|archive\.org)\//i.test(fonte)) return js({ error: 'endereco de livro nao permitido' }, 400);
          return ponte(fonte).then(function (r) {
            if (!r.ok) return repassa(r);
            return r.text().then(function (txt) {
              if (txt.charCodeAt(0) === 0xFEFF) txt = txt.slice(1);
              if (txt.length < 500) return js({ error: 'O texto baixado veio vazio.' }, 502);
              return gravar('livros', gid, txt).then(function () { return resp(txt, 200, 'text/plain; charset=utf-8'); });
            });
          });
        });
      }
      case '/api/arquivo': {
        var id = q.get('id') || '';
        if (!ARQ.test(id)) return Promise.resolve(js({ error: 'arquivo invalido' }, 400));
        if (metodo === 'POST') {
          if (q.get('apagar') === '1') return apagar('arquivos', id).then(function () { return js({ ok: true }); });
          var parte = parseInt(q.get('parte') || '0', 10) || 0;
          return Promise.all([corpoDe(init), parte > 0 ? ler('arquivos', id) : null]).then(function (r) {
            var b = r[1] ? new Blob([r[1], r[0]]) : r[0];
            if (b.size > 400 * 1024 * 1024) return apagar('arquivos', id).then(function () { return js({ error: 'O PDF passa de 400 MB.' }, 400); });
            return gravar('arquivos', id, b).then(function () { return js({ ok: true, tam: b.size }); });
          });
        }
        return ler('arquivos', id).then(function (b) {
          if (!b) return js({ error: 'Este PDF nao esta neste aparelho.' }, 404);
          return resp(b, 200, TIPOS[id.split('.').pop()] || 'application/octet-stream');
        });
      }
      case '/api/icon':
        return ORIG('icone.png');
      case '/api/config': {
        var chave = function () { try { return localStorage.getItem('paginas.apiKey') || ''; } catch (e) { return ''; } };
        var pronto = function () { return js({ hasKey: !!chave(), proxy: !!SOCIAL && SOCIAL.charAt(0) !== '_', googleClientId: '', port: 0 }); };
        if (metodo !== 'POST') return Promise.resolve(pronto());
        return corpoDe(init).then(function (b) { return b.text(); }).then(function (t) {
          var o = {}; try { o = JSON.parse(t); } catch (e) {}
          if (o.apiKey != null) { var k = String(o.apiKey).trim(); if (k.length > 300) return js({ error: 'chave invalida' }, 400); try { localStorage.setItem('paginas.apiKey', k); } catch (e) {} }
          return pronto();
        });
      }
      case '/api/google/status':
        return Promise.resolve(js({ available: false, connected: false, email: '', name: '', picture: '' }));
      case '/api/atualizar':
        setTimeout(function () { location.reload(); }, 300);
        return Promise.resolve(js({ ok: true, exe: false }));
      case '/api/ai':
        return corpoDe(init).then(function (b) { return b.text(); }).then(function (t) {
          var k = ''; try { k = localStorage.getItem('paginas.apiKey') || ''; } catch (e) {}
          if (!k) return ORIG(SOCIAL + '/web/ia', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: t })
            .catch(function () { throw new Error('Não consegui falar com a IA. Confira a internet e tente de novo.'); })
            .then(function (r) { return r.text().then(function (x) { var j = {}; try { j = JSON.parse(x); } catch (e) {} return r.ok ? js({ text: j.text || '' }) : js({ error: j.error || j.erro || 'A IA não respondeu agora.' }, 502); }); });
          // chave própria da Anthropic: pede o texto do pedido ao servidor e fala direto com a Anthropic
          return ORIG(SOCIAL + '/web/prompt', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: t })
            .then(function (r) { return r.json(); })
            .then(function (p) {
              if (!p.sys) return js({ error: p.error || p.erro || 'Pedido inválido.' }, 400);
              return ORIG('https://api.anthropic.com/v1/messages', { method: 'POST', headers: { 'Content-Type': 'application/json', 'x-api-key': k, 'anthropic-version': '2023-06-01', 'anthropic-dangerous-direct-browser-access': 'true' },
                body: JSON.stringify({ model: MODELO, max_tokens: p.max || 500, system: p.sys, messages: [{ role: 'user', content: p.usr }] }) })
                .then(function (r) { return r.json().then(function (j) {
                  if (!r.ok) return js({ error: (j.error && j.error.message) || ('Erro ' + r.status + ' ao falar com a IA.') }, 502);
                  return js({ text: (j.content || []).filter(function (b) { return b.type === 'text'; }).map(function (b) { return b.text; }).join('\n') });
                }); });
            });
        });
    }
    if (c.indexOf('/api/google/') === 0) return Promise.resolve(js({ error: 'A conta Google ainda não funciona na versão web.' }, 400));
    return Promise.resolve(js({ error: 'nao encontrado' }, 404));
  }

  window.fetch = function (entrada, init) {
    var url = typeof entrada === 'string' ? entrada : (entrada && entrada.url) || '';
    if (url.indexOf('/api/') !== 0) return ORIG(entrada, init);
    init = init || {};
    var sinal = init.signal;
    if (sinal && sinal.aborted) return Promise.reject(new DOMException('Aborted', 'AbortError'));
    var p = Promise.resolve().then(function () { return rota(url, init); });
    if (!sinal) return p;
    return new Promise(function (ok, erro) {
      sinal.addEventListener('abort', function () { erro(new DOMException('Aborted', 'AbortError')); });
      p.then(ok, erro);
    });
  };

  // funciona sem internet depois da primeira vez, e dá para "Adicionar à Tela de Início"
  if ('serviceWorker' in navigator && location.protocol === 'https:') {
    window.addEventListener('load', function () { navigator.serviceWorker.register('sw.js').catch(function () {}); });
  }
})();
