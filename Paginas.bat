@echo off
setlocal
rem Paginas - habito de leitura + biblioteca virtual (programa em arquivo unico)
rem De dois cliques para abrir. Nao precisa instalar nada.
set "PAGINAS_SELF=%~f0"
start "" /min powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -Command "$f=[IO.File]::ReadAllText($env:PAGINAS_SELF,[Text.Encoding]::UTF8).Replace([string][char]13,''); $a='#PS_'+'START'+[string][char]10; $b=[string][char]10+'::HTML_'+'START'; $i=$f.IndexOf($a)+$a.Length; $j=$f.IndexOf($b); & ([scriptblock]::Create($f.Substring($i,$j-$i)))"
exit /b 0
#PS_START
$ErrorActionPreference = 'Stop'
# ---- configuracao de distribuicao (preenchida na publicacao por ferramentas/preparar.py) ----
$APP_VERSAO = '1.0'
$ATUALIZA_REPO = ''
$IA_PROXY_URL = ''
$IA_PROXY_TOKEN = ''
$G_CLIENT_ID = ''
$G_CLIENT_SECRET = ''
$SOCIAL_URL = ''
if ($IA_PROXY_URL -and $IA_PROXY_URL -notmatch '^https?://') { $IA_PROXY_URL = 'https://' + $IA_PROXY_URL }
$IA_PROXY_URL = $IA_PROXY_URL.TrimEnd('/')
if ($SOCIAL_URL -and $SOCIAL_URL -notmatch '^https?://') { $SOCIAL_URL = 'https://' + $SOCIAL_URL }
$SOCIAL_URL = $SOCIAL_URL.TrimEnd('/')
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
$dir = Join-Path $env:LOCALAPPDATA 'Paginas'
$PGEXE = [string]$env:PAGINAS_EXE   # caminho do Paginas.exe quando o programa foi aberto por ele
if ($PGEXE -and -not (Test-Path -LiteralPath $PGEXE)) { $PGEXE = '' }
try {
  [void](New-Item -ItemType Directory -Force -Path $dir)
  $booksDir = Join-Path $dir 'livros'
  [void](New-Item -ItemType Directory -Force -Path $booksDir)
  $dataFile = Join-Path $dir 'dados.json'
  $bakFile = Join-Path $dir 'dados.anterior.json'
  [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
  $utf8 = New-Object System.Text.UTF8Encoding($false)
  $cfgFile = Join-Path $dir 'config.json'
  function Get-Cfg {
    $c = @{ apiKey = ''; googleClientId = ''; port = 0; gRefresh = ''; gEmail = ''; gName = ''; gPic = '' }
    if (Test-Path -LiteralPath $cfgFile) {
      try {
        $j = [IO.File]::ReadAllText($cfgFile, [Text.Encoding]::UTF8) | ConvertFrom-Json
        if ($j.apiKey) { $c.apiKey = [string]$j.apiKey }
        if ($j.googleClientId) { $c.googleClientId = [string]$j.googleClientId }
        if ($j.port) { $c.port = [int]$j.port }
        foreach ($k in @('gRefresh', 'gEmail', 'gName', 'gPic')) { if ($j.$k) { $c[$k] = [string]$j.$k } }
      } catch { }
    }
    return $c
  }
  function Save-Cfg($c) {
    [IO.File]::WriteAllText($cfgFile, (ConvertTo-Json -Compress -InputObject $c), $utf8)
  }
  function Read-Body($req) {
    $sr = New-Object IO.StreamReader($req.InputStream, [Text.Encoding]::UTF8)
    $b = $sr.ReadToEnd()
    $sr.Close()
    return $b
  }

  # ---- icone do aplicativo (desenhado por codigo) ----
  function New-Logo([int]$s) {
    $bmp = New-Object System.Drawing.Bitmap($s, $s)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.Clear([System.Drawing.Color]::Transparent)
    $r = [int]($s * 0.22)
    $d = $r * 2
    $gp = New-Object System.Drawing.Drawing2D.GraphicsPath
    $gp.AddArc(0, 0, $d, $d, 180, 90)
    $gp.AddArc($s - $d - 1, 0, $d, $d, 270, 90)
    $gp.AddArc($s - $d - 1, $s - $d - 1, $d, $d, 0, 90)
    $gp.AddArc(0, $s - $d - 1, $d, $d, 90, 90)
    $gp.CloseFigure()
    $rect = New-Object System.Drawing.Rectangle(0, 0, $s, $s)
    $br = New-Object System.Drawing.Drawing2D.LinearGradientBrush($rect, [System.Drawing.Color]::FromArgb(255, 224, 138, 92), [System.Drawing.Color]::FromArgb(255, 160, 64, 30), 55.0)
    $g.FillPath($br, $gp)
    $P = { param($x, $y) New-Object System.Drawing.PointF([single]($x * $s), [single]($y * $s)) }
    $left = [System.Drawing.PointF[]]@((& $P 0.16 0.34), (& $P 0.48 0.43), (& $P 0.48 0.80), (& $P 0.16 0.71))
    $right = [System.Drawing.PointF[]]@((& $P 0.52 0.43), (& $P 0.84 0.34), (& $P 0.84 0.71), (& $P 0.52 0.80))
    $w1 = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 255, 252, 246))
    $w2 = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 246, 232, 212))
    $g.FillPolygon($w1, $left)
    $g.FillPolygon($w2, $right)
    if ($s -ge 48) {
      $pen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(150, 180, 83, 42), [single]($s * 0.018))
      $g.DrawLine($pen, (& $P 0.22 0.50), (& $P 0.43 0.55))
      $g.DrawLine($pen, (& $P 0.22 0.58), (& $P 0.43 0.63))
      $g.DrawLine($pen, (& $P 0.57 0.55), (& $P 0.78 0.50))
      $g.DrawLine($pen, (& $P 0.57 0.63), (& $P 0.78 0.58))
      $pen.Dispose()
    }
    $g.Dispose(); $br.Dispose(); $w1.Dispose(); $w2.Dispose(); $gp.Dispose()
    return $bmp
  }
  function Save-Ico([string]$file) {
    $sizes = @(16, 24, 32, 48, 64, 128, 256)
    $pngs = @()
    foreach ($z in $sizes) {
      $b = New-Logo $z
      $ms = New-Object IO.MemoryStream
      $b.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png)
      $pngs += , ($ms.ToArray())
      $b.Dispose()
    }
    $fs = New-Object IO.MemoryStream
    $bw = New-Object IO.BinaryWriter($fs)
    $bw.Write([uint16]0); $bw.Write([uint16]1); $bw.Write([uint16]$sizes.Count)
    $off = 6 + 16 * $sizes.Count
    for ($i = 0; $i -lt $sizes.Count; $i++) {
      $z = $sizes[$i]
      $wb = $z
      if ($z -ge 256) { $wb = 0 }
      $len = $pngs[$i].Length
      $bw.Write([byte]$wb); $bw.Write([byte]$wb); $bw.Write([byte]0); $bw.Write([byte]0)
      $bw.Write([uint16]1); $bw.Write([uint16]32); $bw.Write([uint32]$len); $bw.Write([uint32]$off)
      $off += $len
    }
    foreach ($p in $pngs) { $bw.Write([byte[]]$p) }
    $bw.Flush()
    [IO.File]::WriteAllBytes($file, $fs.ToArray())
  }

  # ---- arquivos do icone, launcher oculto e atalhos (sem janela preta) ----
  $icoFile = Join-Path $dir 'paginas.ico'
  $pngFile = Join-Path $dir 'icone.png'
  $flag = Join-Path $dir 'atalho.ok'
  $flagTxt = ''
  try { if (Test-Path -LiteralPath $flag) { $flagTxt = [IO.File]::ReadAllText($flag).Trim() } } catch { }
  $marca = $APP_VERSAO
  if ($PGEXE) { $marca = $APP_VERSAO + '|exe' }
  $versaoNova = $flagTxt -ne $marca   # primeira vez, versao nova ou troca de .bat para .exe: refaz o icone e os atalhos
  try {
    if ($versaoNova -or -not (Test-Path -LiteralPath $icoFile)) { Save-Ico $icoFile }
    if (-not (Test-Path -LiteralPath $pngFile)) { $lb = New-Logo 128; $lb.Save($pngFile, [System.Drawing.Imaging.ImageFormat]::Png); $lb.Dispose() }
  } catch { }
  try {
    $appBat = Join-Path $dir 'Paginas.bat'
    $copiar = $env:PAGINAS_SELF -ne $appBat
    if ($copiar -and (Test-Path -LiteralPath $appBat)) {
      # nao troca uma versao mais nova (atualizada pelo programa) por um arquivo antigo baixado antes
      try {
        $vm = [regex]::Match([IO.File]::ReadAllText($appBat), '(?m)^\$APP_VERSAO = .([0-9.]+).')
        if ($vm.Success -and ([version]($vm.Groups[1].Value + '.0') -gt [version]($APP_VERSAO + '.0'))) { $copiar = $false }
      } catch { }
    }
    if ($copiar) { Copy-Item -LiteralPath $env:PAGINAS_SELF -Destination $appBat -Force }
    $psCmd = @'
$f=[IO.File]::ReadAllText($env:PAGINAS_SELF,[Text.Encoding]::UTF8).Replace([string][char]13,''); $a='#PS_'+'START'+[string][char]10; $b=[string][char]10+'::HTML_'+'START'; $i=$f.IndexOf($a)+$a.Length; $j=$f.IndexOf($b); & ([scriptblock]::Create($f.Substring($i,$j-$i)))
'@
    $vb = 'Set sh = CreateObject("WScript.Shell")' + "`r`n" + 'sh.Environment("Process")("PAGINAS_SELF") = "' + $appBat + '"' + "`r`n" + 'sh.Run "powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -Command ""' + $psCmd.Trim() + '""", 0, False' + "`r`n"
    $vbsFile = Join-Path $dir 'abrir.vbs'
    if ($PGEXE) { if (Test-Path -LiteralPath $vbsFile) { Remove-Item -LiteralPath $vbsFile -Force } }
    else { [IO.File]::WriteAllText($vbsFile, $vb, [Text.Encoding]::Unicode) }
    if ($versaoNova) {
      $wsh = New-Object -ComObject WScript.Shell
      $desk = [Environment]::GetFolderPath('Desktop')
      foreach ($folder in @($desk, [Environment]::GetFolderPath('Programs'))) {
        if ($folder -and (Test-Path -LiteralPath $folder)) {
          $lnkPath = Join-Path $folder 'Páginas.lnk'
          # na Area de Trabalho: cria na primeira vez; depois so atualiza o atalho que ainda existe (respeita quem apagou)
          if ($folder -eq $desk -and $flagTxt -and -not (Test-Path -LiteralPath $lnkPath)) { continue }
          $lnk = $wsh.CreateShortcut($lnkPath)
          if ($PGEXE) {
            $lnk.TargetPath = $PGEXE
            $lnk.Arguments = ''
            $lnk.IconLocation = $PGEXE + ',0'
          } else {
            $lnk.TargetPath = Join-Path $env:WINDIR 'System32\wscript.exe'
            $lnk.Arguments = '"' + $vbsFile + '"'
            $lnk.IconLocation = $icoFile + ',0'
          }
          $lnk.WorkingDirectory = $dir
          $lnk.Description = 'Páginas: hábito de leitura e biblioteca virtual'
          $lnk.Save()
        }
      }
      [IO.File]::WriteAllText($flag, $marca, $utf8)
      # pede ao Windows para redesenhar os icones (sem isso, as vezes fica o icone antigo em cache)
      try { $ie = Join-Path $env:WINDIR 'System32\ie4uinit.exe'; if (Test-Path -LiteralPath $ie) { [void](Start-Process -FilePath $ie -ArgumentList '-show' -WindowStyle Hidden) } } catch { }
    }
  } catch { }

  # ---- HTML do programa (embutido no final deste arquivo .bat) ----
  $all = [IO.File]::ReadAllText($env:PAGINAS_SELF, [Text.Encoding]::UTF8).Replace([string][char]13, '')
  $mark = '::HTML_' + 'START' + [string][char]10
  $hi = $all.IndexOf($mark)
  if ($hi -lt 0) { throw 'Arquivo do programa incompleto (HTML nao encontrado).' }
  $token = [guid]::NewGuid().ToString('N')
  $html = $all.Substring($hi + $mark.Length).Replace('__TOKEN__', $token).Replace('__VERSAO__', $APP_VERSAO).Replace('__REPO__', $(if ($env:PAGINAS_TESTE) { '' } else { $ATUALIZA_REPO })).Replace('__PLAT__', 'windows').Replace('__SOCIAL__', $SOCIAL_URL)

  # ---- servidor local (somente neste computador) ----
  $fixedPort = 0
  try { $fixedPort = [int](Get-Cfg).port } catch { }
  $listener = $null
  $port = 0
  foreach ($try in 1..40) {
    $p = Get-Random -Minimum 49200 -Maximum 65000
    if ($try -eq 1 -and $fixedPort -ge 1024 -and $fixedPort -le 65535) { $p = $fixedPort }
    elseif ($try -le 2) { $p = 47631 + $try - 1 }
    $l = New-Object System.Net.HttpListener
    $l.Prefixes.Add('http://127.0.0.1:' + $p + '/')
    try { $l.Start(); $listener = $l; $port = $p; break } catch { $l.Close() }
  }
  if ($null -eq $listener) { throw 'Nao foi possivel abrir uma porta local.' }

  $S = @{ lastPing = Get-Date; everPinged = $false; byeAt = $null; dirty = $false; restart = $null; gAccess = ''; gExp = (Get-Date) }
  $OA = @{}
  # ---- pedidos as bibliotecas em paralelo ----
  # O laco principal atende um pedido por vez. Se uma biblioteca demorasse, travava tudo (capas, outras buscas, salvar).
  # Agora cada busca externa roda numa "faixa" propria, com tempo limite, e o laco continua livre.
  $cache = [hashtable]::Synchronized(@{})
  $poolRede = [RunspaceFactory]::CreateRunspacePool(1, 8)
  $poolRede.Open()
  $tarefasRede = New-Object System.Collections.ArrayList
  $REDE = {
    param($ctx, [string]$u, $cache, [double]$validade)
    $r = $ctx.Response
    try {
      $hit = $cache[$u]
      if ($hit -and ((Get-Date) - $hit.t).TotalMinutes -lt $validade) { $bytes = $hit.b }
      else {
        $req = [Net.HttpWebRequest]::Create($u)
        $req.Timeout = 20000
        $req.ReadWriteTimeout = 20000
        $req.UserAgent = 'Paginas/1.0 (leitor pessoal de livros)'
        $req.AutomaticDecompression = [Net.DecompressionMethods]::GZip -bor [Net.DecompressionMethods]::Deflate
        $resp = $req.GetResponse()
        try { $ms = New-Object IO.MemoryStream; $resp.GetResponseStream().CopyTo($ms); $bytes = $ms.ToArray() } finally { $resp.Close() }
        $cache[$u] = @{ t = Get-Date; b = $bytes }
      }
      $code = 200
    } catch {
      $m = [string]$_.Exception.Message
      if ($_.Exception.InnerException) { $m = [string]$_.Exception.InnerException.Message }
      if ($m -match 'tempo limite|timed out|timeout') { $m = 'A biblioteca demorou demais para responder.' }
      elseif ($m -match 'resolver|resolve|conectar|connect|rede|network') { $m = 'Sem conexão com a biblioteca (verifique a internet).' }
      $bytes = [Text.Encoding]::UTF8.GetBytes('{"error":' + (ConvertTo-Json -InputObject $m) + '}')
      $code = 502
    }
    try {
      $r.StatusCode = $code
      $r.ContentType = 'application/json; charset=utf-8'
      $r.Headers.Add('Cache-Control', 'no-store')
      $r.ContentLength64 = $bytes.Length
      $r.OutputStream.Write($bytes, 0, $bytes.Length)
      $r.OutputStream.Close()
    } catch { }
  }
  function Send-Rede($ctx, [string]$u, [double]$validade) {
    $hit = $cache[$u]
    if ($hit -and ((Get-Date) - $hit.t).TotalMinutes -lt $validade) { Send-Bytes $ctx 200 'application/json; charset=utf-8' $hit.b; return }
    $p = [PowerShell]::Create()
    $p.RunspacePool = $poolRede
    [void]$p.AddScript($REDE).AddArgument($ctx).AddArgument($u).AddArgument($cache).AddArgument($validade)
    [void]$tarefasRede.Add(@{ p = $p; h = $p.BeginInvoke() })
  }
  function Limpa-Rede {
    for ($i = $tarefasRede.Count - 1; $i -ge 0; $i--) {
      $t = $tarefasRede[$i]
      if ($t.h.IsCompleted) { try { [void]$t.p.EndInvoke($t.h) } catch { }; $t.p.Dispose(); $tarefasRede.RemoveAt($i) }
    }
  }
  $allowedParams = @('search', 'languages', 'topic', 'page', 'sort', 'ids')

  function Send-Bytes($ctx, [int]$code, [string]$type, [byte[]]$bytes) {
    try {
      $r = $ctx.Response
      $r.StatusCode = $code
      $r.ContentType = $type
      $r.Headers.Add('Cache-Control', 'no-store')
      $r.ContentLength64 = $bytes.Length
      if ($bytes.Length -gt 0) { $r.OutputStream.Write($bytes, 0, $bytes.Length) }
      $r.OutputStream.Close()
    } catch { }
  }
  function Send-Text($ctx, [int]$code, [string]$type, [string]$text) {
    Send-Bytes $ctx $code $type ([Text.Encoding]::UTF8.GetBytes($text))
  }
  function Send-Json($ctx, [int]$code, [string]$json) {
    Send-Text $ctx $code 'application/json; charset=utf-8' $json
  }
  function Get-Remote([string]$url) {
    $req = [Net.HttpWebRequest]::Create($url)
    $req.Timeout = 30000
    $req.ReadWriteTimeout = 30000
    $req.UserAgent = 'Paginas/1.0 (leitor pessoal de livros)'
    $req.AutomaticDecompression = [Net.DecompressionMethods]::GZip -bor [Net.DecompressionMethods]::Deflate
    $resp = $req.GetResponse()
    try {
      $ms = New-Object IO.MemoryStream
      $resp.GetResponseStream().CopyTo($ms)
      return , $ms.ToArray()
    } finally { $resp.Close() }
  }

  # ---- pedidos HTTP com corpo e cabecalhos (IA, Google) ----
  function Invoke-Http([string]$method, [string]$url, [string]$ctype, [byte[]]$body, $headers) {
    $rq = [Net.HttpWebRequest]::Create($url)
    $rq.Method = $method
    $rq.Timeout = 90000
    $rq.ReadWriteTimeout = 90000
    $rq.UserAgent = 'Paginas/' + $APP_VERSAO
    if ($headers) { foreach ($k in $headers.Keys) { if ([string]$headers[$k]) { $rq.Headers.Add($k, [string]$headers[$k]) } } }
    if ($null -ne $body) {
      $rq.ContentType = $ctype
      $rq.ContentLength = $body.Length
      $os = $rq.GetRequestStream()
      $os.Write($body, 0, $body.Length)
      $os.Close()
    }
    try { $resp = $rq.GetResponse() }
    catch [Net.WebException] { $resp = $_.Exception.Response; if (-not $resp) { throw } }
    try {
      $ms = New-Object IO.MemoryStream
      $resp.GetResponseStream().CopyTo($ms)
      return @{ code = [int]$resp.StatusCode; text = [Text.Encoding]::UTF8.GetString($ms.ToArray()) }
    } finally { $resp.Close() }
  }
  function Form-Bytes($h) {
    $p = foreach ($k in $h.Keys) { [Uri]::EscapeDataString($k) + '=' + [Uri]::EscapeDataString([string]$h[$k]) }
    return , ([Text.Encoding]::UTF8.GetBytes(($p -join '&')))
  }
  function Json-Bytes($o) { return , ([Text.Encoding]::UTF8.GetBytes((ConvertTo-Json -Compress -Depth 8 -InputObject $o))) }
  function B64Url([byte[]]$b) { return [Convert]::ToBase64String($b).TrimEnd('=').Replace('+', '-').Replace('/', '_') }
  function New-Rand([int]$n) {
    $b = New-Object byte[] $n
    $rng = [Security.Cryptography.RandomNumberGenerator]::Create()
    $rng.GetBytes($b)
    $rng.Dispose()
    return (B64Url $b)
  }

  # ---- notificacao de reflexao (roda sozinha pela tarefa agendada do Windows) ----
  $NOTIF_PS1 = @'
$ErrorActionPreference = 'Stop'
try {
  $d = Split-Path -Parent $MyInvocation.MyCommand.Path
  $f = [IO.File]::ReadAllText((Join-Path $d 'Paginas.bat'), [Text.Encoding]::UTF8)
  $m = [regex]::Match($f, '<script type="application/json" id="refle[x]oes">([\s\S]*?)</script>')
  $l = @($m.Groups[1].Value | ConvertFrom-Json)
  $r = $l[(Get-Random -Maximum $l.Count)]
  $t = [Security.SecurityElement]::Escape([string]$r.t)
  $a = ''
  if ($r.a) { $a = '<text placement="attribution">' + [Security.SecurityElement]::Escape('— ' + [string]$r.a) + '</text>' }
  $ico = (Join-Path $d 'icone.png') -replace '\\', '/'
  [void][Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime]
  [void][Windows.Data.Xml.Dom.XmlDocument, Windows.Data.Xml.Dom.XmlDocument, ContentType = WindowsRuntime]
  $x = New-Object Windows.Data.Xml.Dom.XmlDocument
  $x.LoadXml('<toast><visual><binding template="ToastGeneric"><image placement="appLogoOverride" hint-crop="circle" src="file:///' + $ico + '"/><text>Reflexão do Páginas 💭</text><text>' + $t + '</text>' + $a + '</binding></visual></toast>')
  $app = '{1AC14E77-02E7-4E5D-B744-2EB1AE5198B7}\WindowsPowerShell\v1.0\powershell.exe'
  [Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier($app).Show((New-Object Windows.UI.Notifications.ToastNotification $x))
} catch {
  [IO.File]::AppendAllText((Join-Path $env:LOCALAPPDATA 'Paginas\erro.log'), ((Get-Date).ToString('s') + ' notificacao: ' + $_.Exception.Message + "`r`n"))
}
'@

  # ---- lembrete de leitura (tarefa agendada; so avisa se a pessoa ainda nao leu no dia) ----
  $LEMB_PS1 = @'
$ErrorActionPreference = 'Stop'
try {
  $d = Split-Path -Parent $MyInvocation.MyCommand.Path
  $forcar = $env:PAGINAS_LEMB_TESTE -eq '1'
  $i = $null
  $arq = Join-Path $d 'dados.json'
  if (Test-Path -LiteralPath $arq) { try { $i = ([IO.File]::ReadAllText($arq, [Text.Encoding]::UTF8) | ConvertFrom-Json).lembInfo } catch { } }
  $hoje = (Get-Date).ToString('yyyy-MM-dd')
  $ontem = (Get-Date).AddDays(-1).ToString('yyyy-MM-dd')
  $feito = ''; if ($i) { $feito = [string]$i.feito }
  if (-not $forcar -and $feito -eq $hoje) { return }
  $seq = 0; if ($i -and $i.seq) { $seq = [int]$i.seq }
  $meta = '15'; if ($i -and $i.meta) { $meta = [string]$i.meta }
  $un = 'minutos'; if ($i -and $i.un) { $un = [string]$i.un }
  if ($seq -gt 0 -and $feito -eq $ontem) {
    $dias = ' dias'; if ($seq -eq 1) { $dias = ' dia' }
    $tit = 'Sua sequência de ' + $seq + $dias + ' está esperando ' + [char]::ConvertFromUtf32(0x1F525)
    $txt = 'Leia ' + $meta + ' ' + $un + ' hoje para não perder o fogo.'
  } else {
    $tit = 'Hora de ler ' + [char]::ConvertFromUtf32(0x1F4D6)
    $txt = 'Que tal ' + $meta + ' ' + $un + ' de leitura agora? Um pouquinho por dia vira hábito.'
  }
  if ($i -and $i.livro) { $txt += ' Continue ' + [char]0x201C + [string]$i.livro + [char]0x201D + '.' }
  $ico = (Join-Path $d 'icone.png') -replace '\\', '/'
  [void][Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime]
  [void][Windows.Data.Xml.Dom.XmlDocument, Windows.Data.Xml.Dom.XmlDocument, ContentType = WindowsRuntime]
  $x = New-Object Windows.Data.Xml.Dom.XmlDocument
  $x.LoadXml('<toast><visual><binding template="ToastGeneric"><image placement="appLogoOverride" hint-crop="circle" src="file:///' + $ico + '"/><text>' + [Security.SecurityElement]::Escape($tit) + '</text><text>' + [Security.SecurityElement]::Escape($txt) + '</text></binding></visual></toast>')
  $app = '{1AC14E77-02E7-4E5D-B744-2EB1AE5198B7}\WindowsPowerShell\v1.0\powershell.exe'
  [Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier($app).Show((New-Object Windows.UI.Notifications.ToastNotification $x))
} catch {
  [IO.File]::AppendAllText((Join-Path $env:LOCALAPPDATA 'Paginas\erro.log'), ((Get-Date).ToString('s') + ' lembrete: ' + $_.Exception.Message + "`r`n"))
}
'@

  # ---- conta Google (fluxo de "app para computador" com PKCE, igual ao Investe.AI) e copia dos dados no Google Drive ----
  $G_AUTH = 'https://accounts.google.com/o/oauth2/v2/auth'
  $G_TOKEN = 'https://oauth2.googleapis.com/token'
  $G_ESCOPO = 'openid email profile https://www.googleapis.com/auth/drive.appdata'
  $DRIVE_ARQ = 'paginas_dados.json'
  function Get-GAccess {
    $c = Get-Cfg
    if (-not $c.gRefresh) { throw 'Entre com sua conta Google primeiro.' }
    if ($S.gAccess -and $S.gExp -gt (Get-Date).AddSeconds(60)) { return $S.gAccess }
    $r = Invoke-Http 'POST' $G_TOKEN 'application/x-www-form-urlencoded' (Form-Bytes @{ client_id = $G_CLIENT_ID; client_secret = $G_CLIENT_SECRET; refresh_token = $c.gRefresh; grant_type = 'refresh_token' }) $null
    $j = $null
    try { $j = $r.text | ConvertFrom-Json } catch { }
    if (-not $j -or -not $j.access_token) {
      if ($j -and $j.error -eq 'invalid_grant') {
        foreach ($k in @('gRefresh', 'gEmail', 'gName', 'gPic')) { $c[$k] = '' }
        Save-Cfg $c
        throw 'Sua sessão do Google expirou. Entre de novo em Ajustes.'
      }
      throw ('O Google não liberou o acesso agora (erro ' + $r.code + ').')
    }
    $S.gAccess = [string]$j.access_token
    $S.gExp = (Get-Date).AddSeconds([int]$j.expires_in)
    return $S.gAccess
  }
  function Find-DriveFile([string]$at) {
    $q = [Uri]::EscapeDataString("name='" + $DRIVE_ARQ + "'")
    $r = Invoke-Http 'GET' ('https://www.googleapis.com/drive/v3/files?spaces=appDataFolder&fields=files(id,modifiedTime)&q=' + $q) $null $null @{ Authorization = 'Bearer ' + $at }
    if ($r.code -ne 200) { throw ('Google Drive: erro ' + $r.code + ' ao procurar seus dados.') }
    $f = @(($r.text | ConvertFrom-Json).files) | Where-Object { $_ } | Select-Object -First 1
    if ($f) { return [string]$f.id }
    return ''
  }
  function Push-Drive {
    if (-not (Test-Path -LiteralPath $dataFile)) { return }
    $at = Get-GAccess
    $bytes = [IO.File]::ReadAllBytes($dataFile)
    $id = Find-DriveFile $at
    $h = @{ Authorization = 'Bearer ' + $at }
    if ($id) {
      $r = Invoke-Http 'PATCH' ('https://www.googleapis.com/upload/drive/v3/files/' + $id + '?uploadType=media') 'application/json' $bytes $h
    } else {
      $bd = 'pgn' + [guid]::NewGuid().ToString('N')
      $meta = '{"name":"' + $DRIVE_ARQ + '","parents":["appDataFolder"]}'
      $pre = [Text.Encoding]::UTF8.GetBytes('--' + $bd + "`r`nContent-Type: application/json; charset=UTF-8`r`n`r`n" + $meta + "`r`n--" + $bd + "`r`nContent-Type: application/json`r`n`r`n")
      $pos = [Text.Encoding]::UTF8.GetBytes("`r`n--" + $bd + "--`r`n")
      $buf = New-Object byte[] ($pre.Length + $bytes.Length + $pos.Length)
      [Array]::Copy($pre, 0, $buf, 0, $pre.Length)
      [Array]::Copy($bytes, 0, $buf, $pre.Length, $bytes.Length)
      [Array]::Copy($pos, 0, $buf, $pre.Length + $bytes.Length, $pos.Length)
      $r = Invoke-Http 'POST' 'https://www.googleapis.com/upload/drive/v3/files?uploadType=multipart' ('multipart/related; boundary=' + $bd) $buf $h
    }
    if ($r.code -ne 200) { throw ('Google Drive: erro ' + $r.code + ' ao guardar seus dados.') }
    $S.dirty = $false
  }
  function Pull-Drive {
    $at = Get-GAccess
    $id = Find-DriveFile $at
    if (-not $id) { return $null }
    $r = Invoke-Http 'GET' ('https://www.googleapis.com/drive/v3/files/' + $id + '?alt=media') $null $null @{ Authorization = 'Bearer ' + $at }
    if ($r.code -ne 200) { throw ('Google Drive: erro ' + $r.code + ' ao trazer seus dados.') }
    return $r.text
  }
  function Google-Page([string]$msg, [bool]$ok) {
    $cor = '#2f7d4f'
    $tit = 'Pronto'
    if (-not $ok) { $cor = '#b4532a'; $tit = 'Não deu certo' }
    $m = [Net.WebUtility]::HtmlEncode($msg)
    return '<!doctype html><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Páginas</title><body style="font-family:system-ui,sans-serif;background:#f6f1e7;color:#2b2118;display:grid;place-items:center;height:100vh;margin:0"><div style="text-align:center;max-width:440px;padding:24px"><div style="font-size:40px;font-weight:800;color:' + $cor + '">' + $tit + '</div><p style="font-size:18px">' + $m + '</p></div></body>'
  }
  function Google-Callback($q) {
    $st = $null
    $sk = [string]$q['state']
    if ($sk -and $OA.ContainsKey($sk)) { $st = $OA[$sk]; $OA.Remove($sk) }
    if (-not $st -or ((Get-Date) - $st.t).TotalMinutes -gt 15) { return (Google-Page 'A sessão de login expirou. Volte ao Páginas e tente de novo.' $false) }
    if ($q['error']) { return (Google-Page 'Login cancelado ou recusado pelo Google.' $false) }
    $r = Invoke-Http 'POST' $G_TOKEN 'application/x-www-form-urlencoded' (Form-Bytes @{ code = [string]$q['code']; client_id = $G_CLIENT_ID; client_secret = $G_CLIENT_SECRET; redirect_uri = $st.redir; grant_type = 'authorization_code'; code_verifier = $st.v }) $null
    $j = $null
    try { $j = $r.text | ConvertFrom-Json } catch { }
    if (-not $j -or -not $j.access_token) {
      $e = 'erro desconhecido'
      if ($j -and $j.error_description) { $e = [string]$j.error_description } elseif ($j -and $j.error) { $e = [string]$j.error }
      return (Google-Page ('O Google recusou o login: ' + $e) $false)
    }
    $u = (Invoke-Http 'GET' 'https://openidconnect.googleapis.com/v1/userinfo' $null $null @{ Authorization = 'Bearer ' + [string]$j.access_token }).text | ConvertFrom-Json
    $c = Get-Cfg
    if ($j.refresh_token) { $c.gRefresh = [string]$j.refresh_token }
    if (-not $c.gRefresh) { return (Google-Page 'O Google não deu acesso permanente. Tente entrar de novo.' $false) }
    $c.gEmail = [string]$u.email
    $c.gName = [string]$u.name
    $c.gPic = [string]$u.picture
    Save-Cfg $c
    $S.gAccess = [string]$j.access_token
    $S.gExp = (Get-Date).AddSeconds([int]$j.expires_in)
    return (Google-Page 'Conta Google conectada! Pode fechar esta aba e voltar ao Páginas.' $true)
  }
  function Google-Status {
    $c = Get-Cfg
    return (ConvertTo-Json -Compress -InputObject @{ available = [bool]($G_CLIENT_ID -and $G_CLIENT_SECRET); connected = [bool]$c.gRefresh; email = $c.gEmail; name = $c.gName; picture = $c.gPic })
  }

  function Handle-Request($ctx) {
    $req = $ctx.Request
    $path = $req.Url.AbsolutePath
    if ($req.UserHostName -ne ('127.0.0.1:' + $port)) { Send-Text $ctx 403 'text/plain' 'proibido'; return }
    if ($path -eq '/') { Send-Text $ctx 200 'text/html; charset=utf-8' $html; return }
    $q = $req.QueryString
    if ($path -eq '/oauth/google/callback') {
      $pg = ''
      try { $pg = Google-Callback $q } catch { $pg = Google-Page ('Falha ao falar com o Google: ' + $_.Exception.Message) $false }
      Send-Text $ctx 200 'text/html; charset=utf-8' $pg
      return
    }
    if ($q['t'] -ne $token) { Send-Json $ctx 403 '{"error":"acesso negado"}'; return }

    if ($path -eq '/api/ping') {
      $S.lastPing = Get-Date; $S.everPinged = $true
      Send-Json $ctx 200 '{"ok":true}'
    }
    elseif ($path -eq '/api/bye') {
      $S.byeAt = Get-Date
      Send-Json $ctx 200 '{"ok":true}'
    }
    elseif ($path -eq '/api/load') {
      if (Test-Path -LiteralPath $dataFile) { Send-Text $ctx 200 'application/json; charset=utf-8' ([IO.File]::ReadAllText($dataFile, [Text.Encoding]::UTF8)) }
      else { Send-Json $ctx 200 '{}' }
    }
    elseif ($path -eq '/api/save' -and $req.HttpMethod -eq 'POST') {
      $sr = New-Object IO.StreamReader($req.InputStream, [Text.Encoding]::UTF8)
      $body = $sr.ReadToEnd()
      $sr.Close()
      if ($body.Length -lt 2 -or $body.Length -gt 30000000 -or $body[0] -ne '{') { Send-Json $ctx 400 '{"error":"dados invalidos"}'; return }
      $tmp = $dataFile + '.tmp'
      [IO.File]::WriteAllText($tmp, $body, $utf8)
      if (Test-Path -LiteralPath $dataFile) { Copy-Item -LiteralPath $dataFile -Destination $bakFile -Force }
      Move-Item -LiteralPath $tmp -Destination $dataFile -Force
      $S.dirty = $true
      Send-Json $ctx 200 '{"ok":true}'
    }
    elseif ($path -eq '/api/google/status') { Send-Json $ctx 200 (Google-Status) }
    elseif ($path -eq '/api/google/token') {
      # acesso do Google para entrar na Comunidade (o servidor social confirma a conta com o proprio Google)
      Send-Json $ctx 200 (ConvertTo-Json -Compress -InputObject @{ token = (Get-GAccess) })
    }
    elseif ($path -eq '/api/notif' -and $req.HttpMethod -eq 'POST') {
      $in = (Read-Body $req) | ConvertFrom-Json
      $nomeTarefa = 'Paginas - Reflexoes'
      $ps1 = Join-Path $dir 'notificar.ps1'
      $vbsN = Join-Path $dir 'notificar.vbs'
      [IO.File]::WriteAllText($ps1, $NOTIF_PS1, (New-Object System.Text.UTF8Encoding($true)))
      if ($PGEXE) { if (Test-Path -LiteralPath $vbsN) { Remove-Item -LiteralPath $vbsN -Force } }
      else {
        $vbsTxt = 'CreateObject("WScript.Shell").Run "powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File ""' + $ps1 + '""", 0, False' + "`r`n"
        [IO.File]::WriteAllText($vbsN, $vbsTxt, [Text.Encoding]::Unicode)
      }
      try { Unregister-ScheduledTask -TaskName $nomeTarefa -Confirm:$false -ErrorAction SilentlyContinue } catch { }
      if ($in.on) {
        $gat = @()
        foreach ($h in @($in.horas)) { if ([string]$h -match '^\d{1,2}:\d{2}$') { $gat += New-ScheduledTaskTrigger -Daily -At ([datetime]::ParseExact([string]$h, 'H:mm', $null)) } }
        if (-not $gat.Count) { $gat += New-ScheduledTaskTrigger -Daily -At ([datetime]::ParseExact('09:00', 'H:mm', $null)) }
        if ($PGEXE) { $acao = New-ScheduledTaskAction -Execute $PGEXE -Argument '--reflexao' }
        else { $acao = New-ScheduledTaskAction -Execute (Join-Path $env:WINDIR 'System32\wscript.exe') -Argument ('"' + $vbsN + '"') }
        $cfgT = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Minutes 5)
        [void](Register-ScheduledTask -TaskName $nomeTarefa -Action $acao -Trigger $gat -Settings $cfgT -Description 'Reflexoes do Paginas' -Force)
      }
      Send-Json $ctx 200 '{"ok":true}'
    }
    elseif ($path -eq '/api/lembrete' -and $req.HttpMethod -eq 'POST') {
      $in = (Read-Body $req) | ConvertFrom-Json
      $nomeTarefa = 'Paginas - Lembrete de leitura'
      $ps1 = Join-Path $dir 'lembrete.ps1'
      $vbsL = Join-Path $dir 'lembrete.vbs'
      [IO.File]::WriteAllText($ps1, $LEMB_PS1, (New-Object System.Text.UTF8Encoding($true)))
      if ($PGEXE) { if (Test-Path -LiteralPath $vbsL) { Remove-Item -LiteralPath $vbsL -Force } }
      else {
        $vbsTxt = 'CreateObject("WScript.Shell").Run "powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File ""' + $ps1 + '""", 0, False' + "`r`n"
        [IO.File]::WriteAllText($vbsL, $vbsTxt, [Text.Encoding]::Unicode)
      }
      try { Unregister-ScheduledTask -TaskName $nomeTarefa -Confirm:$false -ErrorAction SilentlyContinue } catch { }
      if ($in.on -and ([string]$in.hora -match '^\d{1,2}:\d{2}$')) {
        $gat = New-ScheduledTaskTrigger -Daily -At ([datetime]::ParseExact([string]$in.hora, 'H:mm', $null))
        if ($PGEXE) { $acao = New-ScheduledTaskAction -Execute $PGEXE -Argument '--lembrete' }
        else { $acao = New-ScheduledTaskAction -Execute (Join-Path $env:WINDIR 'System32\wscript.exe') -Argument ('"' + $vbsL + '"') }
        $cfgT = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Minutes 5)
        [void](Register-ScheduledTask -TaskName $nomeTarefa -Action $acao -Trigger $gat -Settings $cfgT -Description 'Lembrete de leitura do Paginas' -Force)
      }
      Send-Json $ctx 200 '{"ok":true}'
    }
    elseif ($path -eq '/api/notif/teste' -and $req.HttpMethod -eq 'POST') {
      $ps1 = Join-Path $dir 'notificar.ps1'
      [IO.File]::WriteAllText($ps1, $NOTIF_PS1, (New-Object System.Text.UTF8Encoding($true)))
      if ($PGEXE) { [void](Start-Process -FilePath $PGEXE -ArgumentList '--reflexao') }
      else { [void](Start-Process powershell.exe -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', ('"' + $ps1 + '"') -WindowStyle Hidden) }
      Send-Json $ctx 200 '{"ok":true}'
    }
    elseif ($path -eq '/api/google/start') {
      if (-not ($G_CLIENT_ID -and $G_CLIENT_SECRET)) { Send-Json $ctx 400 '{"error":"O login com Google não está ativado nesta cópia do programa."}'; return }
      foreach ($k in @($OA.Keys)) { if (((Get-Date) - $OA[$k].t).TotalMinutes -gt 15) { $OA.Remove($k) } }
      $sk = New-Rand 24
      $ver = New-Rand 48
      $sha = [Security.Cryptography.SHA256]::Create()
      $chal = B64Url ($sha.ComputeHash([Text.Encoding]::ASCII.GetBytes($ver)))
      $sha.Dispose()
      $redir = 'http://127.0.0.1:' + $port + '/oauth/google/callback'
      $OA[$sk] = @{ v = $ver; t = Get-Date; redir = $redir }
      $prm = @{ client_id = $G_CLIENT_ID; redirect_uri = $redir; response_type = 'code'; scope = $G_ESCOPO; state = $sk; code_challenge = $chal; code_challenge_method = 'S256'; access_type = 'offline'; prompt = 'consent select_account' }
      $u = $G_AUTH + '?' + (($prm.Keys | ForEach-Object { $_ + '=' + [Uri]::EscapeDataString([string]$prm[$_]) }) -join '&')
      try { [void](Start-Process $u) } catch { }
      Send-Json $ctx 200 (ConvertTo-Json -Compress -InputObject @{ ok = $true; url = $u })
    }
    elseif ($path -eq '/api/google/logout') {
      $c = Get-Cfg
      if ($c.gRefresh) { try { [void](Invoke-Http 'POST' 'https://oauth2.googleapis.com/revoke' 'application/x-www-form-urlencoded' (Form-Bytes @{ token = $c.gRefresh }) $null) } catch { } }
      foreach ($k in @('gRefresh', 'gEmail', 'gName', 'gPic')) { $c[$k] = '' }
      Save-Cfg $c
      $S.gAccess = ''
      Send-Json $ctx 200 (Google-Status)
    }
    elseif ($path -eq '/api/google/push' -and $req.HttpMethod -eq 'POST') {
      Push-Drive
      Send-Json $ctx 200 '{"ok":true}'
    }
    elseif ($path -eq '/api/google/pull') {
      $txt = Pull-Drive
      if ($null -eq $txt) { Send-Bytes $ctx 204 'application/json' ([byte[]]@()) }
      else { Send-Text $ctx 200 'application/json; charset=utf-8' $txt }
    }
    elseif ($path -eq '/api/atualizar' -and $req.HttpMethod -eq 'POST') {
      if (-not $ATUALIZA_REPO) { Send-Json $ctx 400 '{"error":"Esta cópia não tem atualização automática."}'; return }
      $base = 'https://github.com/' + $ATUALIZA_REPO + '/releases/latest/download/'
      $nb = Get-Remote ($base + 'Paginas.bat')
      $nt = [Text.Encoding]::UTF8.GetString($nb)
      if ($nt.IndexOf('#PS_START') -lt 0 -or $nt.IndexOf('::HTML_START') -lt 0 -or $nb.Length -lt 50000) { Send-Json $ctx 502 '{"error":"O arquivo baixado veio incompleto. Tente de novo mais tarde."}'; return }
      # no aplicativo do Windows, troca tambem o proprio Paginas.exe (o Windows deixa renomear um .exe aberto)
      $exeOk = $false
      if ($PGEXE -and (Test-Path -LiteralPath $PGEXE)) {
        $novoExe = $PGEXE + '.novo'; $velhoExe = $PGEXE + '.velho'
        try {
          $ne = Get-Remote ($base + 'Paginas.exe')
          if ($ne.Length -lt 500000 -or $ne[0] -ne 0x4D -or $ne[1] -ne 0x5A) { throw 'o Paginas.exe baixado veio incompleto' }
          [IO.File]::WriteAllBytes($novoExe, $ne)
          if (Test-Path -LiteralPath $velhoExe) { try { Remove-Item -LiteralPath $velhoExe -Force } catch { $velhoExe = $PGEXE + '.velho' + (Get-Date).Ticks } }
          Move-Item -LiteralPath $PGEXE -Destination $velhoExe -Force
          try { Move-Item -LiteralPath $novoExe -Destination $PGEXE -Force; $exeOk = $true }
          catch { Move-Item -LiteralPath $velhoExe -Destination $PGEXE -Force; throw }
        } catch {
          try { if (Test-Path -LiteralPath $novoExe) { Remove-Item -LiteralPath $novoExe -Force } } catch { }
          try { [IO.File]::AppendAllText((Join-Path $dir 'erro.log'), ((Get-Date).ToString('s') + ' atualizar exe: ' + $_.Exception.Message + "`r`n")) } catch { }
        }
      }
      $dest = Join-Path $dir 'Paginas.bat'
      [IO.File]::WriteAllBytes($dest + '.novo', $nb)
      Move-Item -LiteralPath ($dest + '.novo') -Destination $dest -Force
      $S.restart = Get-Date
      Send-Json $ctx 200 ('{"ok":true,"exe":' + $(if ($exeOk) { 'true' } else { 'false' }) + '}')
    }
    elseif ($path -eq '/api/catalog') {
      $parts = @()
      foreach ($k in $allowedParams) {
        $v = $q[$k]
        if ($v) { $parts += ($k + '=' + [Uri]::EscapeDataString($v)) }
      }
      $u = 'https://gutendex.com/books/?' + ($parts -join '&')
      Send-Rede $ctx $u 20
    }
    elseif ($path -eq '/api/cover') {
      $ct = $q['title']; $ca = $q['author']
      if (-not $ct -or $ct.Length -gt 200) { Send-Json $ctx 400 '{"error":"titulo invalido"}'; return }
      $u = 'https://openlibrary.org/search.json?limit=5&fields=cover_i,title,author_name&title=' + [Uri]::EscapeDataString($ct)
      if ($ca -and $ca.Length -le 200) { $u += '&author=' + [Uri]::EscapeDataString($ca) }
      Send-Rede $ctx $u 720
    }
    elseif ($path -eq '/api/arquivo') {
      # PDFs importados pela pessoa: guardados em arquivos\ (enviados em partes de ate 8 MB)
      $id = [string]$q['id']
      if ($id -notmatch '^[A-Za-z0-9_\-]{4,60}\.(pdf|mp3|ogg|oga|m4a|aac|wav|opus|flac|webm)$') { Send-Json $ctx 400 '{"error":"arquivo invalido"}'; return }
      $arqDir = Join-Path $dir 'arquivos'
      if (-not (Test-Path -LiteralPath $arqDir)) { [void](New-Item -ItemType Directory -Path $arqDir) }
      $f = Join-Path $arqDir $id
      if ($req.HttpMethod -eq 'POST') {
        if ([string]$q['apagar'] -eq '1') {
          if (Test-Path -LiteralPath $f) { Remove-Item -LiteralPath $f -Force }
          Send-Json $ctx 200 '{"ok":true}'; return
        }
        $parte = 0; [void][int]::TryParse([string]$q['parte'], [ref]$parte)
        $modo = [IO.FileMode]::Append; if ($parte -eq 0) { $modo = [IO.FileMode]::Create }
        $fs = New-Object IO.FileStream($f, $modo, [IO.FileAccess]::Write)
        try { $req.InputStream.CopyTo($fs) } finally { $fs.Close() }
        $tam = (Get-Item -LiteralPath $f).Length
        if ($tam -gt 400MB) { Remove-Item -LiteralPath $f -Force; Send-Json $ctx 400 '{"error":"O PDF passa de 400 MB."}'; return }
        Send-Json $ctx 200 ('{"ok":true,"tam":' + $tam + '}')
        return
      }
      if (-not (Test-Path -LiteralPath $f)) { Send-Json $ctx 404 '{"error":"Este PDF nao esta neste aparelho."}'; return }
      $tipoArq = 'application/pdf'
      if ($id -notmatch '\.pdf$') { $tipoArq = 'audio/' + (($id -split '\.')[-1] -replace '^(mp3)$', 'mpeg' -replace '^(m4a)$', 'mp4' -replace '^(oga|opus)$', 'ogg') }
      Send-Bytes $ctx 200 $tipoArq ([IO.File]::ReadAllBytes($f))
    }
    elseif ($path -eq '/api/book') {
      # livros de várias bibliotecas: Gutenberg (número), Wikisource (ws:...) e Internet Archive (ia:...)
      $gid = [string]$q['gid']
      if ($gid -notmatch '^[A-Za-z0-9_.:\-]{1,120}$') { Send-Json $ctx 400 '{"error":"livro invalido"}'; return }
      $file = Join-Path $booksDir (($gid -replace '[:]', '_') + '.txt')
      if ($req.HttpMethod -eq 'POST') {
        # texto montado pelo app (Wikisource junta os capitulos)
        $body = Read-Body $req
        if ($body.Length -lt 200 -or $body.Length -gt 30000000) { Send-Json $ctx 400 '{"error":"texto invalido"}'; return }
        [IO.File]::WriteAllText($file, $body, $utf8)
        Send-Json $ctx 200 '{"ok":true}'
        return
      }
      if (-not (Test-Path -LiteralPath $file)) {
        $u = $q['u']
        if (-not $u) { Send-Json $ctx 404 '{"error":"livro ainda nao baixado"}'; return }
        $uri = $null
        if (-not [Uri]::TryCreate($u, [UriKind]::Absolute, [ref]$uri) -or ($uri.Scheme -ne 'https' -and $uri.Scheme -ne 'http') -or ($uri.Host -notmatch '(^|\.)(gutenberg\.org|archive\.org)$')) {
          Send-Json $ctx 400 '{"error":"endereco de livro nao permitido"}'; return
        }
        $raw = Get-Remote $u
        $text = [Text.Encoding]::UTF8.GetString($raw)
        if ($text.Length -gt 0 -and $text[0] -eq [char]0xFEFF) { $text = $text.Substring(1) }
        if ($text.Length -lt 500) { throw 'O texto baixado veio vazio.' }
        [IO.File]::WriteAllText($file, $text, $utf8)
      }
      Send-Bytes $ctx 200 'text/plain; charset=utf-8' ([IO.File]::ReadAllBytes($file))
    }
    elseif ($path -eq '/api/remote') {
      # buscas nas bibliotecas abertas (só estes sites)
      $u = [string]$q['u']
      $uri = $null
      if (-not [Uri]::TryCreate($u, [UriKind]::Absolute, [ref]$uri) -or $uri.Scheme -ne 'https' -or ($uri.Host -notmatch '^([a-z\-]+\.wikisource\.org|archive\.org|openlibrary\.org|standardebooks\.org)$')) {
        Send-Json $ctx 400 '{"error":"endereco nao permitido"}'; return
      }
      Send-Rede $ctx $u 30
    }
    elseif ($path -eq '/api/icon') {
      if (Test-Path -LiteralPath $pngFile) { Send-Bytes $ctx 200 'image/png' ([IO.File]::ReadAllBytes($pngFile)) }
      else { Send-Json $ctx 404 '{"error":"sem icone"}' }
    }
    elseif ($path -eq '/api/config') {
      $cfg = Get-Cfg
      if ($req.HttpMethod -eq 'POST') {
        $in = (Read-Body $req) | ConvertFrom-Json
        if ($null -ne $in.apiKey) {
          $k = ([string]$in.apiKey).Trim()
          if ($k.Length -gt 300) { Send-Json $ctx 400 '{"error":"chave invalida"}'; return }
          $cfg.apiKey = $k
        }
        if ($null -ne $in.googleClientId) {
          $g = ([string]$in.googleClientId).Trim()
          if ($g.Length -gt 300) { Send-Json $ctx 400 '{"error":"client id invalido"}'; return }
          $cfg.googleClientId = $g
        }
        if ($null -ne $in.port) {
          $pp = 0
          [void][int]::TryParse([string]$in.port, [ref]$pp)
          if ($pp -ne 0 -and ($pp -lt 1024 -or $pp -gt 65535)) { Send-Json $ctx 400 '{"error":"use uma porta entre 1024 e 65535"}'; return }
          $cfg.port = $pp
        }
        Save-Cfg $cfg
      }
      Send-Json $ctx 200 (ConvertTo-Json -Compress -InputObject @{ hasKey = [bool]$cfg.apiKey; proxy = [bool]$IA_PROXY_URL; googleClientId = [string]$cfg.googleClientId; port = [int]$cfg.port })
    }
    elseif ($path -eq '/api/ai' -and $req.HttpMethod -eq 'POST') {
      $cfg = Get-Cfg
      if (-not $cfg.apiKey -and -not $IA_PROXY_URL) { Send-Json $ctx 400 '{"error":"Configure sua chave de IA em Ajustes."}'; return }
      $in = (Read-Body $req) | ConvertFrom-Json
      $sel = [string]$in.text
      $limSel = 1500; if ([string]$in.modo -eq 'quiz') { $limSel = 26000 }
      if ($sel.Length -lt 1 -or $sel.Length -gt $limSel) { Send-Json $ctx 400 '{"error":"Trecho invalido (use ate 1500 caracteres)."}'; return }
      $cx = [string]$in.context
      if ($cx.Length -gt 3000) { $cx = $cx.Substring(0, 3000) }
      $bt = [string]$in.title
      $ba = [string]$in.author
      $sys = 'Você é um assistente de leitura que ajuda leitores brasileiros a entender trechos de livros. Explique o significado da palavra, expressão ou frase selecionada em português do Brasil, de forma clara e curta (no máximo 120 palavras). Se for uma palavra ou expressão, dê o sentido no contexto e, se for arcaica ou rara, o equivalente atual. Se o trecho estiver em outro idioma, traduza e explique. Se for uma frase, diga o que ela quer dizer e, se ajudar, o recurso literário usado. Não use títulos nem listas longas; pode usar **negrito** para destacar o termo principal.'
      $usr = 'Livro: ' + $bt + ' (' + $ba + ")`n`nParágrafo de contexto:`n" + $cx + "`n`nTrecho selecionado:`n" + $sel + "`n`nExplique o significado do trecho selecionado."
      $maxTok = 500
      if ([string]$in.modo -eq 'aparencia') {
        # aparencia de um personagem (botao "Como e essa pessoa" no Significado)
        $sys = 'Você descreve a aparência física de personagens de livros para quem está lendo. Responda em português do Brasil, em 3 a 5 frases curtas: como o personagem é fisicamente segundo o livro (idade aproximada, rosto, cabelo, olhos, altura, jeito de vestir, traços marcantes). Se a obra tiver uma adaptação conhecida (filme ou série), diga numa frase final quem interpreta o personagem. Não conte nada da história que aconteça depois do trecho (sem spoilers). Se não tiver certeza de quem é o personagem ou de como ele é, diga isso com clareza em vez de inventar.'
        $usr = 'Livro: ' + $bt + ' (' + $ba + ")`n`nPersonagem: " + $sel + "`n`nTrecho onde aparece:`n" + $cx + "`n`nComo é a aparência desse personagem?"
      }
      if ([string]$in.modo -eq 'quiz') {
        # quiz da Trilha do Leitor: perguntas de multipla escolha sobre os livros lidos
        $pq = ([string]$cx).Split('|')
        $nq = 6; if ($pq.Length -gt 0 -and $pq[0] -match '^\d+$') { $nq = [Math]::Min(10, [int]$pq[0]) }
        $tq = '1'; if ($pq.Length -gt 1) { $tq = $pq[1] }
        $sys = 'Você cria quizzes de leitura para quem está criando o hábito de ler. Responda SOMENTE com JSON válido, sem nenhum texto antes ou depois, no formato {"q":[{"l":"título do livro","p":"pergunta","o":["alternativa 1","alternativa 2","alternativa 3","alternativa 4","alternativa 5"],"c":0}]}. Faça perguntas SIMPLES e objetivas sobre o enredo, os personagens principais, o desfecho e a ideia central de cada livro da lista: coisas que qualquer pessoa que leu o livro com atenção sabe responder. Não pergunte datas, números de capítulos, nomes de personagens secundários nem detalhes minúsculos. Só pergunte o que você tem certeza de que acontece no livro. Cada pergunta tem exatamente 5 alternativas curtas (até 12 palavras), diferentes entre si e plausíveis, com uma única correta; "c" é a posição (0 a 4) da correta. Distribua as perguntas entre todos os livros. Escreva em português do Brasil. Quando houver TRECHOS DO LIVRO, baseie TODAS as perguntas e respostas só no que está escrito nesses trechos (o enredo, quem faz o quê, como termina), sem inventar nada que não esteja neles; a alternativa correta precisa ser confirmada pelo texto. Confira com cuidado QUEM disse ou fez cada coisa: não troque os personagens.'
        $usr = "Livros que a pessoa leu:`n`n" + $sel + "`n`nCrie exatamente " + $nq + " perguntas no total. Esta é a tentativa " + $tq + " (código " + $(if ($pq.Length -gt 2) { $pq[2] } else { '' }) + "): faça perguntas diferentes das que faria numa tentativa anterior."
        $maxTok = 2000
      }
      if (-not $cfg.apiKey) {
        # IA do Paginas: o mesmo intermediario (Cloudflare) do Investe.AI; as chaves ficam so la
        $r = Invoke-Http 'POST' ($IA_PROXY_URL + '/chat') 'application/json' (Json-Bytes @{ sistema = $sys; mensagens = @(@{ role = 'user'; content = $usr }) }) @{ 'X-App-Token' = $IA_PROXY_TOKEN; 'X-App-Versao' = ('paginas-' + $APP_VERSAO) }
        $j = $null
        try { $j = $r.text | ConvertFrom-Json } catch { }
        if ($r.code -ne 200 -or -not $j -or -not $j.texto) {
          $m = 'A IA não respondeu agora. Tente de novo em instantes.'
          if ($j -and $j.erro) { $m = [string]$j.erro }
          Send-Json $ctx 502 (ConvertTo-Json -Compress -InputObject @{ error = $m })
          return
        }
        Send-Json $ctx 200 (ConvertTo-Json -Compress -InputObject @{ text = [string]$j.texto })
        return
      }
      $payload =ConvertTo-Json -Compress -Depth 6 -InputObject @{ model = 'claude-haiku-5-5'; max_tokens = $maxTok; system = $sys; messages = @(@{ role = 'user'; content = $usr }) }
      $rq = [Net.HttpWebRequest]::Create('https://api.anthropic.com/v1/messages')
      $rq.Method = 'POST'
      $rq.ContentType = 'application/json'
      $rq.Timeout = 60000
      $rq.Headers.Add('x-api-key', $cfg.apiKey)
      $rq.Headers.Add('anthropic-version', '2023-06-01')
      $pb = [Text.Encoding]::UTF8.GetBytes($payload)
      $rq.ContentLength = $pb.Length
      $os = $rq.GetRequestStream()
      $os.Write($pb, 0, $pb.Length)
      $os.Close()
      try { $resp = $rq.GetResponse() }
      catch [Net.WebException] { $resp = $_.Exception.Response; if (-not $resp) { throw } }
      $rd = New-Object IO.StreamReader($resp.GetResponseStream(), [Text.Encoding]::UTF8)
      $raw = $rd.ReadToEnd()
      $rd.Close()
      $code = [int]$resp.StatusCode
      $resp.Close()
      $j = $raw | ConvertFrom-Json
      if ($code -ne 200) {
        $m = 'Erro ' + $code + ' ao falar com a IA.'
        if ($j.error.message) { $m = [string]$j.error.message }
        Send-Json $ctx 502 (ConvertTo-Json -Compress -InputObject @{ error = $m })
        return
      }
      $out = (@($j.content | Where-Object { $_.type -eq 'text' } | ForEach-Object { $_.text })) -join "`n"
      Send-Json $ctx 200 (ConvertTo-Json -Compress -InputObject @{ text = $out })
    }
    else { Send-Json $ctx 404 '{"error":"nao encontrado"}' }
  }

  # ---- abre a janela do programa (sem barra de enderecos) ----
  $url = 'http://127.0.0.1:' + $port + '/'
  $cands = @()
  foreach ($base in @(${env:ProgramFiles(x86)}, $env:ProgramFiles)) {
    if ($base) { $cands += (Join-Path $base 'Microsoft\Edge\Application\msedge.exe') }
  }
  foreach ($base in @($env:ProgramFiles, ${env:ProgramFiles(x86)}, $env:LOCALAPPDATA)) {
    if ($base) { $cands += (Join-Path $base 'Google\Chrome\Application\chrome.exe') }
  }
  $exe = $cands | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
  $env:PAGINAS_PRONTO = '1'   # avisa o Paginas.exe que o programa abriu
  if ($env:PAGINAS_JANELA -eq '1') { $env:PAGINAS_URL = $url + '?j=1' }   # o Paginas.exe mostra o programa na janela dele
  if ($env:PAGINAS_TESTE) {
    # teste automatico (GitHub Actions): sem janela; informa a porta e a senha da sessao
    [IO.File]::WriteAllText($env:PAGINAS_TESTE, ([string]$port + ' ' + $token))
  }
  elseif ($env:PAGINAS_JANELA -eq '1') { }
  elseif ($exe) {
    $prof = Join-Path $dir 'janela'
    $argList = @(('--app=' + $url), ('--user-data-dir="' + $prof + '"'), '--no-first-run', '--no-default-browser-check', '--window-size=1200,820')
    [void](Start-Process -FilePath $exe -ArgumentList $argList)
  } else {
    [void](Start-Process $url)
  }

  # ---- laco principal: atende a janela e encerra quando ela fecha ----
  $started = Get-Date
  $task = $listener.GetContextAsync()
  while ($true) {
    if ($task.Wait(60)) {
      $ctx = $task.Result
      $task = $listener.GetContextAsync()
      try { Handle-Request $ctx }
      catch {
        $msg = ConvertTo-Json -InputObject ([string]$_.Exception.Message)
        Send-Json $ctx 500 ('{"error":' + $msg + '}')
      }
    }
    if ($tarefasRede.Count) { Limpa-Rede }
    $now = Get-Date
    if ($null -ne $S.byeAt -and ($now - $S.byeAt).TotalSeconds -gt 5 -and $S.lastPing -lt $S.byeAt) { break }
    if (-not $S.everPinged -and ($now - $started).TotalSeconds -gt 120) { break }
    if ($S.everPinged -and ($now - $S.lastPing).TotalSeconds -gt 600) { break }
    if ($null -ne $S.restart -and ($now - $S.restart).TotalSeconds -gt 1.5) { break }
    if ($env:PAGINAS_FECHAR -eq '1') { break }   # a janela do Paginas.exe foi fechada
  }
  $listener.Stop()
  $listener.Close()
  try { $poolRede.Close(); $poolRede.Dispose() } catch { }
  # guarda no Google Drive o que mudou desde a ultima copia
  if ($S.dirty -and (Get-Cfg).gRefresh) { try { Push-Drive } catch { } }
  # depois de atualizar: abre a versao nova
  if ($null -ne $S.restart) {
    try {
      $vbsNovo = Join-Path $dir 'abrir.vbs'
      if ($PGEXE) { [void](Start-Process -FilePath $PGEXE) }
      elseif (Test-Path -LiteralPath $vbsNovo) { [void](Start-Process -FilePath (Join-Path $env:WINDIR 'System32\wscript.exe') -ArgumentList ('"' + $vbsNovo + '"')) }
      else { [void](Start-Process -FilePath (Join-Path $dir 'Paginas.bat')) }
    } catch { }
  }
} catch {
  try { [IO.File]::WriteAllText((Join-Path $dir 'erro.log'), ($_ | Out-String)) } catch { }
  [void][System.Windows.Forms.MessageBox]::Show('Erro no Paginas: ' + $_.Exception.Message, 'Paginas')
}
::HTML_START
<!doctype html>
<html lang="pt-BR">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Páginas</title>
<link rel="icon" type="image/png" href="/api/icon?t=__TOKEN__">
<script>(function(){try{var t=localStorage.getItem('pg_tema')||'auto',d=t==='escuro'||(t==='auto'&&matchMedia('(prefers-color-scheme: dark)').matches);document.documentElement.classList.add(d?'escuro':'claro')}catch(e){}})()</script>
<style>
:root{
  color-scheme: light dark;
  --bg:#f6f1e7; --card:#fffdf8; --ink:#2a2420; --muted:#7a6f63; --line:#e6dccb;
  --accent:#b4532a; --accent-ink:#fff; --ok:#3f7d4e; --track:#eadfca; --warn:#c08a1e;
}
/* tema escuro: automático (segue o aparelho) ou escolhido em Ajustes > Aparência */
:root.escuro{ color-scheme: dark;
  --bg:#1b1815; --card:#25211d; --ink:#f0e8db; --muted:#a39886; --line:#383128;
    --accent:#e08a5c; --accent-ink:#1b1815; --ok:#7bc08a; --track:#383128; --warn:#e0b04a; }
:root.claro{ color-scheme: light }
*{box-sizing:border-box}
html,body{margin:0}
body{background:var(--bg);color:var(--ink);font:16px/1.5 system-ui,-apple-system,"Segoe UI",Roboto,sans-serif;min-height:100vh}
h1,h2,h3{font-family:Georgia,"Times New Roman",serif;margin:0 0 .5rem;font-weight:700}
h2{font-size:1.2rem}
header{border-bottom:1px solid var(--line);background:var(--card);position:sticky;top:0;z-index:5}
.bar{max-width:980px;margin:0 auto;padding:.75rem 1rem;display:flex;align-items:center;gap:1rem;flex-wrap:wrap}
.brand{font:700 1.5rem Georgia,serif;color:var(--accent);margin-right:auto;letter-spacing:.2px}
nav{display:flex;gap:.25rem;flex-wrap:wrap}
.tab{background:none;border:0;color:var(--muted);font:inherit;font-weight:600;padding:.5rem .9rem;border-radius:999px;cursor:pointer}
.tab:hover{color:var(--ink)}
.tab.on{background:var(--accent);color:var(--accent-ink)}
main{max-width:980px;margin:0 auto;padding:1rem 1rem 4rem}
.card{background:var(--card);border:1px solid var(--line);border-radius:16px;padding:1.1rem 1.2rem;margin-bottom:1rem}
.grid2{display:grid;grid-template-columns:1fr 1fr;gap:1rem}
.grid2 .card{margin-bottom:0}
.grid2{margin-bottom:1rem}
@media(max-width:700px){.grid2{grid-template-columns:1fr}}
.center{text-align:center}
.muted{color:var(--muted)} .small{font-size:.85rem}
.ringwrap{position:relative;width:170px;height:170px;margin:.25rem auto}
.ring{width:100%;height:100%}
.ring circle{fill:none;stroke-width:10}
.rt{stroke:var(--track)} .rp{stroke:var(--accent);stroke-linecap:round;transition:stroke-dashoffset .5s}
.ring.ok .rp{stroke:var(--ok)}
.ringtxt{position:absolute;inset:0;display:flex;flex-direction:column;align-items:center;justify-content:center}
.ringtxt b{font:700 2.2rem Georgia,serif;line-height:1}
.ringtxt span{color:var(--muted);font-size:.85rem}
.msg{margin:.5rem 0 0}
.streakhead{display:flex;align-items:baseline;gap:.5rem}
.big{font:700 2.6rem Georgia,serif;color:var(--accent);line-height:1}
.week{display:grid;grid-template-columns:repeat(7,1fr);gap:.4rem;margin:.9rem 0 .6rem}
.day{text-align:center;font-size:.75rem;color:var(--muted)}
.dot{width:30px;height:30px;border-radius:50%;margin:.2rem auto 0;border:2px solid var(--line);display:flex;align-items:center;justify-content:center;font-size:.8rem}
.dot.done{background:var(--ok);border-color:var(--ok);color:#fff}
.dot.rest{background:var(--warn);border-color:var(--warn);color:#fff}
.dot.today{border-color:var(--accent)}
.row{display:flex;gap:.75rem;flex-wrap:wrap;align-items:flex-end}
label{display:flex;flex-direction:column;gap:.25rem;font-size:.85rem;color:var(--muted);font-weight:600;flex:1;min-width:120px}
input,select,textarea{font:inherit;color:var(--ink);background:var(--bg);border:1px solid var(--line);border-radius:10px;padding:.55rem .7rem;width:100%}
input:focus,select:focus,textarea:focus{outline:2px solid var(--accent);outline-offset:1px}
.btn{font:inherit;font-weight:600;border:1px solid var(--line);background:var(--card);color:var(--ink);padding:.55rem 1rem;border-radius:10px;cursor:pointer}
.btn:hover{border-color:var(--accent)}
.btn.primary{background:var(--accent);color:var(--accent-ink);border-color:var(--accent)}
.btn.danger{color:#c0392b}
.btn.sm{padding:.3rem .7rem;font-size:.85rem}
.chips{margin-top:.7rem;display:flex;gap:.4rem;align-items:center;flex-wrap:wrap;font-size:.85rem;color:var(--muted)}
.chip{border:1px solid var(--line);background:none;color:var(--ink);border-radius:999px;padding:.2rem .7rem;cursor:pointer;font:inherit;font-size:.85rem}
.chip:hover{border-color:var(--accent)}
.timer{display:flex;align-items:center;gap:1rem;flex-wrap:wrap}
.clock{font:700 2rem ui-monospace,Menlo,Consolas,monospace;margin-right:auto}
.log{display:flex;justify-content:space-between;gap:.5rem;padding:.5rem 0;border-top:1px solid var(--line);font-size:.92rem}
.log:first-of-type{border-top:0}
.x{background:none;border:0;color:var(--muted);cursor:pointer;font-size:1.1rem}
.x:hover{color:#c0392b}
.filters{display:flex;gap:.4rem;flex-wrap:wrap;margin-bottom:1rem;align-items:center}
.filters .btn.on{background:var(--accent);color:var(--accent-ink);border-color:var(--accent)}
.filters .spacer{margin-left:auto}
.book h3{margin:0}
.book .by{color:var(--muted);font-size:.9rem;margin-bottom:.6rem}
.prog{height:10px;background:var(--track);border-radius:99px;overflow:hidden}
.prog>i{display:block;height:100%;background:var(--accent);border-radius:99px;transition:width .4s}
.prog.ok>i{background:var(--ok)}
.bookmeta{display:flex;justify-content:space-between;font-size:.85rem;color:var(--muted);margin:.35rem 0 .7rem}
.bookact{display:flex;gap:.4rem;flex-wrap:wrap}
.note{font-style:italic;color:var(--muted);margin:.4rem 0 .7rem;font-size:.92rem}
.stars{color:var(--warn);letter-spacing:2px}
.cards{display:grid;grid-template-columns:repeat(auto-fill,minmax(150px,1fr));gap:.8rem;margin-bottom:1rem}
.stat{background:var(--card);border:1px solid var(--line);border-radius:14px;padding:.9rem 1rem}
.stat b{display:block;font:700 1.7rem Georgia,serif;color:var(--accent);line-height:1.1}
.stat span{font-size:.82rem;color:var(--muted)}
.chart{display:flex;align-items:flex-end;gap:3px;height:150px;position:relative;margin-top:.8rem;border-bottom:1px solid var(--line)}
.chart .b{flex:1;background:var(--track);border-radius:3px 3px 0 0;min-height:2px}
.chart .b.hit{background:var(--accent)}
.chart .goal{position:absolute;left:0;right:0;border-top:2px dashed var(--ok);opacity:.7}
.empty{text-align:center;color:var(--muted);padding:2rem 1rem}
dialog{border:1px solid var(--line);border-radius:18px;background:var(--card);color:var(--ink);padding:1.3rem;width:min(460px,92vw)}
dialog::backdrop{background:rgba(0,0,0,.45)}
dialog form{display:flex;flex-direction:column;gap:.8rem}
.actions{display:flex;gap:.5rem;justify-content:flex-end;margin-top:.3rem;flex-wrap:wrap}
.star{background:none;border:0;font-size:2rem;color:var(--track);cursor:pointer;padding:0 .1rem}
.star.on{color:var(--warn)}
#toast{position:fixed;left:50%;bottom:1.5rem;transform:translateX(-50%);background:var(--ink);color:var(--bg);padding:.6rem 1.1rem;border-radius:999px;opacity:0;pointer-events:none;transition:opacity .25s;z-index:20;max-width:90vw;text-align:center}
#toast.show{opacity:1}
.setgrid{display:grid;grid-template-columns:repeat(auto-fit,minmax(200px,1fr));gap:1rem}
[hidden]{display:none!important}
.tab{padding:.5rem .8rem}
.hello{margin:0 0 .8rem}
.cont{display:flex;align-items:center;justify-content:space-between;gap:1rem;flex-wrap:wrap}
.cont h3{margin:.1rem 0}
.gchips{display:flex;flex-wrap:wrap;gap:.4rem;margin-top:.8rem}
.gchip{border:1px solid var(--line);background:var(--card);color:var(--ink);border-radius:999px;padding:.4rem .9rem;font:inherit;font-size:.9rem;cursor:pointer}
.gchip:hover{border-color:var(--accent)}
.gchip.on{background:var(--accent);color:var(--accent-ink);border-color:var(--accent)}
.bgrid{display:grid;grid-template-columns:repeat(auto-fill,minmax(150px,1fr));gap:1rem;margin:.6rem 0 1.6rem}
.tile{background:var(--card);border:1px solid var(--line);border-radius:14px;padding:.7rem;display:flex;flex-direction:column}
.cover{position:relative;aspect-ratio:2/3;border-radius:8px;overflow:hidden;margin-bottom:.55rem;background:linear-gradient(135deg,var(--accent),#6b3a2a);display:flex;align-items:center;justify-content:center;padding:.6rem;text-align:center;color:#fff;font:700 .85rem Georgia,serif;line-height:1.25}
.cover img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover}
.tile .tt{font-weight:600;font-size:.9rem;line-height:1.25;display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical;overflow:hidden}
.tile .au{font-size:.8rem;color:var(--muted);margin:.15rem 0 .5rem}
.tile .tact{margin-top:auto;display:flex;gap:.3rem;flex-wrap:wrap}
.tag{display:inline-block;font-size:.7rem;font-weight:700;border:1px solid var(--line);border-radius:6px;padding:0 .35rem;color:var(--muted);margin-left:.3rem;vertical-align:middle}
.sechead{margin:1.2rem 0 0}
#onb{position:fixed;inset:0;z-index:60;background:var(--bg);overflow:auto;display:flex;align-items:center;justify-content:center;padding:1rem}
.onbbox{max-width:640px;width:100%;background:var(--card);border:1px solid var(--line);border-radius:20px;padding:2rem}
.onbbrand{font:700 1.4rem Georgia,serif;color:var(--accent);margin-bottom:.8rem}
.onbdots{display:flex;gap:.4rem;margin-bottom:1.2rem}
.onbdots i{width:28px;height:5px;border-radius:9px;background:var(--track)}
.onbdots i.on{background:var(--accent)}
.onbact{display:flex;justify-content:space-between;gap:.5rem;margin-top:1.5rem}
.reader{position:fixed;inset:0;z-index:40;display:flex;flex-direction:column;--rbg:#f4ecd8;--rink:#3b3226;--rmut:#8a7c66;--rline:#dccfb2;background:var(--rbg);color:var(--rink)}
.reader.th-light{--rbg:#ffffff;--rink:#222222;--rmut:#777777;--rline:#e5e5e5}
.reader.th-dark{--rbg:#121212;--rink:#d6d0c4;--rmut:#8b8579;--rline:#2c2c2c}
.rhead,.rfoot{display:flex;align-items:center;gap:.6rem;padding:.6rem 1rem}
.rhead{border-bottom:1px solid var(--rline)}
.rfoot{border-top:1px solid var(--rline)}
.rhead,.rfoot{transition:opacity .45s ease,border-color .45s ease}
.rhead>*{transition:opacity .45s ease}
.reader.calmo .rfoot{opacity:0;pointer-events:none;border-color:transparent}
.reader.calmo .rhead{pointer-events:none;border-color:transparent}
.reader.calmo .rhead>*{opacity:0}
.reader.calmo .rhead>.rtitle{opacity:.35}
.reader.calmo{cursor:none}
.rtitle{flex:1;min-width:0;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;font-weight:600}
/* nome do livro e autor sempre no meio da tela (não no canto esquerdo) */
.rhead{position:relative}
.rhead>.rtitle{position:absolute;left:50%;top:50%;transform:translate(-50%,-50%);width:max-content;max-width:calc(100% - 2*var(--rlado,330px));text-align:center;pointer-events:none}
.rhead>.rtitle+*{margin-left:auto}
@media(max-width:900px){.rhead{flex-wrap:wrap}.rhead>.rtitle{position:static;transform:none;order:-1;flex:1 0 100%;max-width:100%;width:auto}.rhead>.rtitle+*{margin-left:0}.rhead>[data-x=rclose]{margin-right:auto}}
.reader .btn{background:transparent;color:var(--rink);border-color:var(--rline)}
.reader .btn.primary{background:var(--accent);color:var(--accent-ink);border-color:var(--accent)}
.reader .btn:disabled{opacity:.4;cursor:default}
.rbody{flex:1;overflow:auto;padding:2rem 1rem}
.rbody article{max-width:680px;margin:0 auto;font-family:Georgia,"Times New Roman",serif;line-height:1.8}
.rbody p{margin:0 0 1em;white-space:pre-line;text-align:left;hyphens:auto}
.rbody h4{text-align:center;margin:1.6em 0 1em;letter-spacing:.05em;font-family:Georgia,serif}
.rmsg{max-width:520px;margin:4rem auto;text-align:center}
.rfoot input[type=range]{flex:1;padding:0;border:0;background:transparent;accent-color:var(--accent)}
.rinfo{font-size:.85rem;color:var(--rmut);min-width:170px;text-align:center}
@media(max-width:600px){.rinfo{min-width:0;font-size:.75rem}.rhead .btn.sm{padding:.3rem .5rem}}
</style>
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link href="https://fonts.googleapis.com/css2?family=Lora:ital,wght@0,400;0,600;0,700;1,400&family=Nunito:wght@400;600;700;800&family=Atkinson+Hyperlegible:ital,wght@0,400;0,700;1,400&display=swap" rel="stylesheet">
<style>
html{background:#f6f1e7}
html.escuro{background:#1b1815}
#splash{position:fixed;inset:0;z-index:100;display:grid;place-items:center;overflow:hidden;--sb:#f6f1e7;--si:#2a2420;--sm:#8a7c6c;--s1:#e08a5c;--s2:#a0401e;--s3:#e0b04a;--st:rgba(160,64,30,.12);background:var(--sb);color:var(--si);font-family:"Segoe UI",system-ui,sans-serif;transition:opacity .5s ease,visibility .5s,transform .5s ease}
.escuro #splash{--sb:#14110e;--si:#f0e8db;--sm:#a39886;--st:rgba(240,232,219,.12)}
#splash.out{opacity:0;visibility:hidden;transform:scale(1.03)}
#splash .so{position:absolute;border-radius:50%;filter:blur(80px);opacity:.42;animation:spflut 16s ease-in-out infinite}
#splash .so.a{width:420px;height:420px;background:var(--s1);top:-150px;right:2%}
#splash .so.b{width:340px;height:340px;background:var(--s3);bottom:-150px;left:2%;opacity:.3;animation-delay:-6s;animation-duration:20s}
#splash .sc{position:relative;display:flex;flex-direction:column;align-items:center;text-align:center;padding:24px;animation:spentra .8s cubic-bezier(.2,.8,.2,1) both}
#splash .sl{position:relative;width:124px;height:124px;display:grid;place-items:center;margin-bottom:26px}
#splash .sa{position:absolute;inset:0;border-radius:34px;background:conic-gradient(from 0deg,var(--s3),var(--s1),var(--s2),#c47bd6,var(--s3));animation:spgira 3.4s linear infinite}
#splash .sa::after{content:"";position:absolute;inset:3px;border-radius:31px;background:var(--sb)}
#splash .sp{position:absolute;inset:-8px;border-radius:42px;border:2px solid var(--s1);opacity:0;animation:sppulso 2.4s ease-out infinite}
#splash .sp.b{animation-delay:1.2s}
#splash .sn{position:relative;width:98px;height:98px;border-radius:28px;background:linear-gradient(135deg,var(--s1),var(--s2));display:grid;place-items:center;box-shadow:0 16px 44px -12px rgba(160,64,30,.65);animation:spflutua 3s ease-in-out infinite;perspective:300px}
#splash .lv{position:relative;width:58px;height:40px}
#splash .lv u{position:absolute;top:0;width:29px;height:40px;border-radius:2px}
#splash .lv .e{left:0;background:#fffcf6;transform:skewY(10deg);transform-origin:right}
#splash .lv .d{right:0;background:#f6e8d4;transform:skewY(-10deg);transform-origin:left}
#splash .lv .v{right:0;background:#fffaf0;transform-origin:left center;animation:spfolha 2.2s cubic-bezier(.45,.05,.55,.95) infinite}
#splash b{font:700 2.6rem/1.1 Georgia,"Times New Roman",serif;background:linear-gradient(90deg,var(--s2),var(--s1),var(--s3),var(--s1),var(--s2));background-size:250% auto;-webkit-background-clip:text;background-clip:text;color:transparent;animation:spbrilho 5s linear infinite}
#splash small{color:var(--sm);margin-top:6px;font-size:.92rem;letter-spacing:.3px}
#splash .sb{width:min(300px,70vw);height:6px;border-radius:99px;background:var(--st);overflow:hidden;margin-top:28px}
#splash .sb i{display:block;height:100%;width:45%;border-radius:99px;background:linear-gradient(90deg,var(--s3),var(--s1),var(--s2));box-shadow:0 0 14px rgba(224,138,92,.6);animation:spbar 1.6s ease-in-out infinite}
#splash .sm{margin-top:12px;font-size:.85rem;color:var(--sm)}
@keyframes spflut{50%{transform:translate(36px,-26px) scale(1.1)}}
@keyframes spentra{from{opacity:0;transform:translateY(16px) scale(.97)}}
@keyframes spgira{to{transform:rotate(360deg)}}
@keyframes sppulso{0%{transform:scale(.9);opacity:.7}100%{transform:scale(1.5);opacity:0}}
@keyframes spflutua{50%{transform:translateY(-6px)}}
@keyframes spfolha{0%,15%{transform:rotateY(0) skewY(-10deg)}55%,100%{transform:rotateY(-180deg) skewY(-10deg)}}
@keyframes spbrilho{to{background-position:250% 0}}
@keyframes spbar{0%{transform:translateX(-110%)}100%{transform:translateX(240%)}}
@media(prefers-reduced-motion:reduce){#splash *{animation-duration:.01ms!important;animation-iteration-count:1!important}}
</style>
</head>
<body>
<div id="splash"><span class="so a"></span><span class="so b"></span><div class="sc"><div class="sl"><span class="sp"></span><span class="sp b"></span><span class="sa"></span><div class="sn"><div class="lv"><u class="e"></u><u class="d"></u><u class="v"></u></div></div></div><b>Páginas</b><small>Hábito de leitura e biblioteca virtual</small><div class="sb"><i></i></div><div class="sm">Abrindo sua biblioteca…</div></div></div>
<header>
  <div class="bar">
    <div class="brand">Páginas</div>
    <nav>
      <button class="tab" data-v="today" data-a="nav">Hoje</button>
      <button class="tab" data-v="trilha" data-a="nav">Trilha</button>
      <button class="tab" data-v="foryou" data-a="nav">Para você</button>
      <button class="tab" data-v="social" data-a="nav">Comunidade</button>
      <button class="tab" data-v="library" data-a="nav">Pesquisar</button>
      <button class="tab" data-v="brasil" data-a="nav">Brasil</button>
      <button class="tab" data-v="shelf" data-a="nav">Estante</button>
      <button class="tab" data-v="stats" data-a="nav">Estatísticas</button>
      <button class="tab" data-v="settings" data-a="nav">Ajustes</button>
    </nav>
  </div>
</header>
<main id="main"></main>
<dialog id="dlg"></dialog>
<div id="reader" class="reader" hidden></div>
<div id="onb" hidden></div>
<div id="toast" role="status"></div>
<noscript>Este aplicativo precisa de JavaScript ativado.</noscript>

<script>
/* ============ Utilidades de data e texto ============ */
const $ = s => document.querySelector(s);
const pad = n => String(n).padStart(2, '0');
const fmt = d => `${d.getFullYear()}-${pad(d.getMonth()+1)}-${pad(d.getDate())}`;
const todayStr = () => fmt(new Date());
const parseD = s => { const [y,m,d] = s.split('-').map(Number); return new Date(y, m-1, d); };
const addDays = (s, n) => { const d = parseD(s); d.setDate(d.getDate()+n); return fmt(d); };
const weekStart = s => addDays(s, -((parseD(s).getDay()+6) % 7));
const brDate = s => { const [y,m,d] = s.split('-'); return `${d}/${m}`; };
const uid = () => Date.now().toString(36) + Math.random().toString(36).slice(2,6);
const esc = s => String(s ?? '').replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));

/* ============ Armazenamento (camada isolada: no celular basta trocar esta parte) ============ */
const KEY = 'paginas.v1';
const defaults = () => ({
  version: 1,
  settings: { goalType: 'minutes', dailyGoal: 15, yearGoal: 12, reminder: '', restPerWeek: 1 },
  books: [], logs: [], rests: [], profile: null, prefs: { size: 19, theme: 'sepia' }
});
const Store = {
  load() {
    try {
      const raw = localStorage.getItem(KEY);
      if (raw) {
        const p = JSON.parse(raw), d = defaults();
        return { ...d, ...p, settings: { ...d.settings, ...(p.settings || {}) } };
      }
    } catch (e) {}
    return defaults();
  },
  save(s) { try { localStorage.setItem(KEY, JSON.stringify(s)); return true; } catch (e) { return false; } }
};

/* ============ Estado ============ */
let state = Store.load();
let view = 'today';
let shelfFilter = 'reading';
let draft = { bookId: '', pages: '', minutes: '' };
let fin = null;
let _map = null;
let lastNotified = '';

function commit() {
  const ok = Store.save(state);
  _map = null;
  if (!ok) toast('Não foi possível salvar neste navegador.');
  render();
}

/* ============ Cálculos ============ */
function dayMap() {
  if (!_map) {
    _map = {};
    for (const l of state.logs) {
      const o = _map[l.date] || (_map[l.date] = { pages: 0, minutes: 0 });
      o.pages += l.pages; o.minutes += l.minutes;
    }
  }
  return _map;
}
const totalsFor = d => dayMap()[d] || { pages: 0, minutes: 0 };
const goalVal = d => totalsFor(d)[state.settings.goalType];
const goalMet = d => goalVal(d) >= state.settings.dailyGoal;
const isRest = d => state.rests.includes(d);
const isDone = d => goalMet(d) || isRest(d);
const unitLabel = () => state.settings.goalType === 'minutes' ? 'min' : 'págs';

function computeStreak() {
  const t = todayStr();
  let d = isDone(t) ? t : addDays(t, -1);
  let n = 0;
  while (isDone(d)) { n++; d = addDays(d, -1); }
  return n;
}
function bestStreak() {
  const dates = [...Object.keys(dayMap()), ...state.rests].sort();
  if (!dates.length) return 0;
  const t = todayStr();
  let d = dates[0], best = 0, cur = 0;
  while (d <= t) {
    if (isDone(d)) { cur++; best = Math.max(best, cur); }
    else if (d !== t) cur = 0;
    d = addDays(d, 1);
  }
  return best;
}
function restsThisWeek() {
  const ws = weekStart(todayStr()), we = addDays(ws, 6);
  return state.rests.filter(r => r >= ws && r <= we).length;
}

/* ============ Ações de dados ============ */
function addLog() {
  const b = state.books.find(x => x.id === draft.bookId);
  const pages = Math.max(0, parseInt(draft.pages) || 0);
  const minutes = Math.max(0, parseInt(draft.minutes) || 0);
  if (!b) return toast('Escolha um livro.');
  if (!pages && !minutes) return toast('Informe páginas ou minutos.');
  let applied = 0;
  if (pages) {
    const np = Math.min(b.totalPages, b.currentPage + pages);
    applied = np - b.currentPage; b.currentPage = np;
  }
  const wasMet = goalMet(todayStr());
  state.logs.push({ id: uid(), date: todayStr(), ts: Date.now(), bookId: b.id, pages: applied, minutes });
  _map = null;
  draft.pages = ''; draft.minutes = '';
  let finished = false;
  if (b.currentPage >= b.totalPages && b.status !== 'finished') {
    b.status = 'finished'; b.finishedAt = todayStr(); finished = true;
  }
  commit();
  if (finished) { toast('Livro concluído! 🎉'); openFinish(b.id); }
  else if (!wasMet && goalMet(todayStr())) toast('Meta de hoje concluída! 🔥');
}
function deleteLog(id) {
  const l = state.logs.find(x => x.id === id); if (!l) return;
  const b = state.books.find(x => x.id === l.bookId);
  if (b) {
    b.currentPage = Math.max(0, b.currentPage - l.pages);
    if (b.status === 'finished' && b.currentPage < b.totalPages) { b.status = 'reading'; b.finishedAt = null; }
  }
  state.logs = state.logs.filter(x => x.id !== id);
  apagado(id);
  commit();
}
function startBook(id) { const b = state.books.find(x => x.id === id); if (b) { b.status = 'reading'; commit(); } }
function finishBook(id) {
  const b = state.books.find(x => x.id === id); if (!b) return;
  b.status = 'finished'; b.currentPage = b.totalPages; b.finishedAt = b.finishedAt || todayStr();
  commit(); openFinish(id);
}
async function deleteBook(id) {
  const b = state.books.find(x => x.id === id); if (!b) return;
  if (!await confirma(`Excluir “${b.title}”?`, 'O livro sai da sua estante junto com o histórico de leitura dele.', { ic: '🗑️', ok: 'Excluir', perigo: true })) return;
  state.logs.filter(l => l.bookId === id).forEach(l => apagado(l.id));
  state.books = state.books.filter(x => x.id !== id);
  state.logs = state.logs.filter(l => l.bookId !== id);
  apagado(id);
  commit();
}

/* ============ Cronômetro ============ */
const TKEY = 'paginas.timer';
let timer = (() => { try { return JSON.parse(localStorage.getItem(TKEY)) || null; } catch (e) { return null; } })() || { running: false, startedAt: 0, acc: 0 };
const saveTimer = () => { try { localStorage.setItem(TKEY, JSON.stringify(timer)); } catch (e) {} };
const elapsed = () => timer.acc + (timer.running ? Date.now() - timer.startedAt : 0);
const clock = ms => { const s = Math.floor(ms/1000); return `${pad(Math.floor(s/3600))}:${pad(Math.floor(s%3600/60))}:${pad(s%60)}`; };
setInterval(() => { const el = $('#timerDisplay'); if (el) el.textContent = clock(elapsed()); }, 500);

/* ============ Lembrete ============ */
function notify() {
  const msg = 'Hora de ler! Alguns minutos já mantêm sua sequência.';
  if ('Notification' in window && Notification.permission === 'granted') {
    try { new Notification('Páginas 📖', { body: msg }); return; } catch (e) {}
  }
  toast(msg);
}
setInterval(() => {
  const t = state.settings.reminder; if (!t) return;
  if (state.settings.lembAplicado === t) return; // o aviso do sistema (com o app fechado) já cuida disso
  const n = new Date();
  if (`${pad(n.getHours())}:${pad(n.getMinutes())}` === t && lastNotified !== todayStr() && !isDone(todayStr())) {
    lastNotified = todayStr(); notify();
  }
}, 20000);

/* ============ Telas ============ */
function render() {
  document.querySelectorAll('.tab').forEach(t => t.classList.toggle('on', t.dataset.v === view));
  $('#main').innerHTML = (VIEWS[view] || VIEWS.today)();
}

function ring(pct, ok) {
  const c = 2 * Math.PI * 52;
  return `<svg viewBox="0 0 120 120" class="ring ${ok ? 'ok' : ''}"><circle cx="60" cy="60" r="52" class="rt"/><circle cx="60" cy="60" r="52" class="rp" stroke-dasharray="${c}" stroke-dashoffset="${c * (1 - Math.min(1, pct))}" transform="rotate(-90 60 60)"/></svg>`;
}

function renderToday() {
  const s = state.settings, t = todayStr(), val = goalVal(t), unit = unitLabel();
  const met = goalMet(t), rest = isRest(t);
  const reading = state.books.filter(b => b.status === 'reading');
  if (!reading.find(b => b.id === draft.bookId)) draft.bookId = reading[0] ? reading[0].id : '';
  const streak = computeStreak(), best = bestStreak(), used = restsThisWeek();
  const dayNames = ['S','T','Q','Q','S','S','D'];
  const ws = weekStart(t);
  const dots = dayNames.map((n, i) => {
    const d = addDays(ws, i);
    let cls = '', mark = '';
    if (goalMet(d)) { cls = 'done'; mark = '✓'; }
    else if (isRest(d)) { cls = 'rest'; mark = '☾'; }
    if (d === t) cls += ' today';
    return `<div class="day">${n}<div class="dot ${cls}">${mark}</div></div>`;
  }).join('');
  const msg = met ? 'Meta de hoje concluída. Bom trabalho!'
    : rest ? 'Hoje é seu dia de descanso. A sequência está protegida.'
    : `Faltam ${Math.max(0, s.dailyGoal - val)} ${unit} para a meta de hoje.`;
  const canRest = !met && !rest && used < s.restPerWeek;
  const recent = [...state.logs].sort((a, b) => b.ts - a.ts).slice(0, 6);
  const bookName = id => { const b = state.books.find(x => x.id === id); return b ? b.title : 'Livro removido'; };

  const running = timer.running, hasTime = elapsed() > 0;
  return `
  <p class="muted" style="margin:.2rem 0 1rem">${new Date().toLocaleDateString('pt-BR', { weekday: 'long', day: 'numeric', month: 'long' })}</p>
  ${continueCard()}
  <div class="grid2">
    <section class="card center">
      <div class="ringwrap">${ring(val / s.dailyGoal, met)}<div class="ringtxt"><b>${val}</b><span>de ${s.dailyGoal} ${unit}</span></div></div>
      <p class="msg">${msg}</p>
    </section>
    <section class="card">
      <div class="streakhead"><span class="big">${streak}</span><span>${streak === 1 ? 'dia seguido' : 'dias seguidos'}</span></div>
      <div class="week">${dots}</div>
      <p class="muted small" style="margin:0">Melhor sequência: ${best} · Descansos nesta semana: ${used}/${s.restPerWeek}</p>
      ${canRest ? `<button class="btn sm" style="margin-top:.7rem" data-a="rest">Usar dia de descanso hoje</button>` : ''}
    </section>
  </div>

  <section class="card">
    <h2>Registrar leitura</h2>
    ${reading.length ? `
    <form id="logForm" class="row">
      <label>Livro<select data-draft="bookId">${reading.map(b => `<option value="${b.id}" ${b.id === draft.bookId ? 'selected' : ''}>${esc(b.title)}</option>`).join('')}</select></label>
      <label>Páginas lidas<input id="fPages" type="number" min="0" inputmode="numeric" data-draft="pages" value="${esc(draft.pages)}"></label>
      <label>Minutos<input id="fMin" type="number" min="0" inputmode="numeric" data-draft="minutes" value="${esc(draft.minutes)}"></label>
      <button class="btn primary" type="submit">Registrar</button>
    </form>
    <div class="chips">Atalhos de tempo:
      ${[5, 10, 15, 30].map(m => `<button type="button" class="chip" data-a="qmin" data-v="${m}">${m} min</button>`).join('')}
    </div>` : `
    <p class="muted">Você não tem nenhum livro em andamento.</p>
    <button class="btn primary" data-a="goAdd">Adicionar um livro</button>`}
  </section>

  <section class="card">
    <h2>Cronômetro de leitura</h2>
    <div class="timer">
      <div class="clock" id="timerDisplay">${clock(elapsed())}</div>
      ${running ? `<button class="btn" data-a="tpause">Pausar</button>` : `<button class="btn primary" data-a="tstart">${hasTime ? 'Continuar' : 'Iniciar'}</button>`}
      ${hasTime ? `<button class="btn" data-a="tfinish">Finalizar e registrar</button><button class="btn sm" data-a="treset">Zerar</button>` : ''}
    </div>
  </section>

  ${recent.length ? `<section class="card"><h2>Últimos registros</h2>
    ${recent.map(l => `<div class="log"><span>${l.date === t ? 'Hoje' : brDate(l.date)} · ${esc(bookName(l.bookId))} · ${l.pages ? l.pages + ' págs' : ''}${l.pages && l.minutes ? ' · ' : ''}${l.minutes ? l.minutes + ' min' : ''}</span><button class="x" title="Remover" data-a="dellog" data-id="${l.id}">×</button></div>`).join('')}
  </section>` : ''}`;
}

function stars(n) { return '★'.repeat(n) + '☆'.repeat(5 - n); }

function bookCard(b) {
  const pct = b.totalPages ? Math.round(b.currentPage / b.totalPages * 100) : 0;
  let act = '';
  if (b.status === 'reading') act = `<button class="btn sm" data-a="finishbook" data-id="${b.id}">Concluir</button>`;
  if (b.status === 'want') act = `<button class="btn sm primary" data-a="startbook" data-id="${b.id}">Começar a ler</button>`;
  if (b.status === 'finished') act = `<button class="btn sm" data-a="review" data-id="${b.id}">${b.rating || b.note ? 'Editar resenha' : 'Escrever resenha'}</button>`;
  return `<article class="card book">
    <h3>${esc(b.title)}</h3>
    <div class="by">${esc(b.author || 'Autor não informado')}${b.status === 'finished' && b.finishedAt ? ' · concluído em ' + brDate(b.finishedAt) : ''}</div>
    ${b.status !== 'want' ? `<div class="prog ${b.status === 'finished' ? 'ok' : ''}"><i style="width:${pct}%"></i></div>
    <div class="bookmeta"><span>p. ${b.currentPage} de ${b.totalPages}</span><span>${pct}%</span></div>` : `<div class="bookmeta"><span>${b.totalPages ? b.totalPages + ' páginas' : (b.fonte === 'pdf' ? 'PDF importado · ' + (b.pdfPags || '?') + ' páginas no original' : 'Biblioteca virtual')}</span></div>`}
    ${b.status === 'finished' && b.rating ? `<div class="stars">${stars(b.rating)}</div>` : ''}
    ${b.status === 'finished' && b.note ? `<p class="note">“${esc(b.note)}”</p>` : ''}
    <div class="bookact">${b.gid ? `<button class="btn sm primary" data-x="read" data-id="${b.id}">${b.status === 'finished' ? 'Reler' : (b.currentPage > 0 ? 'Continuar lendo' : 'Ler agora')}</button>` : ''}${act}${b.gid ? '' : `<button class="btn sm" data-a="editbook" data-id="${b.id}">Editar</button>`}<button class="btn sm danger" data-a="delbook" data-id="${b.id}">Excluir</button></div>
  </article>`;
}

function renderShelf() {
  const cnt = st => state.books.filter(b => b.status === st).length;
  const filters = [['reading', 'Lendo', cnt('reading')], ['want', 'Quero ler', cnt('want')], ['finished', 'Concluídos', cnt('finished')], ['all', 'Todos', state.books.length]];
  const list = state.books.filter(b => shelfFilter === 'all' || b.status === shelfFilter)
    .sort((a, b) => (b.addedAt || '').localeCompare(a.addedAt || ''));
  return `
  <div class="filters">
    ${filters.map(([k, l, n]) => `<button class="btn ${shelfFilter === k ? 'on' : ''}" data-a="filter" data-v="${k}">${l} (${n})</button>`).join('')}
    <button class="btn primary spacer" data-a="goAdd">+ Novo livro</button>
  </div>
  ${list.length ? list.map(bookCard).join('') : `<div class="card empty">Nada por aqui ainda.<br>Adicione um livro para começar a acompanhar seu progresso.</div>`}`;
}

function renderStats() {
  const s = state.settings, t = todayStr(), unit = unitLabel();
  const logs = state.logs;
  const totPages = logs.reduce((a, l) => a + l.pages, 0);
  const totMin = logs.reduce((a, l) => a + l.minutes, 0);
  const year = String(new Date().getFullYear());
  const doneYear = state.books.filter(b => b.status === 'finished' && (b.finishedAt || '').startsWith(year)).length;
  const month = t.slice(0, 7);
  const mDays = Object.keys(dayMap()).filter(d => d.startsWith(month) && (dayMap()[d].pages || dayMap()[d].minutes)).length;
  const mPages = logs.filter(l => l.date.startsWith(month)).reduce((a, l) => a + l.pages, 0);
  const mMin = logs.filter(l => l.date.startsWith(month)).reduce((a, l) => a + l.minutes, 0);
  const hm = m => m >= 60 ? `${Math.floor(m / 60)}h ${m % 60}min` : `${m} min`;
  const days = []; for (let i = 29; i >= 0; i--) days.push(addDays(t, -i));
  const vals = days.map(goalVal);
  const max = Math.max(s.dailyGoal, ...vals, 1);
  const ypct = s.yearGoal ? Math.min(100, Math.round(doneYear / s.yearGoal * 100)) : 0;
  return `
  <div class="cards">
    <div class="stat"><b>${computeStreak()}</b><span>sequência atual (dias)</span></div>
    <div class="stat"><b>${bestStreak()}</b><span>melhor sequência</span></div>
    <div class="stat"><b>${state.books.filter(b => b.status === 'finished').length}</b><span>livros concluídos</span></div>
    <div class="stat"><b>${totPages}</b><span>páginas lidas</span></div>
    <div class="stat"><b>${hm(totMin)}</b><span>tempo de leitura</span></div>
  </div>
  <section class="card">
    <h2>Meta do ano: ${doneYear} de ${s.yearGoal} livros</h2>
    <div class="prog ${ypct >= 100 ? 'ok' : ''}"><i style="width:${ypct}%"></i></div>
  </section>
  <section class="card">
    <h2>Este mês</h2>
    <p style="margin:0">${mDays} dias com leitura · ${mPages} páginas · ${hm(mMin)}</p>
  </section>
  <section class="card">
    <h2>Últimos 30 dias (${unit})</h2>
    <p class="muted small" style="margin:0">Barras laranjas bateram a meta. A linha tracejada é a meta diária.</p>
    <div class="chart">
      <div class="goal" style="bottom:${s.dailyGoal / max * 100}%"></div>
      ${vals.map((v, i) => `<div class="b ${v >= s.dailyGoal ? 'hit' : ''}" style="height:${v / max * 100}%" title="${brDate(days[i])}: ${v} ${unit}"></div>`).join('')}
    </div>
  </section>`;
}

function renderSettings() {
  const s = state.settings;
  return `
  <section class="card">
    <h2>Metas e hábito</h2>
    <div class="setgrid">
      <label>Meta diária medida em<select data-set="goalType"><option value="minutes" ${s.goalType === 'minutes' ? 'selected' : ''}>Minutos</option><option value="pages" ${s.goalType === 'pages' ? 'selected' : ''}>Páginas</option></select></label>
      <label>Meta diária (${unitLabel()})<input type="number" min="1" data-set="dailyGoal" value="${s.dailyGoal}">${state.trilha && state.trilha.on && state.trilha.metaAuto ? '<small class="muted">🧭 Ajustada pela sua Trilha do Leitor. Se mudar aqui, ela passa a ser só sua.</small>' : ''}</label>
      <label>Meta anual (livros)<input type="number" min="0" data-set="yearGoal" value="${s.yearGoal}"></label>
      <label>Dias de descanso por semana<input type="number" min="0" max="3" data-set="restPerWeek" value="${s.restPerWeek}"></label>
      <label>Lembrete diário<input type="time" data-set="reminder" value="${esc(s.reminder)}"></label>
    </div>
    <p class="muted small">Dica: comece com uma meta pequena (10 a 15 minutos). Constância vale mais que volume. No aplicativo do Windows e no celular, o lembrete chega mesmo com o Páginas fechado (só se você ainda não leu no dia).</p>
  </section>
  <section class="card">
    <h2>Seus dados</h2>
    <p class="muted small">${APP.plat === 'web' ? 'Seus dados e os livros baixados ficam salvos neste aparelho (no navegador). Para levar as leituras de outro aparelho para cá, use Exportar backup lá e Importar backup aqui.' : 'Seus dados e os livros baixados ficam salvos neste computador (pasta Paginas em AppData). Faça um backup de vez em quando.'}</p>
    <div class="bookact">
      <button class="btn" data-a="export">Exportar backup</button>
      <label class="btn" style="flex:none;min-width:0;flex-direction:row;color:var(--ink);font-size:1rem;cursor:pointer">Importar backup<input id="importFile" type="file" accept="application/json" hidden></label>
      <button class="btn danger" data-a="wipe">Apagar tudo</button>
    </div>
  </section>`;
}

/* ============ Diálogos ============ */
const dlg = $('#dlg');
function openBook(id) {
  const b = id ? state.books.find(x => x.id === id) : null;
  dlg.innerHTML = `<form id="bookForm" data-id="${id || ''}">
    <h2>${b ? 'Editar livro' : 'Novo livro'}</h2>
    <label>Título<input name="title" required maxlength="120" value="${esc(b && b.title)}"></label>
    <label>Autor<input name="author" maxlength="80" value="${esc(b && b.author)}"></label>
    <label>Total de páginas<input name="total" type="number" min="1" required value="${b ? b.totalPages : ''}"></label>
    <label>Situação<select name="status"><option value="reading">Lendo</option><option value="want">Quero ler</option><option value="finished">Concluído</option></select></label>
    ${b ? `<label>Página atual<input name="current" type="number" min="0" value="${b.currentPage}"></label>` : ''}
    <div class="actions"><button type="button" class="btn" data-a="closeDlg">Cancelar</button><button class="btn primary" type="submit">Salvar</button></div>
  </form>`;
  dlg.querySelector('[name=status]').value = b ? b.status : 'reading';
  dlg.showModal();
}
function saveBook(f) {
  const id = f.dataset.id, fd = new FormData(f);
  const title = String(fd.get('title')).trim(); if (!title) return;
  const total = Math.max(1, parseInt(fd.get('total')) || 1);
  const status = fd.get('status');
  let openRev = null;
  if (id) {
    const b = state.books.find(x => x.id === id);
    const wasFinished = b.status === 'finished';
    b.title = title; b.author = String(fd.get('author')).trim(); b.totalPages = total;
    let cur = Math.min(total, Math.max(0, parseInt(fd.get('current')) || 0));
    b.status = status;
    if (status === 'finished') { cur = total; b.finishedAt = b.finishedAt || todayStr(); if (!wasFinished) openRev = b.id; }
    else { b.finishedAt = null; if (cur >= total) { b.status = 'finished'; b.finishedAt = todayStr(); openRev = b.id; } }
    if (status === 'want') cur = 0;
    b.currentPage = cur;
  } else {
    state.books.push({ id: uid(), title, author: String(fd.get('author')).trim(), totalPages: total,
      currentPage: status === 'finished' ? total : 0, status, addedAt: new Date().toISOString(),
      finishedAt: status === 'finished' ? todayStr() : null, rating: 0, note: '' });
    shelfFilter = status;
  }
  dlg.close(); commit();
  if (openRev) openFinish(openRev);
}
function openFinish(id) {
  const b = state.books.find(x => x.id === id); if (!b) return;
  fin = { id, rating: b.rating || 0, note: b.note || '' };
  renderFinish(); dlg.showModal();
}
function renderFinish() {
  const b = state.books.find(x => x.id === fin.id);
  dlg.innerHTML = `<form id="finForm">
    <h2>Resenha de “${esc(b.title)}”</h2>
    <div>${[1,2,3,4,5].map(n => `<button type="button" class="star ${n <= fin.rating ? 'on' : ''}" data-a="rate" data-v="${n}" aria-label="${n} estrelas">★</button>`).join('')}</div>
    <label>O que você achou? (opcional)<textarea name="note" rows="4" maxlength="500">${esc(fin.note)}</textarea></label>
    <div class="actions"><button type="button" class="btn" data-a="closeDlg">Pular</button><button class="btn primary" type="submit">Salvar</button></div>
  </form>`;
}

/* ============ Backup ============ */
function exportData() {
  const blob = new Blob([JSON.stringify(state, null, 2)], { type: 'application/json' });
  const a = document.createElement('a');
  a.href = URL.createObjectURL(blob); a.download = `paginas-backup-${todayStr()}.json`;
  document.body.appendChild(a); a.click(); a.remove();
  setTimeout(() => URL.revokeObjectURL(a.href), 1000);
}
function importData(file) {
  const r = new FileReader();
  r.onload = async () => {
    try {
      const p = JSON.parse(r.result);
      if (!p || !Array.isArray(p.books) || !Array.isArray(p.logs)) throw new Error('formato');
      if (!await confirma('Importar este backup?', 'Os dados atuais deste aparelho serão substituídos pelos do arquivo.', { ic: '📥', ok: 'Importar' })) return;
      const d = defaults();
      state = { ...d, ...p, settings: { ...d.settings, ...(p.settings || {}) }, rests: Array.isArray(p.rests) ? p.rests : [] };
      commit(); toast('Backup importado.');
    } catch (e) { toast('Arquivo inválido.'); }
  };
  r.readAsText(file);
}

/* ============ Toast ============ */
let toastT;
function toast(msg) {
  const el = $('#toast'); el.textContent = msg; el.classList.add('show');
  clearTimeout(toastT); toastT = setTimeout(() => el.classList.remove('show'), 3200);
}

/* ---------- avisos com o tema do app (no lugar das caixas cinzas do navegador) ---------- */
const AV = { fila: [], aberto: null };
// o: { ic, t, x, ok, nao (null = sem botão de cancelar), perigo, campos: [{ nome, rot, valor, max, area }], acao }
function aviso(o) {
  return new Promise(res => { AV.fila.push({ o, res }); avProximo(); });
}
function avProximo() {
  if (AV.aberto || !AV.fila.length) return;
  if (document.getElementById('cel')) { setTimeout(avProximo, 400); return; }   // espera a comemoração fechar
  const { o, res } = AV.fila.shift();
  AV.aberto = { o, res };
  const nao = o.nao === undefined ? 'Cancelar' : o.nao;
  const campos = (o.campos || []).map((c, i) => `<label class="av-c">${esc(c.rot || '')}${c.area
    ? `<textarea data-avc="${i}" maxlength="${c.max || 300}" rows="3">${esc(c.valor || '')}</textarea>`
    : `<input data-avc="${i}" maxlength="${c.max || 120}" value="${esc(c.valor || '')}"${c.senha ? ' type="password" autocomplete="off"' : ''}>`}</label>`).join('');
  document.body.insertAdjacentHTML('beforeend', `<div id="av-f" class="av-f"><div class="av-b" role="dialog" aria-modal="true">
    <div class="av-top"><div class="av-ic">${o.ic || '📖'}</div><div class="av-tx"><b>${esc(o.t || '')}</b>${o.x ? `<span>${esc(o.x)}</span>` : ''}</div></div>
    ${campos ? `<div class="av-cs">${campos}</div>` : ''}
    <div class="av-bts"><button class="btn ${o.perigo ? 'perigo' : 'primary'}" data-av="ok">${esc(o.ok || 'OK')}</button>${nao ? `<button class="btn" data-av="nao">${esc(nao)}</button>` : ''}</div></div></div>`);
  const f = document.getElementById('av-f');
  const c0 = f.querySelector('[data-avc]');
  setTimeout(() => (c0 || f.querySelector('[data-av=ok]')).focus(), 60);
  f.addEventListener('click', e => {
    if (e.target === f) return avFecha(false);
    const b = e.target.closest('[data-av]'); if (b) avFecha(b.dataset.av === 'ok');
  });
  f.addEventListener('keydown', e => {
    if (e.key === 'Escape') avFecha(false);
    if (e.key === 'Enter' && e.target.tagName !== 'TEXTAREA') { e.preventDefault(); avFecha(true); }
  });
}
function avFecha(ok) {
  const a = AV.aberto; if (!a) return;
  const f = document.getElementById('av-f');
  let r = ok;
  if (a.o.campos) r = ok ? a.o.campos.map((c, i) => f.querySelector(`[data-avc="${i}"]`).value) : null;
  f.classList.add('saindo');
  setTimeout(() => { f.remove(); AV.aberto = null; a.res(r); if (ok && a.o.acao) a.o.acao(); avProximo(); }, 160);
}
const confirma = (t, x, op) => aviso(Object.assign({ ic: '❓', t, x, ok: 'Sim', nao: 'Cancelar' }, op || {}));
// botão "voltar" do Android: fecha o aviso ou a comemoração antes de sair da tela
window.paginasVoltar = function () {
  if (AV.aberto) { avFecha(false); return true; }
  const qz = document.querySelector('#qz [data-q=fecha]'); if (qz) { qz.click(); return true; }
  const c = document.getElementById('cel'); if (c) { c.querySelector('button') ? c.querySelector('button').click() : c.remove(); return true; }
  return false;
};

/* ============ Eventos ============ */
document.addEventListener('click', e => {
  const el = e.target.closest('[data-a]'); if (!el) return;
  const a = el.dataset.a, id = el.dataset.id, v = el.dataset.v;
  switch (a) {
    case 'nav': view = v; render(); window.scrollTo(0, 0); break;
    case 'filter': shelfFilter = v; render(); break;
    case 'goAdd': view = 'shelf'; render(); openBook(); break;
    case 'editbook': openBook(id); break;
    case 'delbook': deleteBook(id); break;
    case 'startbook': startBook(id); break;
    case 'finishbook': finishBook(id); break;
    case 'review': openFinish(id); break;
    case 'dellog': deleteLog(id); break;
    case 'qmin': draft.minutes = v; render(); break;
    case 'rest': state.rests.push(todayStr()); commit(); toast('Dia de descanso registrado.'); break;
    case 'closeDlg': dlg.close(); break;
    case 'rate': {
      const ta = dlg.querySelector('textarea'); if (ta) fin.note = ta.value;
      fin.rating = fin.rating === Number(v) ? 0 : Number(v); renderFinish(); break;
    }
    case 'tstart': timer.running = true; timer.startedAt = Date.now(); saveTimer(); render(); break;
    case 'tpause': timer.acc = elapsed(); timer.running = false; saveTimer(); render(); break;
    case 'treset': timer = { running: false, startedAt: 0, acc: 0 }; saveTimer(); render(); break;
    case 'tfinish': {
      draft.minutes = String(Math.max(1, Math.round(elapsed() / 60000)));
      timer = { running: false, startedAt: 0, acc: 0 }; saveTimer(); render();
      const p = $('#fPages'); if (p) p.focus();
      break;
    }
    case 'export': exportData(); break;
    case 'wipe':
      confirma('Apagar todos os seus dados?', 'Todos os livros, registros e configurações deste aparelho serão apagados. Isso não pode ser desfeito.', { ic: '⚠️', ok: 'Apagar tudo', perigo: true }).then(ok => {
        if (ok) { state = defaults(); draft = { bookId: '', pages: '', minutes: '' }; commit(); toast('Dados apagados.'); }
      });
      break;
  }
});
document.addEventListener('input', e => {
  const k = e.target.dataset && e.target.dataset.draft;
  if (k) draft[k] = e.target.value;
});
document.addEventListener('change', e => {
  const t = e.target;
  if (t.dataset.draft) draft[t.dataset.draft] = t.value;
  if (t.dataset.set) {
    const k = t.dataset.set; let v = t.value;
    if (['dailyGoal', 'yearGoal', 'restPerWeek'].includes(k)) {
      v = Math.max(k === 'dailyGoal' ? 1 : 0, parseInt(v) || 0);
      if (k === 'restPerWeek') v = Math.min(3, v);
    }
    state.settings[k] = v;
    if ((k === 'dailyGoal' || k === 'goalType') && state.trilha && state.trilha.metaAuto) {
      state.trilha.metaAuto = false;
      toast('Meta personalizada. Para a Trilha voltar a ajustar sua meta, toque em "Usar meta da trilha" na aba Trilha.');
    }
    if (k === 'reminder' && v && 'Notification' in window && Notification.permission === 'default') Notification.requestPermission();
    commit();
  }
  if (t.id === 'importFile' && t.files[0]) importData(t.files[0]);
});
document.addEventListener('submit', e => {
  e.preventDefault();
  const f = e.target;
  if (f.id === 'logForm') addLog();
  else if (f.id === 'bookForm') saveBook(f);
  else if (f.id === 'finForm') {
    const b = state.books.find(x => x.id === fin.id);
    if (b) { b.rating = fin.rating; b.note = f.querySelector('textarea').value.trim(); }
    dlg.close(); commit(); toast('Resenha salva.');
  }
});

</script>
<script>
/* ====================================================================
   PARTE 2: programa em janela, biblioteca virtual, gostos, recomendações e leitor
   ==================================================================== */
const API = { token: '__TOKEN__' };
const APP = { versao: '__VERSAO__', repo: '__REPO__', plat: '__PLAT__' };
if (APP.repo.charAt(0) === '_') APP.repo = '';
const IS_APP = /^https?:$/.test(location.protocol) && API.token.charAt(0) !== '_';
let loadFailed = false, saveT = null, pendingSave = null;

// tempo limite de cada tipo de pedido: nada fica "carregando" para sempre
function apiTempo(path) {
  if (/^\/api\/(remote|catalog|cover)/.test(path)) return 25000;   // buscas nas bibliotecas
  if (/^\/api\/(book|ai|atualizar|google)/.test(path)) return 150000; // baixar livro, IA, atualização, conta Google
  return 60000;
}
async function api(path, opts) {
  if (!IS_APP) throw new Error('A biblioteca só funciona dentro do programa Paginas.bat (e precisa de internet para baixar livros novos).');
  const url = path + (path.includes('?') ? '&' : '?') + 't=' + API.token;
  opts = Object.assign({}, opts || {});
  const externo = /^\/api\/(remote|catalog|cover|book|ai)/.test(path);
  if (externo && navigator.onLine === false) throw new Error('Sem conexão com a internet.');
  const ctl = typeof AbortController === 'function' && !opts.signal && !opts.keepalive ? new AbortController() : null;
  const tempo = opts.tempo || apiTempo(path); delete opts.tempo;
  let estourou = false;
  const timer = ctl ? setTimeout(() => { estourou = true; ctl.abort(); }, tempo) : 0;
  if (ctl) opts.signal = ctl.signal;
  let r;
  try { r = await fetch(url, opts); }
  catch (e) {
    if (estourou) throw new Error(externo ? 'A biblioteca demorou demais para responder.' : 'O Páginas demorou demais para responder.');
    if (externo && navigator.onLine === false) throw new Error('Sem conexão com a internet.');
    throw new Error('O programa parou de responder. Feche e abra de novo.');
  } finally { clearTimeout(timer); }
  if (!r.ok) {
    let m = '';
    try { m = (await r.json()).error; } catch (e) {}
    throw new Error(m || ('Erro ' + r.status + ' (sem internet ou serviço fora do ar?)'));
  }
  return r;
}

/* ---------- salvamento em disco ---------- */
function diskSave(s) { if (loadFailed) return; pendingSave = s; clearTimeout(saveT); saveT = setTimeout(flushSave, 400); }
/* Salva no disco. Se falhar (no celular o Android pausa o app em segundo plano), NÃO perde os dados:
   guarda de novo para tentar outra vez em silêncio, e só avisa se continuar falhando. */
let saveFalhas = 0, saveVoando = null;
function flushSave(op) {
  op = op || {};
  clearTimeout(saveT);
  if (!IS_APP) return Promise.resolve(true);
  if (!pendingSave) return saveVoando || Promise.resolve(true);
  // um de cada vez: se outro salvamento está a caminho, espera ele (senão o antigo poderia chegar depois e apagar o novo)
  if (saveVoando) return saveVoando.catch(() => {}).then(() => flushSave(op));
  const s = pendingSave; pendingSave = null;
  const body = JSON.stringify(s);
  // keepalive só ao sair: o navegador limita a 64 KB somando os pedidos em andamento, e passar disso dá erro
  const p = api('/api/save', { method: 'POST', body, keepalive: !!op.saindo && body.length < 60000 })
    .then(() => { saveFalhas = 0; return true; })
    .catch(e => {
      if (!pendingSave) pendingSave = s;
      saveFalhas++;
      if (document.visibilityState === 'visible') {
        if (saveFalhas <= 4) saveT = setTimeout(flushSave, 1200 * saveFalhas);
        else aviso({ ic: '💾', t: 'Não estou conseguindo salvar', x: 'Suas leituras continuam guardadas aqui na tela, mas não consegui gravar no aparelho (' + e.message + '). Vou tentar de novo sozinho; se continuar, feche e abra o Páginas.', ok: 'Tentar agora', acao: () => { saveFalhas = 0; flushSave(); } });
      }
      if (op.lancar) throw e;
      return false;
    })
    .finally(() => { if (saveVoando === p) saveVoando = null; });
  saveVoando = p;
  return p;
}
// voltou para a tela: termina o que ficou sem salvar enquanto o app estava pausado
document.addEventListener('visibilitychange', () => { if (document.visibilityState === 'visible' && pendingSave) { saveFalhas = 0; setTimeout(flushSave, 600); } });
window.paginasSalvar = () => { try { flushSave({ saindo: true }); } catch (e) {} };
const _origSave = Store.save;
Store.save = function (s) {
  const quiet = !!(window.Sync && Sync.quiet);
  if (IS_APP && !quiet) s.mod = Date.now();  // hora da última mudança (sincronização com a conta Google)
  const ok = _origSave.call(Store, s);
  if (IS_APP) { diskSave(s); if (window.Sync && !quiet) Sync.later(); return true; }
  return ok;
};

/* ---------- gostos ---------- */
const GENRES = [
  { id: 'romance', label: 'Romance', topic: 'love stories' },
  { id: 'adventure', label: 'Aventura', topic: 'adventure' },
  { id: 'mystery', label: 'Mistério e policial', topic: 'detective' },
  { id: 'scifi', label: 'Ficção científica', topic: 'science fiction' },
  { id: 'fantasy', label: 'Fantasia', topic: 'fantasy' },
  { id: 'horror', label: 'Terror e gótico', topic: 'horror' },
  { id: 'classics', label: 'Clássicos mais lidos', topic: '' },
  { id: 'philosophy', label: 'Filosofia', topic: 'philosophy' },
  { id: 'history', label: 'História', topic: 'history' },
  { id: 'poetry', label: 'Poesia', topic: 'poetry' },
  { id: 'drama', label: 'Teatro', topic: 'drama' },
  { id: 'humor', label: 'Humor e sátira', topic: 'humor' },
  { id: 'children', label: 'Infantil e juvenil', topic: 'children' },
  { id: 'biography', label: 'Biografias', topic: 'biography' },
  { id: 'science', label: 'Ciência e natureza', topic: 'science' }
];
const LANGS = [
  { id: 'pt', label: 'Português' }, { id: 'en', label: 'English' },
  { id: 'es', label: 'Español' }, { id: 'fr', label: 'Français' }
];
const genreLabel = id => (GENRES.find(g => g.id === id) || {}).label;
const userLangs = () => (state.profile && state.profile.langs && state.profile.langs.length) ? state.profile.langs : ['pt'];
const shuffle = a => { a = a.slice(); for (let i = a.length - 1; i > 0; i--) { const j = Math.floor(Math.random() * (i + 1)); [a[i], a[j]] = [a[j], a[i]]; } return a; };

/* ---------- catálogo (Projeto Gutenberg via Gutendex) ---------- */
const GCACHE = {};
function niceAuthor(n) {
  if (!n) return 'Autor desconhecido';
  const p = n.split(', ');
  return p.length >= 2 ? (p.slice(1).join(' ') + ' ' + p[0]).trim() : n;
}
function normBook(g) {
  const f = g.formats || {};
  const keys = Object.keys(f).filter(k => k.indexOf('text/plain') === 0);
  const pref = keys.find(k => /utf-8/i.test(k)) || keys[0];
  let textUrl = pref ? f[pref] : '';
  if (/\.zip$/i.test(textUrl)) textUrl = '';
  const b = {
    gid: g.id,
    title: String(g.title || 'Sem título').replace(/\s+/g, ' ').trim(),
    author: niceAuthor(g.authors && g.authors[0] && g.authors[0].name),
    lang: (g.languages || [])[0] || '',
    downloads: g.download_count || 0,
    textUrl,
    cover: f['image/jpeg'] || ''
  };
  GCACHE[b.gid] = b;
  return b;
}
async function gutendex(params) {
  const sp = new URLSearchParams();
  Object.keys(params).forEach(k => { if (params[k] !== undefined && params[k] !== '') sp.set(k, params[k]); });
  const r = await api('/api/catalog?' + sp.toString());
  return r.json();
}
async function fetchList(params) {
  const data = await gutendex(params);
  return (data.results || []).map(normBook).filter(b => b.textUrl);
}

/* ---------- outras bibliotecas gratuitas: Wikisource e Internet Archive ---------- */
const WS_LANGS = { pt: 1, en: 1, es: 1, fr: 1, it: 1, de: 1 };
const IA_LANG = { pt: 'por', en: 'eng', es: 'spa', fr: 'fre', it: 'ita', de: 'ger' };
const IA_LANG_VOLTA = { por: 'pt', portuguese: 'pt', eng: 'en', english: 'en', spa: 'es', spanish: 'es', fre: 'fr', fra: 'fr', french: 'fr', ita: 'it', italian: 'it', ger: 'de', deu: 'de', german: 'de' };
const FONTE_NOME = { wikisource: 'Wikisource', archive: 'Internet Archive', openlibrary: 'Open Library', standard: 'Standard Ebooks', '': 'Gutenberg' };
async function remoto(url) { return (await api('/api/remote?u=' + encodeURIComponent(url))).json(); }
async function remotoTexto(url) { return (await api('/api/remote?u=' + encodeURIComponent(url))).text(); }
function langsBusca() {
  const l = lib.lang === 'mine' ? userLangs() : (lib.lang ? [lib.lang] : ['pt', 'en', 'es']);
  return l.length ? l : ['pt'];
}
const umTexto = v => Array.isArray(v) ? v[0] : (v || '');
function hashCurto(s) { let h = 5381; for (let i = 0; i < s.length; i++) h = ((h * 33) ^ s.charCodeAt(i)) >>> 0; return h.toString(36); }
function autorDoCabecalho(wt) {
  wt = String(wt || '').slice(0, 6000);
  let m = wt.match(/\|\s*(?:autor|author|auteur|autore|autor_nome)\s*=\s*(?:\[\[\s*(?:Autor|Author|Auteur|Autore)\s*:\s*)?([^|\]\n}]+)/i)
    || wt.match(/\[\[\s*(?:Autor|Author|Auteur|Autore)\s*:\s*([^|\]]+)/i);
  if (m) return m[1].trim();
  // páginas com digitalização (<pages index=...>) só trazem o autor numa categoria com o nome dele
  return autorDaCategoria(wt);
}
function autorDaCategoria(wt) {
  const gen = /^(obras|romances?|contos?|poesias?|poemas?|livros?|textos?|literatura|dom[ií]nio|p[aá]ginas|teatro|cr[oô]nicas?|ensaios?|works|novels?|poems?|plays?|texts?|books?|categoria|portal|pd|ps|\d)/i;
  for (const c of String(wt).matchAll(/\[\[\s*(?:Categoria|Category|Catégorie|Categoría)\s*:\s*([^|\]]+)/gi)) {
    const n = c[1].trim();
    if (gen.test(n) || /\d/.test(n)) continue;
    const w = n.split(/\s+/);
    if (w.length >= 2 && w.length <= 6 && w.every(x => /^(\p{Lu}[\p{L}.'’-]*|de|da|do|dos|das|e|von|van|del|la|le|of)$/u.test(x))) return n;
  }
  return '';
}
async function buscaWikisource(q, langs) {
  const out = [];
  await Promise.all(langs.filter(l => WS_LANGS[l]).slice(0, 3).map(async l => {
    const base = `https://${l}.wikisource.org/w/api.php`;
    const j = await remoto(`${base}?action=query&format=json&list=search&srnamespace=0&srlimit=30&srprop=&srsearch=${encodeURIComponent(q)}`);
    const titulos = ((j.query && j.query.search) || []).map(x => x.title).filter(t => !t.includes('/')).slice(0, 12);
    if (!titulos.length) return;
    let autores = Object.create(null);
    try {
      const k = await remoto(`${base}?action=query&format=json&prop=revisions&rvprop=content&rvslots=main&titles=${encodeURIComponent(titulos.join('|'))}`);
      for (const pg of Object.values((k.query && k.query.pages) || {})) {
        const rv = pg.revisions && pg.revisions[0];
        const wt = rv && (rv.slots ? (rv.slots.main['*'] || rv.slots.main.content) : rv['*']);
        autores[pg.title] = autorDoCabecalho(wt);
      }
    } catch (e) {}
    for (const t of titulos) {
      const b = { gid: 'ws:' + l + ':' + hashCurto(t), title: t, author: autores[t] || '', lang: l, downloads: 0, textUrl: '', cover: '', fonte: 'wikisource', ws: { lang: l, title: t } };
      GCACHE[b.gid] = b; out.push(b);
    }
  }));
  return out;
}
async function buscaArchive(q, langs) {
  const limpo = q.replace(/[()[\]{}:"\\/^~*?!+\-]/g, ' ').trim();
  if (!limpo) return [];
  const L = langs.map(l => IA_LANG[l]).filter(Boolean);
  const query = `(title:(${limpo}) OR creator:(${limpo})) AND mediatype:texts` + (L.length ? ` AND language:(${L.join(' OR ')})` : '') +
    ' AND NOT collection:(inlibrary OR printdisabled OR lendinglibrary OR gutenberg)';
  const u = 'https://archive.org/advancedsearch.php?q=' + encodeURIComponent(query) +
    '&fl[]=identifier&fl[]=title&fl[]=creator&fl[]=language&fl[]=downloads&fl[]=year&rows=24&page=1&sort[]=downloads+desc&output=json';
  const j = await remoto(u);
  return ((j.response && j.response.docs) || []).filter(d => d.identifier && d.title).map(d => {
    const lg = String(umTexto(d.language)).toLowerCase();
    const b = { gid: 'ia:' + d.identifier, title: umTexto(d.title), author: umTexto(d.creator), lang: IA_LANG_VOLTA[lg] || (lg.length <= 3 ? lg.slice(0, 2) : ''), downloads: d.downloads || 0,
      textUrl: '', cover: 'https://archive.org/services/img/' + encodeURIComponent(d.identifier), fonte: 'archive', ia: d.identifier, ano: d.year || '' };
    GCACHE[b.gid] = b; return b;
  });
}
/* Open Library: catálogo enorme; só entram os livros com o escaneamento livre (domínio público) no Internet Archive */
async function buscaOpenLibrary(q, langs) {
  const limpo = q.replace(/[()[\]{}:"\\/^~*?!+]/g, ' ').trim();
  if (!limpo) return [];
  const L = new Set(langs.map(l => IA_LANG[l]).filter(Boolean).concat(langs.includes('fr') ? ['fra'] : [], langs.includes('de') ? ['deu'] : []));
  const u = 'https://openlibrary.org/search.json?q=' + encodeURIComponent(limpo) +
    '&has_fulltext=true&fields=key,title,author_name,first_publish_year,ia,ebook_access,cover_i,language,public_scan_b&limit=60';
  const j = await remoto(u);
  const out = [];
  for (const d of (j.docs || [])) {
    const livre = d.ebook_access === 'public' || d.public_scan_b === true;
    if (!livre || !Array.isArray(d.ia) || !d.ia.length || !d.title) continue;
    const lg = (d.language || []).find(x => L.has(x)) || '';
    if (L.size && d.language && d.language.length && !lg) continue;
    const b = { gid: 'ia:' + d.ia[0], title: d.title, author: (d.author_name || []).slice(0, 2).join(', '), lang: IA_LANG_VOLTA[lg] || '', downloads: 0, textUrl: '',
      cover: d.cover_i ? 'https://covers.openlibrary.org/b/id/' + d.cover_i + '-M.jpg' : 'https://archive.org/services/img/' + encodeURIComponent(d.ia[0]),
      fonte: 'archive', rotulo: 'openlibrary', ia: d.ia[0], ano: d.first_publish_year || '' };
    if (!GCACHE[b.gid] || !GCACHE[b.gid].fonte) GCACHE[b.gid] = b;
    out.push(b);
    if (out.length >= 20) break;
  }
  return out;
}
/* Standard Ebooks: clássicos em inglês revisados com muito cuidado (texto limpo, sem erros de digitalização) */
async function buscaStandard(q, langs) {
  if (!langs.includes('en')) return [];
  const html = await remotoTexto('https://standardebooks.org/ebooks?query=' + encodeURIComponent(q.trim()) + '&per-page=24');
  const doc = new DOMParser().parseFromString(html, 'text/html');
  const out = [], vistos = new Set();
  doc.querySelectorAll('[typeof="schema:Book"][about^="/ebooks/"], li[about^="/ebooks/"]').forEach(li => {
    const cam = li.getAttribute('about').replace(/^\/ebooks\//, '').replace(/\/+$/, '');
    if (!cam || vistos.has(cam) || !/^[a-z0-9\-]+(\/[a-z0-9\-]+)+$/.test(cam)) return;
    vistos.add(cam);
    const nome = li.querySelector('[property="schema:name"]');
    const aut = li.querySelector('.author [property="schema:name"], .author, [property="schema:author"]');
    const img = li.querySelector('img');
    let capa = img ? (img.getAttribute('src') || '') : '';
    if (capa && capa.startsWith('/')) capa = 'https://standardebooks.org' + capa;
    const b = { gid: 'se:' + cam.replace(/\//g, '.'), title: nome ? nome.textContent.trim() : cam.split('/').pop().replace(/-/g, ' '), author: aut ? aut.textContent.trim().replace(/\s+/g, ' ') : '',
      lang: 'en', downloads: 0, textUrl: '', cover: /^https:\/\/standardebooks\.org\//.test(capa) ? capa : '', fonte: 'standard', se: cam };
    GCACHE[b.gid] = b; out.push(b);
  });
  return out;
}
async function textoStandard(cam) {
  const html = await remotoTexto('https://standardebooks.org/ebooks/' + cam + '/text/single-page');
  const doc = new DOMParser().parseFromString(html, 'text/html');
  doc.querySelectorAll('[epub\\:type~="titlepage"], [epub\\:type~="imprint"], [epub\\:type~="colophon"], [epub\\:type~="copyright-page"], [epub\\:type~="loi"], nav, header').forEach(e => e.remove());
  const raiz = doc.querySelector('main') || doc.body;
  return htmlParaTexto(raiz);
}
async function buscaExtras(q, langs) {
  const [ws, ia, ol, se] = await Promise.all([buscaWikisource(q, langs).catch(() => null), buscaArchive(q, langs).catch(() => null),
    buscaOpenLibrary(q, langs).catch(() => null), buscaStandard(q, langs).catch(() => null)]);
  // o mesmo livro do Internet Archive não aparece duas vezes
  const jaIA = new Set((ia || []).map(b => b.gid));
  return { ws, ia, ol: ol && ol.filter(b => !jaIA.has(b.gid)), se };
}

/* texto completo de um livro da Wikisource: junta os capítulos na ordem do sumário */
function htmlParaTexto(raiz) {
  raiz.querySelectorAll('style, script, sup, .reference, .references, .mw-editsection, .noprint, .ws-noexport, .navbox, .metadata, #toc, .toc, .mw-empty-elt, [class*="header"], [id*="header"], [class*="cabecalho"], [class*="naveg"], .ws-pagenum, .pagenum, .ws-summary').forEach(e => e.remove());
  raiz.querySelectorAll('br').forEach(e => e.replaceWith('\n'));
  raiz.querySelectorAll('h1, h2, h3, h4, h5, h6').forEach(e => { e.textContent = '\n\n' + e.textContent.trim().toUpperCase() + '\n\n'; });
  raiz.querySelectorAll('p, div, li, dd, dt, blockquote, tr, pre').forEach(e => e.append('\n\n'));
  return raiz.textContent.replace(/[ \t ]+\n/g, '\n').replace(/\n{3,}/g, '\n\n').trim();
}
async function paginaWikisource(lang, titulo) {
  const j = await remoto(`https://${lang}.wikisource.org/w/api.php?action=parse&format=json&prop=text&disableeditsection=1&redirects=1&page=${encodeURIComponent(titulo)}`);
  if (!j.parse) throw new Error('Não encontrei este livro na Wikisource.');
  const html = j.parse.text['*'] || j.parse.text;
  return { doc: new DOMParser().parseFromString('<div id="r">' + html + '</div>', 'text/html'), titulo: j.parse.title || titulo };
}
async function textoWikisource(ws, aviso) {
  const { doc, titulo } = await paginaWikisource(ws.lang, ws.title);
  const pref = '/wiki/' + titulo.replace(/ /g, '_') + '/';
  const caps = [], vistos = new Set();
  doc.querySelectorAll('#r a[href]').forEach(a => {
    let h = a.getAttribute('href') || '';
    try { h = decodeURIComponent(h); } catch (e) {}
    h = h.split('#')[0];
    if (h.startsWith(pref) && !vistos.has(h)) { vistos.add(h); caps.push({ t: h.slice(6).replace(/_/g, ' '), nome: a.textContent.trim() }); }
  });
  if (caps.length < 2) return htmlParaTexto(doc.getElementById('r'));
  const partes = new Array(caps.length);
  let feitos = 0;
  for (let i = 0; i < caps.length; i += 4) {
    await Promise.all(caps.slice(i, i + 4).map(async (c, k) => {
      try {
        const p = await paginaWikisource(ws.lang, c.t);
        const tx = htmlParaTexto(p.doc.getElementById('r'));
        const nome = (c.nome || c.t.split('/').pop()).toUpperCase();
        partes[i + k] = (tx.slice(0, 200).toUpperCase().includes(nome.slice(0, 30)) ? '' : nome + '\n\n') + tx;
      } catch (e) { partes[i + k] = ''; }
      feitos++;
      if (aviso) aviso(`Juntando os capítulos da Wikisource… ${feitos} de ${caps.length}`);
    }));
  }
  return partes.filter(Boolean).join('\n\n\n');
}
/* Internet Archive: acha o arquivo de texto (só de itens livres) */
async function urlTextoArchive(id) {
  const m = await remoto('https://archive.org/metadata/' + encodeURIComponent(id));
  const md = m.metadata || {};
  if (m.is_dark || String(md['access-restricted-item']) === 'true') throw new Error('Este livro do Internet Archive só pode ser emprestado no site deles; o texto não é livre para ler aqui.');
  const fs = m.files || [];
  const f = fs.find(x => /_djvu\.txt$/i.test(x.name)) || fs.find(x => x.format === 'DjVuTXT') || fs.find(x => /\.txt$/i.test(x.name) && !/(_meta|_files|_reviews|_chocr|_hocr)/i.test(x.name));
  if (!f) throw new Error('Este item do Internet Archive não tem o texto digitalizado para ler.');
  return 'https://archive.org/download/' + encodeURIComponent(id) + '/' + f.name.split('/').map(encodeURIComponent).join('/');
}
function limpaOCR(t) {
  return t.replace(/\r\n?/g, '\n')
    .replace(/([A-Za-zÀ-ÿ])[-¬]\n[ \t]*([a-zà-ÿ])/g, '$1$2')
    .split('\n').filter(l => !/^\s*([0-9]{1,4}|[ivxlcdm]{1,7})\s*$/i.test(l)).join('\n')
    .replace(/\n{3,}/g, '\n\n');
}
async function livroCache(gid) {
  const r = await fetch('/api/book?gid=' + encodeURIComponent(gid) + '&t=' + API.token);
  return r.ok ? r.text() : null;
}
async function textoDoLivro(b, aviso) {
  if (!b.fonte || /^[0-9]+$/.test(String(b.gid))) {
    return (await api('/api/book?gid=' + b.gid + '&u=' + encodeURIComponent(b.textUrl || ''))).text();
  }
  const ja = await livroCache(b.gid);
  if (ja) return ja;
  if (b.fonte === 'wikisource') {
    const t = await textoWikisource(b.ws, aviso);
    if (!t || t.length < 300) throw new Error('A Wikisource não trouxe o texto deste livro.');
    try { await api('/api/book?gid=' + encodeURIComponent(b.gid), { method: 'POST', headers: { 'Content-Type': 'text/plain; charset=utf-8' }, body: t }); } catch (e) {}
    return t;
  }
  if (b.fonte === 'standard') {
    const t = await textoStandard(b.se || String(b.gid).slice(3).replace(/\./g, '/'));
    if (!t || t.length < 300) throw new Error('A Standard Ebooks não trouxe o texto deste livro.');
    try { await api('/api/book?gid=' + encodeURIComponent(b.gid), { method: 'POST', headers: { 'Content-Type': 'text/plain; charset=utf-8' }, body: t }); } catch (e) {}
    return t;
  }
  if (b.fonte === 'archive') {
    const u = await urlTextoArchive(b.ia);
    return (await api('/api/book?gid=' + encodeURIComponent(b.gid) + '&u=' + encodeURIComponent(u))).text();
  }
  throw new Error('Não sei de onde baixar este livro.');
}

/* ---------- ortografia atual (livros em português escritos antes das reformas de 1911/1943) ---------- */
const ORTO_PALAVRA = {
  'elle': 'ele', 'ella': 'ela', 'elles': 'eles', 'ellas': 'elas', 'aquelle': 'aquele', 'aquella': 'aquela', 'aquelles': 'aqueles', 'aquellas': 'aquelas', 'aquillo': 'aquilo',
  "d'elle": 'dele', "d'ella": 'dela', "d'elles": 'deles', "d'ellas": 'delas', "n'elle": 'nele', "n'ella": 'nela', "n'elles": 'neles', "n'ellas": 'nelas',
  "d'aquelle": 'daquele', "d'aquella": 'daquela', "d'aquelles": 'daqueles', "d'aquellas": 'daquelas', "d'aquillo": 'daquilo', "n'aquelle": 'naquele', "n'aquella": 'naquela', "n'aquillo": 'naquilo',
  "d'este": 'deste', "d'esta": 'desta', "d'estes": 'destes', "d'estas": 'destas', "d'esse": 'desse', "d'essa": 'dessa', "d'esses": 'desses', "d'essas": 'dessas', "d'isto": 'disto', "d'isso": 'disso',
  "n'este": 'neste', "n'esta": 'nesta', "n'estes": 'nestes', "n'estas": 'nestas', "n'esse": 'nesse', "n'essa": 'nessa', "n'esses": 'nesses', "n'essas": 'nessas', "n'isto": 'nisto', "n'isso": 'nisso',
  "n'um": 'num', "n'uma": 'numa', "n'uns": 'nuns', "n'umas": 'numas', "d'um": 'de um', "d'uma": 'de uma', "d'uns": 'de uns', "d'umas": 'de umas', "d'ahi": 'daí', "d'aqui": 'daqui', "d'ali": 'dali', "d'alli": 'dali', "d'onde": 'donde', "d'outro": 'de outro', "d'outra": 'de outra', "d'outros": 'de outros', "d'outras": 'de outras', "d'elle": 'dele',
  'ha': 'há', 'á': 'à', 'ás': 'às', 'hontem': 'ontem', 'pae': 'pai', 'paes': 'pais', 'mãi': 'mãe', 'mãis': 'mães', 'sómente': 'somente', 'emfim': 'enfim', 'emquanto': 'enquanto', 'comtudo': 'contudo', 'comquanto': 'conquanto',
  'tambem': 'também', 'alguem': 'alguém', 'ninguem': 'ninguém', 'alem': 'além', 'aquem': 'aquém', 'porem': 'porém', 'armazem': 'armazém', 'vintem': 'vintém', 'desdem': 'desdém',
  'portuguez': 'português', 'portugueza': 'portuguesa', 'portuguezes': 'portugueses', 'portuguezas': 'portuguesas', 'inglez': 'inglês', 'ingleza': 'inglesa', 'inglezes': 'ingleses', 'francez': 'francês', 'franceza': 'francesa', 'francezes': 'franceses', 'hollandez': 'holandês',
  'mez': 'mês', 'mezes': 'meses', 'paiz': 'país', 'paizes': 'países', 'atraz': 'atrás', 'quiz': 'quis', 'puz': 'pus', 'poz': 'pôs', 'quizesse': 'quisesse', 'quizer': 'quiser', 'quizeram': 'quiseram', 'puzesse': 'pusesse', 'puzer': 'puser', 'luiz': 'luís', 'thereza': 'teresa', 'izabel': 'isabel',
  'princeza': 'princesa', 'princezas': 'princesas', 'duqueza': 'duquesa', 'condeza': 'condessa', 'baroneza': 'baronesa', 'marqueza': 'marquesa', 'marquez': 'marquês', 'defeza': 'defesa', 'despeza': 'despesa', 'empreza': 'empresa', 'emprezas': 'empresas', 'surpreza': 'surpresa', 'camponeza': 'camponesa', 'burguez': 'burguês', 'cortez': 'cortês', 'brazil': 'brasil',
  'caracter': 'caráter', 'cahir': 'cair', 'sahir': 'sair', 'trahir': 'trair', 'sahiu': 'saiu', 'cahiu': 'caiu', 'sahida': 'saída', 'cahida': 'caída', 'sahe': 'sai', 'cahe': 'cai', 'comprehender': 'compreender', 'comprehendeu': 'compreendeu', 'prohibir': 'proibir', 'prohibido': 'proibido', 'vehemente': 'veemente',
  'êste': 'este', 'êsse': 'esse', 'êle': 'ele', 'aquêle': 'aquele', 'fôra': 'fora', 'fôsse': 'fosse', 'fôram': 'foram', 'sôbre': 'sobre', 'dôr': 'dor', 'côr': 'cor', 'côres': 'cores', 'êsses': 'esses', 'êstes': 'estes', 'êles': 'eles',
  'tecnica': 'técnica', 'maquina': 'máquina', 'maquinas': 'máquinas', 'aza': 'asa', 'azas': 'asas', 'cousa': 'coisa', 'cousas': 'coisas', 'dous': 'dois', 'oiro': 'ouro', 'loiro': 'louro'
};
// pedaços de palavras (aplicados antes das regras de letras)
const ORTO_TRECHO = [
  [/^brazil/, 'brasil'], [/^sciencia/, 'ciencia'], [/^scien/, 'cien'], [/^scena/, 'cena'], [/^scen/, 'cen'], [/^augment/, 'aument'], [/^(somn|outomn)o/, (m, a) => a === 'somn' ? 'sono' : 'outono'], [/^column/, 'colun'], [/^solemn/, 'solen'], [/^damn/, 'dan'], [/^condemn/, 'conden'], [/^hymn/, 'hin'],
  [/^(effect|affect|afect|direct|exact|object|project|traject|dialect|adject|correct|collect|select|protect|architect|redact|construct|instruct|destruct|inspect(?=or))/, m => m.replace(/ct$/, 't')],
  [/^(acto|actos|actual|actuaes|actualmente|activ|actriz|acção|acções|reacção|direcção|protecção|correcção|collecção|selecção|redacção|facto|factos)/, m => m.replace('ct', 't').replace('cç', 'ç')],
  [/^(escript|baptis|prompt|assumpt|septemb|adopt|egypt)/, m => ({ escript: 'escrit', baptis: 'batis', prompt: 'pront', assumpt: 'assunt', septemb: 'setemb', adopt: 'adot', egypt: 'egit' })[m]],
  [/^chr/, 'cr'], [/^monarch/, 'monarqu'], [/^archi/, 'arqui'], [/^orchest/, 'orquest'], [/^chaos/, 'caos'], [/^melanchol/, 'melancol'], [/^chim/, 'quim'], [/^machin/, 'maquin'], [/^echo/, 'eco'], [/^technic/, 'tecnic'],
  [/^hombro/, 'ombro'], [/^humid/, 'umid'], [/^herva/, 'erva'], [/^circum(?=[bcdfgjklmpqrstvxz])/, 'circun']
];
// acentos que a grafia antiga não usava (só palavras sem ambiguidade)
const ORTO_ACENTO = {};
('história histórias glória glórias memória memórias vitória vitórias lágrima lágrimas página páginas sábado sábados último última últimos últimas único única únicos únicas ' +
 'público pública públicos públicas política políticas político políticos música músicas número números química técnica crônica crônicas lâmpada lâmpadas árvore árvores pássaro pássaros ' +
 'médico médica médicos rápido rápida rápidos rápidas próximo próxima próximos próximas espírito espíritos século séculos título títulos lógica matemática mágico mágica ' +
 'trágico trágica cômico cômica poético poética histórico histórica católico católica sólido sólida pálido pálida pálidos pálidas tímido tímida úmido úmida próprio própria próprios próprias ' +
 'necessário necessária necessários necessárias contrário contrária ordinário extraordinário extraordinária vários várias diário diária salário ciência ciências paciência experiência ' +
 'existência consciência essência inocência excelência violência aparência conveniência independência residência frequência eloquência diligência importância distância infância ' +
 'ignorância abundância circunstância circunstâncias constância elegância arrogância tolerância fácil fáceis difícil difíceis útil úteis inútil inúteis débil dócil fértil hábil ágil frágil ' +
 'móvel nível também véspera víbora cântico sílaba sílabas lâmina pérola pérolas cólera êxito ânimo ânimos ídolo ídolos índio índios ' +
 'máquina máquinas sábio sábios mísero mísera miséria misérias família famílias negócio negócios silêncio silêncios princípio princípios ofício ofícios edifício edifícios sacrifício ' +
 'notícia notícias polícia malícia justiça série séries espécie espécies superfície água águas régua tênue órfão órfã órgão órgãos sótão bênção ' +
 'ministério ministérios remédio remédios farmácia farmácias lírio lírios capítulo capítulos mistério mistérios império impérios comércio sítio sítios início exército exércitos ' +
 'lábio lábios parágrafo parágrafos pálpebra pálpebras cântaro sândalo âmbar mármore mármores ônix túmulo túmulos cálice cálices espátula pântano pântanos ' +
 'período períodos episódio episódios relógio relógios colégio colégios privilégio privilégios vício vícios cemitério oráculo milagre hóspede hóspedes lâmpada órbita gênio gênios')
  .split(' ').forEach(p => { const b = p.normalize('NFD').replace(/[̀-ͯ]/g, '').replace(/ç/g, 'ç'); if (b !== p) ORTO_ACENTO[b] = p; });
['justica', 'agua', 'aguas', 'magoa', 'magoas', 'regua', 'bencao', 'orgao', 'orgaos', 'orfao', 'orfa', 'sotao', 'tenue'].forEach(k => delete ORTO_ACENTO[k]);
Object.assign(ORTO_ACENTO, { 'agua': 'água', 'aguas': 'águas', 'orgão': 'órgão', 'orgãos': 'órgãos', 'orphão': 'órfão', 'orfão': 'órfão', 'benção': 'bênção', 'sotão': 'sótão' });
// só as palavras da própria lista (sem isso, palavras como "constructor" ou "valueOf" pegavam coisas internas do JavaScript)
const ortoTem = (m, k) => Object.prototype.hasOwnProperty.call(m, k) && typeof m[k] === 'string' ? m[k] : '';
function ortoPalavra(w) {
  const lw = w.toLowerCase();
  let r = ortoTem(ORTO_PALAVRA, lw);
  if (!r) {
    r = lw;
    for (const [re, sub] of ORTO_TRECHO) if (re.test(r)) { r = r.replace(re, sub); break; }
    r = r.replace(/ph/g, 'f').replace(/th/g, 't').replace(/rh/g, 'r').replace(/y/g, 'i')
      .replace(/([bdfglmnpt])\1/g, '$1').replace(/cc(?=[aouáóú])/g, 'c').replace(/cc(?=[eiéí])/g, 'c')
      .replace(/(^|[^aeiouáéíóúâêôãõ])c[cç](?=ão|ões)/g, '$1ç');
    r = r.replace(/([a-z])avel$/, '$1ável').replace(/([a-z])aveis$/, '$1áveis').replace(/([a-z])ivel$/, '$1ível').replace(/([a-z])iveis$/, '$1íveis');
    r = ortoTem(ORTO_ACENTO, r) || ortoTem(ORTO_PALAVRA, r) || r;
  }
  if (r === lw) return w;
  if (w === w.toUpperCase() && w.length > 1) return r.toUpperCase();
  if (w[0] === w[0].toUpperCase()) return r.charAt(0).toUpperCase() + r.slice(1);
  return r;
}
function modernizar(t) {
  return t.replace(/[A-Za-zÀ-ÿ]+(?:'[A-Za-zÀ-ÿ]+)?/g, w => {
    if (/[ç]/.test(w) && !/cç/i.test(w) && !/(ph|th|y|ll|mm|nn|tt|pp|ff|cc)/i.test(w)) return ortoTem(ORTO_PALAVRA, w.toLowerCase()) ? ortoPalavra(w) : w;
    return ortoPalavra(w);
  });
}
const ortoLigada = () => !state.prefs || state.prefs.orto !== false;
function livroEmPortugues(b, texto) {
  if (b.lang) return b.lang === 'pt';
  const amostra = texto.slice(2000, 12000).toLowerCase();
  return (amostra.match(/\b(que|não|para|uma|com|elle|ella)\b/g) || []).length > 60;
}

const shelfBook = gid => state.books.find(b => b.gid === gid);

function tile(g) {
  const sb = shelfBook(g.gid);
  const cover = `<div class="cover"><span>${esc(g.title)}</span>${g.cover ? `<img src="${esc(g.cover)}" alt="" loading="lazy" decoding="async" referrerpolicy="no-referrer" onerror="this.remove()">` : ''}</div>`;
  let act;
  if (!sb) act = `<button class="btn sm primary" data-x="readg" data-id="${g.gid}">Ler</button><button class="btn sm" data-x="addg" data-id="${g.gid}">+ Estante</button>`;
  else if (sb.status === 'finished') act = `<button class="btn sm" data-x="readg" data-id="${g.gid}">Reler</button>`;
  else act = `<button class="btn sm primary" data-x="readg" data-id="${g.gid}">${sb.currentPage > 0 ? 'Continuar' : 'Ler'}</button>${sb.status === 'want' ? '<span class="muted small">na estante</span>' : ''}`;
  return `<article class="tile">${cover}<div class="tt" title="${esc(g.title)}">${esc(g.title)}</div>
    <div class="au">${esc(g.author)}${g.lang ? `<span class="tag">${esc(g.lang.toUpperCase())}</span>` : ''}</div><div class="tact">${act}</div></article>`;
}

function addToShelf(g, status) {
  let b = shelfBook(g.gid);
  if (b) return b;
  b = { id: 'g' + g.gid, gid: g.gid, title: g.title, author: g.author, totalPages: 0, currentPage: 0, rp: 0,
    status, addedAt: new Date().toISOString(), finishedAt: null, rating: 0, note: '', textUrl: g.textUrl, lang: g.lang, fonte: g.fonte || undefined, ws: g.ws || undefined, ia: g.ia || undefined, se: g.se || undefined, cover: g.cover || undefined };
  state.books.push(b);
  return b;
}

/* ---------- aba Biblioteca ---------- */
const lib = { q: '', lang: 'mine', topic: '', page: 1, items: [], loading: false, error: '', hasMore: false, started: false };
async function libSearch(reset) {
  if (reset) { lib.page = 1; lib.items = []; }
  lib.loading = true; lib.error = ''; render();
  try {
    const params = { page: lib.page };
    if (lib.q.trim()) params.search = lib.q.trim();
    const langs = lib.lang === 'mine' ? userLangs().join(',') : lib.lang;
    if (langs) params.languages = langs;
    if (lib.topic) params.topic = lib.topic;
    if (lib.page === 1) {
      lib.extra = null;
      if (lib.q.trim()) {
        lib.extraLoading = true;
        const q = lib.q.trim();
        buscaExtras(q, langsBusca()).then(x => { if (lib.q.trim() === q) { lib.extra = x; lib.extraLoading = false; if (view === 'library') render(); } });
      }
    }
    let data = { results: [] };
    try { data = await gutendex(params); } catch (e) { if (!lib.q.trim()) throw e; lib.gutErro = e.message; }
    const items = (data.results || []).map(normBook).filter(b => b.textUrl);
    lib.items = lib.items.concat(items);
    lib.hasMore = !!data.next;
  } catch (e) { lib.error = e.message; }
  lib.loading = false; render();
}
function renderLibrary() {
  if (!lib.started) { lib.started = true; setTimeout(() => libSearch(true), 0); }
  const chips = GENRES.filter(g => g.topic).map(g => `<button class="gchip ${lib.topic === g.topic ? 'on' : ''}" data-x="libtopic" data-id="${esc(g.topic)}">${esc(g.label)}</button>`).join('');
  const langOpts = [['mine', 'Meus idiomas'], ['', 'Todos']].concat(LANGS.map(l => [l.id, l.label]))
    .map(([v, l]) => `<option value="${v}" ${lib.lang === v ? 'selected' : ''}>${l}</option>`).join('');
  return `
  <section class="card">
    <h2>Biblioteca virtual</h2>
    <p class="muted small" style="margin-top:0">Livros reais de domínio público, gratuitos para ler aqui dentro, de três bibliotecas: Projeto Gutenberg, Wikisource e Internet Archive. Seu progresso fica salvo.</p>
    <form id="libForm" class="row">
      <label style="flex:3">Buscar por título ou autor<input id="libQ" data-xin="libq" value="${esc(lib.q)}" placeholder="ex.: Machado de Assis, Dom Casmurro, Sherlock"></label>
      <label>Idioma<select data-xin="liblang">${langOpts}</select></label>
      <button class="btn primary" type="submit">Buscar</button>
    </form>
    <div class="gchips">${chips}</div>
  </section>
  ${lib.error ? `<div class="card empty">${esc(lib.error)}<br><br><button class="btn" data-x="libretry">Tentar de novo</button></div>` : ''}
  ${lib.q.trim() && (lib.items.length || lib.extra || lib.extraLoading) ? '<h3 class="fonteh">📘 Projeto Gutenberg</h3>' : ''}
  ${lib.items.length ? `<div class="bgrid">${lib.items.map(tile).join('')}</div>` : ''}
  ${lib.loading ? '<p class="empty">Carregando…</p>' : ''}
  ${!lib.loading && !lib.error && !lib.items.length ? `<div class="card empty">${lib.q.trim() ? 'Nada com essa busca no Projeto Gutenberg.' : 'Nenhum livro encontrado. Tente outra busca ou outro idioma.'}</div>` : ''}
  ${lib.hasMore && !lib.loading ? '<p class="center"><button class="btn" data-x="libmore">Carregar mais</button></p>' : ''}
  ${lib.q.trim() ? secaoExtra('📜 Wikisource', 'Textos revisados por voluntários; muitos clássicos brasileiros e portugueses.', lib.extra && lib.extra.ws) +
    secaoExtra('🏛️ Internet Archive', 'Livros digitalizados de bibliotecas do mundo todo. O texto vem do escaneamento das páginas e pode ter pequenos erros.', lib.extra && lib.extra.ia) : ''}`;
}
function secaoExtra(tit, desc, l) {
  if (lib.extraLoading) return `<h3 class="fonteh">${tit}</h3><p class="empty">Procurando…</p>`;
  if (!lib.extra) return '';
  if (l === null) return `<h3 class="fonteh">${tit}</h3><p class="muted small">Não consegui procurar nesta biblioteca agora.</p>`;
  return `<h3 class="fonteh">${tit}</h3><p class="muted small" style="margin:-.3rem 0 .6rem">${desc}</p>` + (l.length ? `<div class="bgrid">${l.map(tile).join('')}</div>` : '<p class="muted small">Nada encontrado aqui.</p>');
}

/* ---------- aba Para você (recomendados) ---------- */
const rec = { status: 'idle', sections: [], error: '', seed: 0 };
async function loadRec() {
  rec.status = 'loading'; rec.error = ''; render();
  try {
    const prof = state.profile || {};
    const langs = userLangs().join(',');
    const ids = (prof.genres && prof.genres.length) ? prof.genres : ['classics'];
    const gs = shuffle(ids.map(id => GENRES.find(g => g.id === id)).filter(Boolean)).slice(0, 5);
    const jobs = [];
    const run = (title, params) => {
      const withPage = rec.seed ? Object.assign({}, params, { page: 1 + Math.floor(Math.random() * 3) }) : params;
      return fetchList(withPage).catch(() => fetchList(params)).then(items => ({ title, items })).catch(() => ({ title, items: [], failed: true }));
    };
    gs.forEach(g => jobs.push(run(g.id === 'classics' ? 'Clássicos mais lidos no seu idioma' : 'Porque você gosta de ' + g.label, { languages: langs, topic: g.topic })));
    const fans = state.books.filter(b => b.status === 'finished' && b.rating >= 4 && b.author && b.gid);
    if (fans.length) { const f = shuffle(fans)[0]; jobs.push(run('Mais de ' + f.author + ', que você avaliou bem', { search: f.author, languages: langs })); }
    const results = await Promise.all(jobs);
    if (results.length && results.every(r => r.failed)) throw new Error('Não consegui buscar sugestões agora. Verifique a internet e tente de novo.');
    const seen = new Set();
    rec.sections = results.map(r => ({
      title: r.title,
      items: r.items.filter(b => { if (seen.has(b.gid)) return false; seen.add(b.gid); return true; }).slice(0, 8)
    })).filter(s => s.items.length);
    rec.status = 'done';
  } catch (e) { rec.error = e.message; rec.status = 'error'; }
  render();
}
function renderForYou() {
  if (rec.status === 'idle') { rec.status = 'loading'; setTimeout(loadRec, 0); }
  const p = state.profile || {};
  const gl = (p.genres || []).map(genreLabel).filter(Boolean).join(', ');
  return `
  <section class="card cont">
    <div><h2 style="margin:0">Para você</h2>
    <div class="muted small">${gl ? 'Com base nos seus gostos: ' + esc(gl) : 'Escolha seus gostos para sugestões melhores.'}</div></div>
    <div class="bookact"><button class="btn" data-x="recrefresh">Mostrar outras sugestões</button><button class="btn" data-x="retake">Mudar gostos</button></div>
  </section>
  ${rec.status === 'loading' ? '<p class="empty">Procurando livros para você…</p>' : ''}
  ${rec.status === 'error' ? `<div class="card empty">${esc(rec.error)}<br><br><button class="btn" data-x="recrefresh">Tentar de novo</button></div>` : ''}
  ${rec.status === 'done' && !rec.sections.length ? '<div class="card empty">Não encontrei sugestões para esses gostos e idiomas. Tente incluir outro idioma em “Mudar gostos”.</div>' : ''}
  ${rec.sections.map(s => `<h3 class="sechead">${esc(s.title)}</h3><div class="bgrid">${s.items.map(tile).join('')}</div>`).join('')}`;
}

/* ---------- início: continuar lendo ---------- */
function continueCard() {
  const name = state.profile && state.profile.name;
  const hello = name ? `<h2 class="hello">Olá, ${esc(name)}!</h2>` : '';
  const cur = state.books.filter(b => b.gid && b.status === 'reading').sort((a, b) => (b.lastRead || 0) - (a.lastRead || 0))[0];
  if (cur) {
    const pct = cur.totalPages ? Math.round(cur.currentPage / cur.totalPages * 100) : 0;
    return hello + `<section class="card cont"><div><div class="muted small">Continuar lendo</div><h3>${esc(cur.title)}</h3>
      <div class="muted small">${esc(cur.author)}${cur.totalPages ? ' · página ' + (cur.currentPage + 1) + ' de ' + cur.totalPages + ' (' + pct + '%)' : ''}</div></div>
      <button class="btn primary" data-x="read" data-id="${cur.id}">${cur.currentPage > 0 ? 'Continuar' : 'Começar'}</button></section>`;
  }
  return hello + `<section class="card cont"><div><h3>Escolha seu próximo livro</h3><div class="muted small">Veja sugestões feitas para os seus gostos e leia aqui dentro.</div></div>
    <button class="btn primary" data-x="go" data-v="foryou">Ver sugestões</button></section>`;
}

/* ---------- leitor ---------- */
const PAGE_CHARS = 1600;
function stripGutenberg(t) {
  t = t.replace(/\r\n?/g, '\n');
  const m = t.match(/\*\*\* ?START OF (?:THE|THIS) PROJECT GUTENBERG EBOOK[^\n]*\n/i);
  if (m) t = t.slice(m.index + m[0].length);
  const e = t.search(/\*\*\* ?END OF (?:THE|THIS) PROJECT GUTENBERG EBOOK/i);
  if (e >= 0) t = t.slice(0, e);
  return t.trim();
}
function paginate(text) {
  const paras = [];
  for (let p of text.split(/\n[ \t]*\n+/)) {
    p = p.replace(/ /g, ' ').trim();
    if (!p) continue;
    const lines = p.split('\n').map(l => l.trim()).filter(Boolean);
    if (!lines.length) continue;
    const avg = lines.reduce((a, l) => a + l.length, 0) / lines.length;
    let t = (lines.length > 1 && avg < 38) ? lines.join('\n') : lines.join(' ').replace(/\s{2,}/g, ' ');
    let h = t.length < 70 && /[A-ZÀ-Ý]/.test(t) && !/[a-zà-ÿ]/.test(t);
    if (/^## \S/.test(t)) { t = t.slice(3).trim(); h = true; }   // título de capítulo marcado (PDFs importados)
    if (t.length > 2600 && !h) {
      let rest = t;
      while (rest.length > 2000) {
        let cut = rest.lastIndexOf('. ', 1800);
        if (cut < 600) cut = rest.indexOf(' ', 1800);
        if (cut < 0) break;
        paras.push({ t: rest.slice(0, cut + 1).trim(), h: false });
        rest = rest.slice(cut + 1).trim();
      }
      if (rest) paras.push({ t: rest, h: false });
    } else paras.push({ t, h });
  }
  const pages = []; let cur = [], n = 0;
  for (const p of paras) {
    if (cur.length && ((p.h && n > PAGE_CHARS * 0.5) || n + p.t.length > PAGE_CHARS * 1.25)) { pages.push(cur); cur = []; n = 0; }
    cur.push(p); n += p.t.length;
    if (n >= PAGE_CHARS && !p.h) { pages.push(cur); cur = []; n = 0; }
  }
  if (cur.length) pages.push(cur);
  return pages;
}

let R = null;
const rprefs = () => Object.assign({ size: 19, theme: 'sepia' }, state.prefs || {});
function readerShell(inner, theme) {
  const el = $('#reader');
  const calmo = !el.hidden && el.classList.contains('calmo');  // virar a página com o teclado não traz as barras de volta
  el.className = 'reader th-' + (theme || rprefs().theme) + (calmo ? ' calmo' : '');
  el.hidden = false;
  el.innerHTML = inner;
  document.body.style.overflow = 'hidden';
}
function readerMsg(b, html) {
  readerShell(`<div class="rhead"><button class="btn sm" data-x="rclose">← Voltar</button><div class="rtitle">${esc(b.title)}</div></div><div class="rbody"><div class="rmsg">${html}</div></div>`);
}
async function openReader(id) {
  const b = state.books.find(x => x.id === id);
  if (!b || !b.gid) return;
  R = null;
  readerMsg(b, '<p>Preparando o livro… Na primeira vez ele é baixado e fica guardado no computador para ler offline depois.</p>');
  try {
    let texto = await textoDoLivro(b, msg => readerMsg(b, '<p>' + esc(msg) + '</p>'));
    texto = stripGutenberg(texto);
    if (b.fonte === 'archive') texto = limpaOCR(texto);
    const pages = paginate(texto);
    if (b.fonte !== 'pdf' && ortoLigada() && livroEmPortugues(b, texto)) for (const pg of pages) for (const x of pg) x.t = modernizar(x.t);
    if (!pages.length) throw new Error('Não consegui ler o texto deste livro.');
    b.totalPages = pages.length;
    let idx = Math.max(0, Math.min(pages.length - 1, b.rp != null ? b.rp : (b.currentPage || 0)));
    if (b.status === 'want') b.status = 'reading';
    b.rp = idx; b.currentPage = Math.min(b.status === 'finished' ? b.totalPages : idx, b.totalPages);
    b.lastRead = Date.now();
    R = { b, pages, idx, pagesAcc: 0, secs: 0, lastAct: Date.now(), lastFlush: Date.now(), wasMet: goalMet(todayStr()) };
    Store.save(state);
    renderPage();
  } catch (e) {
    readerMsg(b, `<p>${esc(e.message)}</p><p><button class="btn primary" data-x="rretry" data-id="${esc(id)}">Tentar de novo</button> <button class="btn" data-x="rclose">Voltar</button></p>`);
  }
}
function renderPage() {
  if (!R) return;
  const { b, pages, idx } = R, n = pages.length, pr = rprefs();
  const body = pageBody();
  const pct = Math.round((idx + 1) / n * 100);
  readerShell(`
    <div class="rhead">
      <button class="btn sm" data-x="rclose">← Voltar</button>
      <div class="rtitle">${esc(b.title)} <span style="font-weight:400;color:var(--rmut)">· ${esc(b.author)}</span></div>
      <button class="btn sm" data-x="rfont" data-v="-1" title="Diminuir letra">A−</button>
      <button class="btn sm" data-x="rfont" data-v="1" title="Aumentar letra">A+</button>
      <button class="btn sm" data-x="rtheme" title="Trocar tema">Tema</button>
      ${b.fonte !== 'pdf' && (b.lang === 'pt' || !b.lang) ? `<button class="btn sm ${ortoLigada() ? 'on' : ''}" data-g="orto" title="${ortoLigada() ? 'Mostrando a ortografia atual. Toque para ver a grafia original do livro' : 'Mostrando a grafia original. Toque para ver com a ortografia atual'}">Abc</button>` : ''}
      <button class="btn sm" data-x="hllist" title="Seus grifos neste livro">🖍 ${(b.hl || []).length}</button>
    </div>
    <div class="rbody" id="rbody"><article style="font-size:${pr.size}px">${body}</article></div>
    <div class="rfoot">
      <button class="btn" data-x="rprev" ${idx === 0 ? 'disabled' : ''}>←</button>
      <input type="range" id="rslider" min="0" max="${n - 1}" value="${idx}" aria-label="Posição no livro">
      <div class="rinfo">Página ${idx + 1} de ${n} · ${pct}%</div>
      <button class="btn primary" data-x="rnext">${idx === n - 1 ? 'Concluir livro' : '→'}</button>
    </div>`, pr.theme);
}
function goPage(n) {
  if (!R) return;
  n = Math.max(0, Math.min(R.pages.length - 1, n));
  if (n === R.idx) return;
  const d = n - R.idx;
  if (d > 0 && d <= 3) R.pagesAcc += d;
  R.idx = n; R.b.rp = n; R.b.lastRead = Date.now();
  if (R.b.status !== 'finished') R.b.currentPage = n;
  R.lastAct = Date.now();
  renderPage();
  Store.save(state);
}
function flushReading(final) {
  if (!R) return false;
  let min = Math.floor(R.secs / 60);
  if (final && min === 0 && R.secs >= 20) min = 1;
  const pg = R.pagesAcc;
  if (!min && !(final && pg)) return false;
  state.logs.push({ id: uid(), date: todayStr(), ts: Date.now(), bookId: R.b.id, pages: pg, minutes: min });
  _map = null;
  R.secs = Math.max(0, R.secs - min * 60); R.pagesAcc = 0; R.lastFlush = Date.now();
  Store.save(state);
  return true;
}
function closeReader(skipRender) {
  if (R) { flushReading(true); setTimeout(() => { if (window.Sync && GS.connected) Sync.push(); }, 600); }
  const met = R ? R.wasMet : true;
  R = null;
  const el = $('#reader'); el.hidden = true; el.innerHTML = '';
  document.body.style.overflow = '';
  Store.save(state); _map = null;
  if (!skipRender) { render(); if (!met && goalMet(todayStr())) toast('Meta de hoje concluída! 🔥'); }
}
setInterval(() => {
  if (!R) return;
  if (document.visibilityState === 'visible' && Date.now() - R.lastAct < 120000) R.secs++;
  if (Date.now() - R.lastFlush > 300000) flushReading(false);
}, 1000);
['keydown', 'click', 'mousemove', 'wheel', 'scroll'].forEach(ev => document.addEventListener(ev, () => { if (R) R.lastAct = Date.now(); }, true));

/* ---------- tela inicial de gostos ---------- */
let onb = { step: 0, name: '', genres: [], langs: ['pt'], goal: 15, freq: -1, conf: -1, plano: true, planoMexeu: false, lemb: '20:00' };
function renderOnb() {
  const s = onb.step;
  let h = `<div class="onbbox"><div class="onbbrand">Páginas</div><div class="onbdots">${[0, 1, 2, 3].map(i => `<i class="${i <= s ? 'on' : ''}"></i>`).join('')}</div>`;
  if (s === 0) {
    h += `<h1>Bem-vindo(a)!</h1><p>Vamos montar uma biblioteca com a sua cara. Leva menos de um minuto e você pode mudar tudo depois.</p>
      <label>Como posso te chamar? (opcional)<input id="onbName" data-xin="onbname" maxlength="40" value="${esc(onb.name)}"></label>`;
  } else if (s === 1) {
    const ch = (campo, l) => l.map(([v, t]) => `<button class="gchip ${onb[campo] === v ? 'on' : ''}" data-x="onbhab" data-v="${campo}" data-id="${v}">${t}</button>`).join('');
    h += `<h1>Como está a sua leitura hoje?</h1><p class="muted">Sem resposta certa: é só para o Páginas começar no ritmo certo para você.</p>
      <p style="margin:1rem 0 .4rem"><b>Com que frequência você lê?</b></p>
      <div class="gchips">${ch('freq', [[0, 'Não leio ou quase nunca'], [1, 'Algumas vezes por mês'], [2, 'Algumas vezes por semana'], [3, 'Todo dia']])}</div>
      <p style="margin:1.2rem 0 .4rem"><b>Como você se sente lendo um livro?</b></p>
      <div class="gchips">${ch('conf', [[0, 'Me canso rápido ou acho difícil'], [1, 'Leio tranquilo livros simples'], [2, 'Encaro clássicos e textos longos']])}</div>
      <label class="onbplano"><input type="checkbox" data-x="onbplano" ${onb.plano ? 'checked' : ''}><span><b>🧭 Quero uma Trilha do Leitor</b><br><small class="muted">Livros fáceis e curtos no começo, ficando mais ricos aos poucos, no seu ritmo. Fica numa aba própria.</small></span></label>`;
  } else if (s === 2) {
    h += `<h1>Do que você gosta de ler?</h1><p class="muted">Escolha quantos quiser. Isso define as sugestões da aba “Para você”.</p>
      <div class="gchips">${GENRES.map(g => `<button class="gchip ${onb.genres.includes(g.id) ? 'on' : ''}" data-x="onbgenre" data-id="${g.id}">${esc(g.label)}</button>`).join('')}</div>`;
  } else {
    h += `<h1>Últimos detalhes</h1><p class="muted">Em quais idiomas você lê?</p>
      <div class="gchips">${LANGS.map(l => `<button class="gchip ${onb.langs.includes(l.id) ? 'on' : ''}" data-x="onblang" data-id="${l.id}">${esc(l.label)}</button>`).join('')}</div>
      <p class="muted" style="margin-top:1.4rem">${onb.plano && onb.freq >= 0 && onb.conf >= 0 ? '🧭 Com a Trilha do Leitor, sua meta começa em <b>' + TR_DEGRAUS[nivelInicial(onb.freq, onb.conf)].min + ' minutos</b> e sobe sozinha, aos poucos, conforme você avança. Se preferir, escolha outra:' : 'Quanto tempo por dia você quer ler? Comece pequeno: o hábito vale mais que o volume.'}</p>
      <div class="gchips">${[5, 10, 15, 20, 30].map(m => `<button class="gchip ${onb.goal === m ? 'on' : ''}" data-x="onbgoal" data-id="${m}">${m} min</button>`).join('')}</div>
      <p class="muted" style="margin-top:1.4rem">Quer um lembrete para ler? Ele chega mesmo com o Páginas fechado e só aparece se você ainda não leu no dia.</p>
      <div class="gchips">${[['', 'Sem lembrete'], ['08:00', '08:00'], ['12:30', '12:30'], ['19:00', '19:00'], ['20:00', '20:00'], ['22:00', '22:00']].map(([v, t]) => `<button class="gchip ${onb.lemb === v ? 'on' : ''}" data-x="onblemb" data-id="${v}">${t}</button>`).join('')}</div>`;
  }
  h += `<div class="onbact"><div>${s > 0 ? '<button class="btn" data-x="onbback">Voltar</button>' : '<button class="btn" data-x="onbskip">Pular</button>'}</div>
    <button class="btn primary" data-x="onbnext">${s === 3 ? 'Concluir' : 'Continuar'}</button></div></div>`;
  return h;
}
function finishOnb() {
  state.profile = { name: onb.name.trim(), genres: onb.genres.slice(), langs: onb.langs.length ? onb.langs.slice() : ['pt'], createdAt: todayStr() };
  state.settings.goalType = 'minutes'; state.settings.dailyGoal = onb.goal;
  state.settings.reminder = onb.lemb || '';
  rec.status = 'idle'; rec.sections = []; rec.seed = 0;
  lib.started = false; lib.items = [];
  view = 'foryou';
  if (typeof trilhaDoOnb === 'function') trilhaDoOnb(onb);
  if (typeof aplicaLembrete === 'function') setTimeout(() => aplicaLembrete(false), 500);
  commit();
}

/* ---------- ajustes extras ---------- */
function settingsExtra() {
  const p = state.profile || {};
  const gl = (p.genres || []).map(genreLabel).filter(Boolean).join(', ') || 'nenhum';
  const ll = (p.langs || []).map(id => (LANGS.find(l => l.id === id) || {}).label).filter(Boolean).join(', ') || 'Português';
  return `<section class="card"><h2>Seus gostos</h2><p style="margin-top:0">Gêneros: ${esc(gl)}<br>Idiomas: ${esc(ll)}</p>
    <button class="btn" data-x="retake">Refazer as perguntas</button></section>`;
}

/* ---------- ligação com o app existente ---------- */
const VIEWS = { today: renderToday, foryou: renderForYou, library: renderLibrary, shelf: renderShelf, stats: renderStats,
  settings: function () { return renderSettings() + settingsExtra(); } };
const _origRender = render;
render = function () {
  _origRender();
  const onbEl = $('#onb');
  if (!state.profile) { onbEl.hidden = false; onbEl.innerHTML = renderOnb(); } else { onbEl.hidden = true; }
};

document.addEventListener('click', e => {
  const el = e.target.closest('[data-x]'); if (!el) return;
  const x = el.dataset.x, id = el.dataset.id, v = el.dataset.v;
  const redrawOnb = () => { $('#onb').innerHTML = renderOnb(); };
  switch (x) {
    case 'go': view = v; render(); break;
    case 'read': openReader(id); break;
    case 'rretry': openReader(id); break;
    case 'readg': { const g = GCACHE[id]; if (!g) break; const b = addToShelf(g, 'reading'); if (b.status === 'want') b.status = 'reading'; Store.save(state); openReader(b.id); break; }
    case 'addg': { const g = GCACHE[id]; if (!g) break; addToShelf(g, 'want'); commit(); toast('Adicionado à estante (Quero ler).'); break; }
    case 'libtopic': lib.topic = lib.topic === id ? '' : id; libSearch(true); break;
    case 'libmore': lib.page++; libSearch(false); break;
    case 'libretry': libSearch(lib.items.length === 0); break;
    case 'libfonte': if (lib.q.trim() && FONTES_BUSCA[id]) { buscaFonte(id, lib.q.trim(), lib.req); libPaint(); } break;
    case 'recrefresh': rec.seed++; loadRec(); break;
    case 'retake':
      onb = { step: 0, name: (state.profile && state.profile.name) || '', genres: ((state.profile && state.profile.genres) || []).slice(),
        langs: ((state.profile && state.profile.langs) || ['pt']).slice(), goal: state.settings.dailyGoal || 15,
        freq: state.trilha && state.trilha.resp ? state.trilha.resp.freq : -1, conf: state.trilha && state.trilha.resp ? state.trilha.resp.conf : -1,
        plano: !!(state.trilha && state.trilha.on), planoMexeu: !!state.trilha, lemb: state.settings.reminder || '' };
      state.profile = null; commit(); break;
    case 'onbgenre': onb.genres = onb.genres.includes(id) ? onb.genres.filter(g => g !== id) : onb.genres.concat(id); redrawOnb(); break;
    case 'onblang': onb.langs = onb.langs.includes(id) ? onb.langs.filter(g => g !== id) : onb.langs.concat(id); redrawOnb(); break;
    case 'onbgoal': onb.goal = Number(id); onb.metaPropria = true; redrawOnb(); break;
    case 'onbback': onb.step = Math.max(0, onb.step - 1); redrawOnb(); break;
    case 'onbskip': onb.genres = []; finishOnb(); break;
    case 'onbhab': {
      onb[v] = Number(id);
      if (v === 'freq' && !onb.planoMexeu) onb.plano = Number(id) <= 1;
      if (v === 'freq' && Number(id) === 0 && onb.goal > 10) onb.goal = 5;
      redrawOnb(); break;
    }
    case 'onbplano': onb.plano = el.checked; onb.planoMexeu = true; break;
    case 'onblemb': onb.lemb = id || ''; redrawOnb(); break;
    case 'onbnext':
      if (onb.step === 1 && (onb.freq < 0 || onb.conf < 0)) { toast('Responda as duas perguntas (ou volte e toque em Pular).'); break; }
      if (onb.step === 2 && !onb.genres.length) { toast('Escolha pelo menos um gênero (ou volte e toque em Pular).'); break; }
      if (onb.step === 3 && !onb.langs.length) { toast('Escolha pelo menos um idioma.'); break; }
      if (onb.step < 3) { onb.step++; redrawOnb(); } else finishOnb();
      break;
    case 'rclose': closeReader(); break;
    case 'rprev': if (R) goPage(R.idx - 1); break;
    case 'rnext':
      if (!R) break;
      if (R.idx >= R.pages.length - 1) { const bid = R.b.id; closeReader(true); finishBook(bid); }
      else goPage(R.idx + 1);
      break;
    case 'rfont': { const pr = rprefs(); state.prefs = Object.assign({}, state.prefs, { size: Math.max(14, Math.min(30, pr.size + Number(v) * 2)) }); Store.save(state); renderPage(); break; }
    case 'rtheme': { const order = ['sepia', 'light', 'dark']; const pr = rprefs(); state.prefs = Object.assign({}, state.prefs, { theme: order[(order.indexOf(pr.theme) + 1) % 3] }); Store.save(state); renderPage(); break; }
  }
});
document.addEventListener('input', e => {
  const k = e.target.dataset && e.target.dataset.xin;
  if (k === 'libq') lib.q = e.target.value;
  if (k === 'onbname') onb.name = e.target.value;
});
document.addEventListener('change', e => {
  const k = e.target.dataset && e.target.dataset.xin;
  if (k === 'liblang') { lib.lang = e.target.value; libSearch(true); }
  if (e.target.id === 'rslider' && R) goPage(Number(e.target.value));
});
document.addEventListener('submit', e => { if (e.target.id === 'libForm') libSearch(true); });
document.addEventListener('keydown', e => {
  if (!R || $('#reader').hidden) return;
  const dlgEl = $('#dlg'); if (dlgEl && dlgEl.open) return;
  const t = e.target;
  if (t && /^(INPUT|TEXTAREA|SELECT)$/.test(t.tagName) && t.type !== 'range') return;
  if (e.key === 'ArrowRight' || e.key === 'PageDown') { e.preventDefault(); if (R.idx < R.pages.length - 1) goPage(R.idx + 1); }
  else if (e.key === 'ArrowLeft' || e.key === 'PageUp') { e.preventDefault(); goPage(R.idx - 1); }
  else if (e.key === 'Escape') closeReader();
});

/* ---------- início do programa ---------- */
function startPing() {
  const ping = () => api('/api/ping').catch(() => {});
  ping(); setInterval(ping, 5000);
  addEventListener('pagehide', () => { flushReading(true); flushSave({ saindo: true }); try { navigator.sendBeacon('/api/bye?t=' + API.token); } catch (e) {} });
  document.addEventListener('visibilitychange', () => { if (document.visibilityState === 'hidden') { flushReading(false); flushSave({ saindo: true }); } });
}
async function boot() {
  if (IS_APP) {
    try {
      const r = await api('/api/load');
      const p = await r.json();
      if (p && Array.isArray(p.books)) {
        const d = defaults();
        state = Object.assign({}, d, p, { settings: Object.assign({}, d.settings, p.settings || {}) });
      }
    } catch (e) { loadFailed = true; toast('Não consegui abrir seus dados salvos: ' + e.message); }
    startPing();
  }
  render();
}
boot().finally(() => { window.__booted = true; });

</script>
<style>
.feed{max-width:620px;margin:0 auto}
.fsearch{display:flex;gap:.5rem;margin-bottom:.9rem}
.stories{display:flex;gap:.8rem;overflow-x:auto;padding:.2rem .1rem .9rem;scrollbar-width:none}
.story{flex:none;width:68px;text-align:center;background:none;border:0;cursor:pointer;color:var(--muted);font:inherit;font-size:.72rem}
.story .ring2{width:60px;height:60px;border-radius:50%;padding:3px;background:var(--line);margin:0 auto .25rem}
.story.on .ring2{background:conic-gradient(var(--accent),var(--warn),var(--accent))}
.story.on{color:var(--ink);font-weight:700}
.story .in{width:100%;height:100%;border-radius:50%;background:var(--card);display:flex;align-items:center;justify-content:center;font-size:1.5rem}
.post{background:var(--card);border:1px solid var(--line);border-radius:16px;margin-bottom:1rem;overflow:hidden}
.phead{display:flex;align-items:center;gap:.6rem;padding:.7rem .9rem}
.av{width:38px;height:38px;border-radius:50%;display:flex;align-items:center;justify-content:center;font-size:1.15rem;flex:none}
.pname{font-weight:700;font-size:.92rem;line-height:1.15}
.psub{font-size:.75rem;color:var(--muted)}
.pbody{padding:0 .9rem .8rem}
.pbody h3{font-size:1.05rem;margin:0 0 .3rem}
.pbody p{margin:.2rem 0 .7rem}
.pquote{margin:0 .9rem .7rem;padding:1.4rem 1.2rem;border-radius:12px;color:#fff;background:linear-gradient(135deg,hsl(var(--h) 50% 36%),hsl(var(--h) 45% 22%))}
.pquote p{font:italic 1.2rem/1.5 Georgia,serif;margin:0 0 .6rem}
.pquote small{opacity:.85}
.pact{display:flex;gap:.2rem;border-top:1px solid var(--line);padding:.25rem .5rem}
.pbtn{background:none;border:0;font:inherit;font-size:.88rem;color:var(--muted);cursor:pointer;padding:.45rem .7rem;border-radius:8px}
.pbtn:hover{color:var(--ink);background:var(--bg)}
.pbtn.on{color:var(--accent);font-weight:700}
.hscroll{display:flex;gap:.8rem;overflow-x:auto;padding:0 .9rem .9rem;scroll-snap-type:x mandatory}
.hscroll .tile{flex:none;width:136px;scroll-snap-align:start}
.fbook{display:flex;gap:.9rem;padding:0 .9rem .9rem}
.fbook .cover{width:100px;flex:none;margin:0}
.lrow{display:flex;align-items:center;gap:.7rem;width:100%;text-align:left;background:none;border:0;border-top:1px solid var(--line);padding:.6rem .9rem;font:inherit;color:var(--ink);cursor:pointer}
.lrow:hover{background:var(--bg)}
.lrow span{color:var(--accent);font-weight:700;width:1.2rem}
.lrow b{flex:1;font-weight:600}
.lrow em{color:var(--muted);font-style:normal;font-size:.82rem}
.qopt{display:block;width:100%;text-align:left;font:inherit;background:var(--bg);color:var(--ink);border:1px solid var(--line);border-radius:10px;padding:.55rem .8rem;margin-bottom:.4rem;cursor:pointer}
.qopt:hover:not(:disabled){border-color:var(--accent)}
.qopt.right{background:var(--ok);color:#fff;border-color:var(--ok)}
.qopt.wrong{border-color:#c0392b;color:#c0392b}
.srows{display:flex;flex-direction:column;gap:.6rem;margin-bottom:1rem}
.srow{display:flex;gap:.8rem;background:var(--card);border:1px solid var(--line);border-radius:14px;padding:.6rem}
.srow .cover{width:62px;flex:none;margin:0;font-size:.6rem;padding:.3rem}
.srow h4{margin:0;font:600 .98rem/1.25 system-ui,sans-serif}
.srow .muted{font-size:.82rem}
.srow .bookact{margin-top:.4rem}
</style>
<script>
/* ====================================================================
   PARTE 3: feed "Para você" (estilo rede social) e aba Pesquisar
   ==================================================================== */
lib.req = 0;
const ensure = () => { state.likes = state.likes || {}; state.saved = state.saved || {}; state.recent = state.recent || []; };
const GEMO = { romance: '💞', adventure: '🧭', mystery: '🕵️', scifi: '🚀', fantasy: '🐉', horror: '🦇', classics: '🏛️', philosophy: '🤔', history: '📜', poetry: '🪶', drama: '🎭', humor: '😄', children: '🧸', biography: '👤', science: '🔬' };
const ACC = {
  quote: { n: 'Frases & Clássicos', e: '💬', h: 18 }, fact: { n: 'Você sabia?', e: '💡', h: 42 }, author: { n: 'Autor em destaque', e: '✍️', h: 200 },
  list: { n: 'Clube Páginas', e: '📚', h: 340 }, tip: { n: 'Hábito de leitura', e: '🔥', h: 12 }, quiz: { n: 'Quiz literário', e: '🧩', h: 150 },
  book: { n: 'Descobertas', e: '🧭', h: 260 }, me: { n: 'Seu progresso', e: '📈', h: 100 }
};

/* ---------- banco de conteúdos (só obras e autores de domínio público) ---------- */
const Q = (id, text, by, work, pt, g) => ({ id, kind: 'quote', text, by, work, pt, g });
const F = (id, title, text, g, q) => ({ id, kind: 'fact', title, text, g, q });
const A = (id, name, yrs, bio, q, g) => ({ id, kind: 'author', name, yrs, bio, q, g });
const L = (id, title, items, g) => ({ id, kind: 'list', title, items, g });
const T = (id, tag, title, text, g, btn) => ({ id, kind: 'tip', tag, title, text, g: g || [], btn });
const Z = (id, q, opts, a, exp, g) => ({ id, kind: 'quiz', q, opts, a, exp, g });
const CONTENT = [
  Q('q1', 'It is a truth universally acknowledged, that a single man in possession of a good fortune, must be in want of a wife.', 'Jane Austen', 'Orgulho e Preconceito (1813)', 'É uma verdade universalmente reconhecida que um homem solteiro, dono de uma boa fortuna, deve estar procurando esposa.', ['romance', 'classics']),
  Q('q2', 'It was the best of times, it was the worst of times, it was the age of wisdom, it was the age of foolishness…', 'Charles Dickens', 'Um Conto de Duas Cidades (1859)', 'Era o melhor dos tempos, era o pior dos tempos, era a idade da sabedoria, era a idade da tolice…', ['classics', 'history']),
  Q('q3', 'Call me Ishmael.', 'Herman Melville', 'Moby Dick (1851)', 'Chamem-me Ishmael.', ['adventure', 'classics']),
  Q('q4', 'Curiouser and curiouser!', 'Lewis Carroll', 'Alice no País das Maravilhas (1865)', 'Cada vez mais curioso! (Alice erra a gramática de tanto espanto.)', ['children', 'fantasy']),
  Q('q5', 'When you have eliminated the impossible, whatever remains, however improbable, must be the truth.', 'Arthur Conan Doyle', 'O Signo dos Quatro (1890)', 'Quando você elimina o impossível, o que sobra, por mais improvável que seja, deve ser a verdade.', ['mystery']),
  Q('q6', 'Beware; for I am fearless, and therefore powerful.', 'Mary Shelley', 'Frankenstein (1818)', 'Cuidado, pois não tenho medo e, por isso, sou poderoso.', ['horror', 'scifi']),
  Q('q7', 'I can resist everything except temptation.', 'Oscar Wilde', 'O Leque de Lady Windermere (1892)', 'Resisto a tudo, menos à tentação.', ['humor', 'drama']),
  Q('q8', 'Ao verme que primeiro roeu as frias carnes do meu cadáver dedico como saudosa lembrança estas Memórias Póstumas.', 'Machado de Assis', 'Memórias Póstumas de Brás Cubas (1881)', '', ['classics', 'humor']),
  Q('q9', 'Tudo vale a pena / Se a alma não é pequena.', 'Fernando Pessoa', 'Mensagem (1934)', '', ['poetry']),
  Q('q10', 'Amor é fogo que arde sem se ver; / É ferida que dói e não se sente;', 'Luís de Camões', 'Sonetos', '', ['poetry', 'romance']),
  Q('q11', 'Whatever our souls are made of, his and mine are the same.', 'Emily Brontë', 'O Morro dos Ventos Uivantes (1847)', 'Seja do que for que as nossas almas são feitas, a dele e a minha são iguais.', ['romance', 'classics']),
  Q('q12', 'En un lugar de la Mancha, de cuyo nombre no quiero acordarme…', 'Miguel de Cervantes', 'Dom Quixote (1605)', 'Num lugar da Mancha, de cujo nome não quero me lembrar…', ['adventure', 'humor', 'classics']),
  F('f1', 'De onde vêm os livros da biblioteca?', 'Eles vêm do Projeto Gutenberg, considerado a biblioteca digital mais antiga do mundo. Começou em 1971, com Michael Hart, e reúne dezenas de milhares de obras de domínio público.', [], ''),
  F('f2', 'Machado e a Academia', 'Machado de Assis foi o primeiro presidente da Academia Brasileira de Letras, fundada em 1897. Dom Casmurro saiu dois anos depois, em 1899.', ['classics'], 'Machado de Assis'),
  F('f3', 'Frankenstein nasceu de um desafio', 'Mary Shelley começou a escrever Frankenstein aos 18 anos, num verão chuvoso na Suíça, depois que um grupo de amigos combinou de escrever histórias de fantasmas. O livro saiu em 1818, sem o nome dela na capa.', ['horror', 'scifi'], 'Mary Shelley'),
  F('f4', 'Quantos casos tem Sherlock Holmes?', 'Conan Doyle escreveu quatro romances e 56 contos com o detetive mais famoso da literatura.', ['mystery'], 'Conan Doyle'),
  F('f5', 'Jane Austen sem assinatura', 'Os primeiros romances de Jane Austen saíram sem o nome dela. Razão e Sensibilidade, de 1811, foi assinado apenas como “por uma dama”.', ['romance'], 'Austen'),
  F('f6', 'Moby Dick demorou a ser amado', 'Quando saiu, em 1851, Moby Dick vendeu pouco. Só no século XX o livro passou a ser tratado como obra-prima.', ['adventure', 'classics'], 'Melville'),
  F('f7', 'Alice nasceu num passeio de barco', 'A história foi contada em 1862, num passeio pelo rio, para Alice Liddell, de 10 anos. Três anos depois virou livro.', ['children', 'fantasy'], 'Lewis Carroll'),
  F('f8', 'Drácula é feito de cartas', 'Drácula (1897) é um romance epistolar: a história é contada por diários, cartas e recortes de jornal.', ['horror'], 'Stoker'),
  A('a1', 'Machado de Assis', '1839–1908', 'Carioca de origem humilde, autodidata, virou o maior nome da literatura brasileira. Narradores irônicos que conversam com o leitor. Comece por Memórias Póstumas de Brás Cubas ou Dom Casmurro.', 'Machado de Assis', ['classics', 'humor']),
  A('a2', 'Jane Austen', '1775–1817', 'Inglesa, escreveu seis romances afiados sobre dinheiro, casamento e as pequenas hipocrisias da sociedade. Um bom começo: Orgulho e Preconceito.', 'Austen', ['romance']),
  A('a3', 'Edgar Allan Poe', '1809–1849', 'Americano, mestre do suspense e do macabro. É apontado como inventor do conto policial moderno, com Os Crimes da Rua Morgue (1841), e autor do poema O Corvo.', 'Poe', ['mystery', 'horror', 'poetry']),
  A('a4', 'Eça de Queirós', '1845–1900', 'Português, o grande nome do romance realista em sua língua. Ironia e crítica social em O Primo Basílio, Os Maias e O Crime do Padre Amaro.', 'Queirós', ['classics', 'drama']),
  A('a5', 'Júlio Verne', '1828–1905', 'Francês, pioneiro da ficção científica de aventura. Escreveu Vinte Mil Léguas Submarinas, A Volta ao Mundo em 80 Dias e Viagem ao Centro da Terra.', 'Verne', ['scifi', 'adventure']),
  A('a6', 'José de Alencar', '1829–1877', 'Cearense, um dos pilares do romantismo brasileiro. Escreveu O Guarani, Iracema e Senhora.', 'Alencar', ['romance', 'history']),
  A('a7', 'Fiódor Dostoiévski', '1821–1881', 'Russo, explorou como poucos a culpa, a fé e a mente humana em Crime e Castigo e Os Irmãos Karamázov.', 'Dostoyevsky', ['philosophy', 'drama']),
  A('a8', 'Oscar Wilde', '1854–1900', 'Irlandês, famoso pelo humor afiado. Escreveu O Retrato de Dorian Gray e a peça A Importância de Ser Prudente.', 'Wilde', ['humor', 'drama']),
  L('l1', '5 clássicos curtos para um fim de semana', [['O Alienista (Machado de Assis)', 'Alienista'], ['O Médico e o Monstro (Stevenson)', 'Jekyll and Hyde'], ['A Metamorfose (Kafka)', 'Metamorphosis'], ['Bartleby, o Escrivão (Melville)', 'Bartleby'], ['Um Conto de Natal (Dickens)', 'Christmas Carol']], ['classics']),
  L('l2', 'Mistérios para devorar', [['As Aventuras de Sherlock Holmes', 'Adventures of Sherlock Holmes'], ['O Cão dos Baskervilles', 'Hound of the Baskervilles'], ['A Pedra da Lua (Wilkie Collins)', 'Moonstone'], ['Os Crimes da Rua Morgue (Poe)', 'Rue Morgue'], ['Arsène Lupin', 'Arsene Lupin']], ['mystery']),
  L('l3', 'Brasileiros para ter na estante', [['Dom Casmurro', 'Dom Casmurro'], ['Memórias Póstumas de Brás Cubas', 'Brás Cubas'], ['O Cortiço (Aluísio Azevedo)', 'Cortiço'], ['Iracema (José de Alencar)', 'Iracema'], ['Triste Fim de Policarpo Quaresma', 'Policarpo Quaresma']], ['classics', 'history']),
  L('l4', 'Aventuras para fugir da rotina', [['A Ilha do Tesouro', 'Treasure Island'], ['Vinte Mil Léguas Submarinas', 'Twenty Thousand Leagues'], ['Robinson Crusoé', 'Robinson Crusoe'], ['Os Três Mosqueteiros', 'Three Musketeers'], ['O Livro da Selva', 'Jungle Book']], ['adventure']),
  L('l5', 'Ficção científica com mais de 100 anos', [['Frankenstein', 'Frankenstein'], ['A Máquina do Tempo (H. G. Wells)', 'Time Machine'], ['A Guerra dos Mundos', 'War of the Worlds'], ['Da Terra à Lua (Verne)', 'From the Earth to the Moon'], ['A Ilha do Dr. Moreau', 'Island of Doctor Moreau']], ['scifi']),
  L('l6', 'Romances para suspirar', [['Orgulho e Preconceito', 'Pride and Prejudice'], ['Jane Eyre', 'Jane Eyre'], ['O Morro dos Ventos Uivantes', 'Wuthering Heights'], ['Persuasão (Austen)', 'Persuasion'], ['Senhora (José de Alencar)', 'Senhora']], ['romance']),
  L('l7', 'Terror clássico para a noite', [['Drácula', 'Dracula'], ['Carmilla', 'Carmilla'], ['A Volta do Parafuso', 'Turn of the Screw'], ['O Retrato de Dorian Gray', 'Dorian Gray'], ['O Corvo (Poe)', 'Raven']], ['horror']),
  L('l8', 'Filosofia para começar', [['A República (Platão)', 'Republic Plato'], ['Meditações (Marco Aurélio)', 'Meditations Marcus Aurelius'], ['O Príncipe (Maquiavel)', 'The Prince Machiavelli'], ['Assim Falou Zaratustra', 'Zarathustra']], ['philosophy']),
  T('t1', 'Dica', 'Comece pequeno', 'Uma meta de 5 minutos que você cumpre todo dia vale mais do que uma hora que você abandona na terceira noite.', [], ['Ajustar minha meta', 'settings']),
  T('t2', 'Dica', 'Deixe o livro à vista', 'Livro na mesa de cabeceira ou na mochila é leitura que acontece. Livro guardado vira boa intenção.', []),
  T('t3', 'Dica', 'A regra das 50 páginas', 'Se depois de umas 50 páginas o livro não te pegou, trocar de livro não é fracasso. Quem lê por prazer pode escolher outro.', [], ['Procurar outro livro', 'library']),
  T('t4', 'Dica', 'Mude o visual do leitor', 'No leitor do Páginas dá para aumentar a letra (A+) e trocar o tema entre sépia, claro e escuro. Experimente à noite.', [], ['Abrir a estante', 'shelf']),
  T('t5', 'Desafio', 'Desafio dos 7 dias', 'Leia 10 minutos por dia durante uma semana e registre cada leitura em “Hoje”. Ao fim, veja a sequência crescer.', [], ['Ir para Hoje', 'today']),
  T('t6', 'Desafio', 'Fora da zona de conforto', 'Escolha um gênero que você quase nunca lê e tente um livro curto dele. Pode surgir um novo favorito.', [], ['Explorar livros', 'library']),
  Z('z1', 'Quem escreveu Dom Casmurro?', ['Machado de Assis', 'José de Alencar', 'Eça de Queirós', 'Lima Barreto'], 0, 'Machado de Assis, em 1899. A dúvida sobre Capitu rende debate até hoje.', ['classics']),
  Z('z2', 'Em que cidade fica a Baker Street, onde mora Sherlock Holmes?', ['Londres', 'Paris', 'Edimburgo', 'Dublin'], 0, 'Em Londres, no endereço fictício 221B.', ['mystery']),
  Z('z3', 'No romance de Mary Shelley, quem é Frankenstein?', ['A criatura', 'O cientista que a cria', 'O capitão do navio', 'O narrador das cartas'], 1, 'Frankenstein é Victor, o cientista. A criatura não recebe nome.', ['horror', 'scifi']),
  Z('z4', 'Quem escreveu Os Lusíadas?', ['Camões', 'Fernando Pessoa', 'Eça de Queirós', 'Gil Vicente'], 0, 'Luís de Camões, em 1572, o grande épico da língua portuguesa.', ['poetry', 'history']),
  Z('z5', 'Como se chama o capitão obcecado pela baleia branca em Moby Dick?', ['Ahab', 'Ishmael', 'Nemo', 'Flint'], 0, 'Ahab. Ishmael é o narrador, e Nemo é de Vinte Mil Léguas Submarinas.', ['adventure']),
  Z('z6', 'Os nomes Caeiro, Reis e Campos pertencem a quê?', ['Heterônimos de Pessoa', 'Personagens de Machado', 'Poetas árcades', 'Tradutores de Homero'], 0, 'São heterônimos de Fernando Pessoa: poetas inventados, cada um com estilo próprio.', ['poetry'])
];

/* ---------- peças de HTML ---------- */
const hue = id => { let h = 0; for (const c of String(id)) h = (h * 31 + c.charCodeAt(0)) % 360; return h; };
function head(kind, sub) { const a = ACC[kind]; return `<div class="phead"><div class="av" style="background:hsl(${a.h} 55% 85%)">${a.e}</div><div><div class="pname">${a.n}</div><div class="psub">${esc(sub || '')}</div></div></div>`; }
function acts(p) {
  ensure();
  return `<div class="pact"><button class="pbtn ${state.likes[p.id] ? 'on' : ''}" data-x="plike" data-id="${p.id}">${state.likes[p.id] ? '♥ Curtido' : '♡ Curtir'}</button><button class="pbtn ${state.saved[p.id] ? 'on' : ''}" data-x="psave" data-id="${p.id}">${state.saved[p.id] ? '🔖 Salvo' : '🔖 Salvar'}</button>${p.kind === 'quote' ? `<button class="pbtn" data-x="pcopy" data-id="${p.id}">Copiar</button>` : ''}</div>`;
}
let coverHtml = g => `<div class="cover"><span>${esc(g.title)}</span>${g.cover ? `<img src="${esc(g.cover)}" alt="" loading="lazy" decoding="async" referrerpolicy="no-referrer" onerror="this.remove()">` : ''}</div>`;
function tileAct(g) {
  const sb = shelfBook(g.gid);
  if (!sb) return `<button class="btn sm primary" data-x="readg" data-id="${g.gid}">Ler</button><button class="btn sm" data-x="addg" data-id="${g.gid}">+ Estante</button>`;
  if (sb.status === 'finished') return `<button class="btn sm" data-x="readg" data-id="${g.gid}">Reler</button>`;
  return `<button class="btn sm primary" data-x="readg" data-id="${g.gid}">${sb.currentPage > 0 ? 'Continuar' : 'Ler'}</button>`;
}
function postHtml(p) {
  const P = c => `<article class="post" data-pid="${esc(p.id)}">${c}</article>`;
  switch (p.kind) {
    case 'quote': return P(`${head('quote', p.work)}<div class="pquote" style="--h:${hue(p.id)}"><p>“${esc(p.text)}”</p><small>— ${esc(p.by)}</small></div>${p.pt ? `<div class="pbody muted small">Tradução livre: ${esc(p.pt)}</div>` : ''}${acts(p)}`);
    case 'fact': return P(`${head('fact', 'Curiosidade')}<div class="pbody"><h3>${esc(p.title)}</h3><p>${esc(p.text)}</p>${p.q ? `<button class="btn sm" data-x="psearch" data-q="${esc(p.q)}">Ver livros relacionados</button>` : ''}</div>${acts(p)}`);
    case 'author': return P(`${head('author', p.yrs)}<div class="pbody"><h3>${esc(p.name)}</h3><p>${esc(p.bio)}</p><button class="btn sm primary" data-x="psearch" data-q="${esc(p.q)}">Ver obras</button></div>${acts(p)}`);
    case 'list': return P(`${head('list', 'Lista')}<div class="pbody"><h3>${esc(p.title)}</h3></div>${p.items.map((it, i) => `<button class="lrow" data-x="psearch" data-q="${esc(it[1])}"><span>${i + 1}</span><b>${esc(it[0])}</b><em>Buscar ›</em></button>`).join('')}${acts(p)}`);
    case 'tip': return P(`${head('tip', p.tag)}<div class="pbody"><h3>${esc(p.title)}</h3><p>${esc(p.text)}</p>${p.btn ? `<button class="btn sm primary" data-x="go" data-v="${p.btn[1]}">${esc(p.btn[0])}</button>` : ''}</div>${acts(p)}`);
    case 'quiz': {
      const ans = feed.quiz[p.id], done = ans !== undefined;
      return P(`${head('quiz', 'Teste seus conhecimentos')}<div class="pbody"><h3>${esc(p.q)}</h3>${p.opts.map((o, i) => `<button class="qopt ${done ? (i === p.a ? 'right' : (i === ans ? 'wrong' : '')) : ''}" ${done ? 'disabled' : ''} data-x="pquiz" data-id="${p.id}" data-v="${i}">${esc(o)}</button>`).join('')}${done ? `<p class="small"><b>${ans === p.a ? 'Acertou! 🎉' : 'Quase!'}</b> ${esc(p.exp)}</p>` : ''}</div>${acts(p)}`);
    }
    case 'me': {
      const t = todayStr(), s = computeStreak();
      return P(`${head('me', 'Hoje')}<div class="pbody"><h3>${s} ${s === 1 ? 'dia' : 'dias'} de sequência</h3><p>Hoje: ${goalVal(t)} de ${state.settings.dailyGoal} ${unitLabel()}. ${goalMet(t) ? 'Meta cumprida!' : 'Um pouco de leitura mantém o fogo aceso.'}</p><button class="btn sm primary" data-x="go" data-v="today">Registrar leitura</button></div>`);
    }
    case 'cont': {
      const b = state.books.find(x => x.id === p.bid); if (!b) return '';
      return P(`${head('me', 'Continue de onde parou')}<div class="pbody"><h3>${esc(b.title)}</h3><p class="muted small">${esc(b.author)}</p><button class="btn sm primary" data-x="read" data-id="${b.id}">Continuar lendo</button></div>`);
    }
    case 'carousel': return P(`${head('book', p.title)}<div class="hscroll">${p.books.map(tile).join('')}</div>`);
    case 'book': {
      const g = p.books[0];
      return P(`${head('book', p.title)}<div class="fbook">${coverHtml(g)}<div><h3 style="margin:0">${esc(g.title)}</h3><div class="muted small">${esc(g.author)}${g.lang ? ' · ' + esc(g.lang.toUpperCase()) : ''}</div><p class="small">Muito lido no Projeto Gutenberg (${g.downloads.toLocaleString('pt-BR')} downloads).</p><div class="bookact">${tileAct(g)}</div></div></div>`);
    }
  }
  return '';
}

/* ---------- feed Para você ---------- */
const feed = { status: 'idle', items: [], filter: '', seed: 0, shown: new Set(), quiz: {}, error: '', byId: {} };
function contentPool() {
  ensure();
  if (feed.filter === 'saved') return CONTENT.filter(p => state.saved[p.id]);
  const mine = new Set((state.profile && state.profile.genres) || []);
  const pick = () => CONTENT.filter(p => !feed.shown.has(p.id) && (!feed.filter || p.g.includes(feed.filter) || !p.g.length));
  let it = pick();
  if (!it.length) { feed.shown.clear(); it = pick(); }
  return it.map(p => [(p.g.some(x => mine.has(x)) ? 2 : 0) + (p.g.length ? 0 : .8) + Math.random() * 1.6, p]).sort((a, b) => b[0] - a[0]).map(x => x[1]);
}
async function fetchSections() {
  const prof = state.profile || {}, langs = userLangs().join(',');
  const ids = (feed.filter && feed.filter !== 'saved') ? [feed.filter] : ((prof.genres && prof.genres.length) ? prof.genres : ['classics']);
  const gs = shuffle(ids.map(id => GENRES.find(g => g.id === id)).filter(Boolean)).slice(0, 3);
  const run = (title, params) => {
    const p2 = feed.seed ? Object.assign({}, params, { page: 1 + Math.floor(Math.random() * 4) }) : params;
    return fetchList(p2).catch(() => fetchList(params)).then(items => ({ title, items })).catch(() => ({ title, items: [], failed: true }));
  };
  const jobs = gs.map(g => run(g.id === 'classics' ? 'Clássicos mais lidos no seu idioma' : 'Porque você gosta de ' + g.label, { languages: langs, topic: g.topic }));
  const fans = state.books.filter(b => b.status === 'finished' && b.rating >= 4 && b.author && b.gid);
  if (fans.length && !feed.filter) { const f = shuffle(fans)[0]; jobs.push(run('Mais de ' + f.author + ', que você avaliou bem', { search: f.author, languages: langs })); }
  return Promise.all(jobs);
}
async function loadFeed(append) {
  feed.status = 'loading'; feed.error = '';
  if (!append) feed.items = [];
  render();
  let secs = [];
  if (feed.filter !== 'saved') { try { secs = await fetchSections(); } catch (e) { secs = []; } }
  const failed = secs.length > 0 && secs.every(s => s.failed);
  const seen = new Set();
  feed.items.forEach(p => (p.books || []).forEach(b => seen.add(b.gid)));
  const books = [];
  secs.forEach(s => {
    const its = s.items.filter(b => !seen.has(b.gid));
    if (!its.length) return;
    its.forEach(b => seen.add(b.gid));
    books.push({ id: 'c' + uid(), kind: 'carousel', title: s.title, books: its.slice(0, 8) });
    if (its[8]) books.push({ id: 'b' + its[8].gid, kind: 'book', title: s.title, books: [its[8]] });
  });
  const pool = contentPool(), out = [];
  if (!append && feed.filter !== 'saved') {
    const cur = state.books.filter(b => b.gid && b.status === 'reading').sort((a, b) => (b.lastRead || 0) - (a.lastRead || 0))[0];
    if (cur) out.push({ id: 'cont', kind: 'cont', bid: cur.id });
    if (!feed.filter) out.push({ id: 'me', kind: 'me' });
  }
  const take = n => { for (let i = 0; i < n && pool.length; i++) { const p = pool.shift(); feed.shown.add(p.id); out.push(p); } };
  if (feed.filter === 'saved') take(99);
  else { take(2); books.forEach(b => { out.push(b); take(2); }); take(books.length ? 3 : 8); }
  feed.items = feed.items.concat(out);
  feed.items.forEach(p => { feed.byId[p.id] = p; });
  if (failed) feed.error = navigator.onLine === false ? 'Sem conexão com a internet: mostrando só os conteúdos do feed.' : 'O catálogo de livros não respondeu agora: mostrando só os conteúdos do feed.';
  feed.status = 'done';
  render();
}
function renderForYou2() {
  ensure();
  if (feed.status === 'idle') { feed.status = 'loading'; setTimeout(() => loadFeed(false), 0); }
  const mine = ((state.profile && state.profile.genres) || []).slice(0, 8);
  const ids = mine.length ? mine : ['classics', 'mystery', 'romance', 'adventure', 'scifi'];
  const st = [['', '✨', 'Tudo']].concat(ids.map(id => [id, GEMO[id] || '📖', (genreLabel(id) || id).split(' ')[0]])).concat([['saved', '🔖', 'Salvos']]);
  const stories = st.map(([id, e, l]) => `<button class="story ${feed.filter === id ? 'on' : ''}" data-x="pfilter" data-id="${id}"><div class="ring2"><div class="in">${e}</div></div>${esc(l)}</button>`).join('');
  return `<div class="feed">
    <form id="feedSearch" class="fsearch"><input id="feedQ" type="search" placeholder="Pesquisar livros ou autores…" autocomplete="off"><button class="btn primary" type="submit">Buscar</button></form>
    <div class="stories">${stories}</div>
    ${feed.error ? `<div class="fonte-erro"><span>⚠️ ${esc(feed.error)}</span><button class="btn sm" data-x="prefresh">Tentar de novo</button></div>` : ''}
    ${feed.items.map(postHtml).join('')}
    ${feed.status === 'loading' ? '<p class="empty">Montando seu feed…</p>' : ''}
    ${feed.status === 'done' && feed.filter === 'saved' && !feed.items.length ? '<div class="card empty">Você ainda não salvou nada. Toque em 🔖 Salvar nos posts.</div>' : ''}
    ${feed.status === 'done' && feed.filter !== 'saved' ? '<p class="center"><button class="btn" data-x="pmore">Ver mais</button> <button class="btn" data-x="prefresh">Atualizar feed</button></p>' : ''}
    <p class="center"><button class="btn sm" data-x="retake">Mudar gostos</button></p></div>`;
}

/* ---------- aba Pesquisar ---------- */
const SUGG = ['Machado de Assis', 'Sherlock Holmes', 'Dom Casmurro', 'Jane Austen', 'Drácula', 'Edgar Allan Poe', 'Júlio Verne', 'Shakespeare'];
function addRecent(q) {
  q = (q || '').trim(); if (q.length < 2) return;
  ensure(); state.recent = [q].concat(state.recent.filter(x => x.toLowerCase() !== q.toLowerCase())).slice(0, 8); Store.save(state);
}
function searchFor(q, langs) {
  lib.q = q; lib.lang = langs || ''; lib.topic = ''; lib.started = true; view = 'library';
  addRecent(q); render(); window.scrollTo(0, 0); libSearch(true);
}
function resRow(g) {
  const tit = ortoLigada() && g.lang === 'pt' ? modernizar(g.title) : g.title;
  const capa = g.fonte && g.cover ? `<div class="cover"><img src="${esc(g.cover)}" alt="" loading="lazy" decoding="async" referrerpolicy="no-referrer" onerror="this.remove()"><span>${esc(tit)}</span></div>` : coverHtml(g);
  const info = g.fonte ? esc(FONTE_NOME[g.rotulo || g.fonte]) + (g.ano ? ' · ' + esc(String(g.ano)) : '') : (g.downloads || 0).toLocaleString('pt-BR') + ' downloads';
  return `<article class="srow">${capa}<div style="min-width:0"><h4>${esc(tit)}</h4><div class="muted">${esc(g.author || '')}${g.lang ? `<span class="tag">${esc(g.lang.toUpperCase())}</span>` : ''}${g.fonte ? `<span class="tag fonte">${esc(FONTE_NOME[g.rotulo || g.fonte])}</span>` : ''}</div><div class="muted">${info}</div><div class="bookact">${tileAct(g)}</div></div></article>`;
}
function libResults() {
  ensure();
  const q = lib.q.trim().toLowerCase();
  const chips = GENRES.filter(g => g.topic).map(g => `<button class="gchip ${lib.topic === g.topic ? 'on' : ''}" data-x="libtopic" data-id="${esc(g.topic)}">${esc(g.label)}</button>`).join('');
  const chipQ = a => a.map(s => `<button class="gchip" data-x="psearch" data-q="${esc(s)}">${esc(s)}</button>`).join('');
  const mine = q ? state.books.filter(b => (b.title + ' ' + (b.author || '')).toLowerCase().includes(q)) : [];
  return `<div class="gchips" style="margin:0 0 1rem">${chips}</div>
  ${!q ? `${state.recent.length ? `<p class="muted small" style="margin:.2rem 0">Pesquisas recentes</p><div class="gchips" style="margin:0 0 .8rem">${chipQ(state.recent)}</div>` : ''}<p class="muted small" style="margin:.2rem 0">Sugestões</p><div class="gchips" style="margin:0 0 1rem">${chipQ(SUGG)}</div>` : ''}
  ${mine.length ? `<h3 class="sechead">Na sua estante</h3><div class="srows">${mine.map(b => `<article class="srow"><div style="min-width:0"><h4>${esc(b.title)}</h4><div class="muted">${esc(b.author || '')}</div>${b.gid ? `<div class="bookact"><button class="btn sm primary" data-x="read" data-id="${b.id}">${b.currentPage > 0 ? 'Continuar' : 'Ler'}</button></div>` : ''}</div></article>`).join('')}</div>` : ''}
  ${lib.error ? `<div class="card empty">${esc(lib.error)}<br><br><button class="btn" data-x="libretry">Tentar de novo</button></div>` : ''}
  ${lib.items.length ? `<h3 class="sechead">${q ? 'Resultados' : 'Em alta na biblioteca'}${lib.total ? ` <span class="muted small">(${lib.total.toLocaleString('pt-BR')})</span>` : ''}</h3><div class="srows">${lib.items.map(resRow).join('')}</div>` : ''}
  ${lib.loading ? '<p class="empty">Buscando…</p>' : ''}
  ${!lib.loading && lib.gutErr ? `<div class="fonte-erro"><span>⚠️ Projeto Gutenberg: ${esc(lib.gutErr)}</span><button class="btn sm" data-x="libretry">Tentar de novo</button></div>` : ''}
  ${!lib.loading && !lib.error && !lib.gutErr && !lib.items.length ? `<div class="card empty">${q ? 'Nada com essa busca no Projeto Gutenberg.' : 'Nenhum livro encontrado. Tente outro título, o sobrenome do autor ou outro idioma.'}</div>` : ''}
  ${lib.hasMore && !lib.loading ? '<p class="center"><button class="btn" data-x="libmore">Carregar mais</button></p>' : ''}
  ${q ? extraRows('📜 Na Wikisource', 'Textos revisados por voluntários, com muitos clássicos brasileiros e portugueses.', 'ws') +
    extraRows('🏛️ No Internet Archive', 'Livros digitalizados de bibliotecas do mundo todo. O texto vem do escaneamento das páginas e pode ter pequenos erros.', 'ia') +
    extraRows('📚 Na Open Library', 'Catálogo de milhões de livros; aqui aparecem só os de domínio público, com o escaneamento livre para ler.', 'ol') +
    (langsBusca().includes('en') ? extraRows('✒️ Na Standard Ebooks', 'Clássicos em inglês revisados um a um, com texto limpo e bonito.', 'se') : '') : ''}`;
}
/* cada biblioteca mostra o próprio estado: procurando, resultados, nada encontrado ou erro com "tentar de novo" */
function extraRows(tit, desc, k) {
  const ex = lib.extra || {};
  if (!(k in ex)) return '';
  let l = ex[k];
  const cab = n => `<h3 class="sechead">${tit}${n ? ` <span class="muted small">(${n})</span>` : ''}</h3>`;
  if (l === undefined) return cab() + `<p class="empty fonte-carrega"><span class="qz-spin pequeno"></span> Procurando…</p>`;
  if (l === null) return cab() + `<div class="fonte-erro"><span>⚠️ ${esc((lib.extraErr || {})[k] || 'Não consegui procurar nesta biblioteca agora.')}</span><button class="btn sm" data-x="libfonte" data-id="${k}">Tentar de novo</button></div>`;
  if (k === 'ol' && Array.isArray(ex.ia)) { const jaIA = new Set(ex.ia.map(b => b.gid)); l = l.filter(b => !jaIA.has(b.gid)); }
  return cab(l.length) + `<p class="muted small" style="margin:-.2rem 0 .6rem">${desc}</p>` +
    (l.length ? `<div class="srows">${l.map(resRow).join('')}</div>` : '<p class="muted small">Nada encontrado aqui.</p>');
}
const FONTES_BUSCA = { ws: (q, L) => buscaWikisource(q, L), ia: (q, L) => buscaArchive(q, L), ol: (q, L) => buscaOpenLibrary(q, L), se: (q, L) => buscaStandard(q, L) };
// busca numa biblioteca só; cada uma tem o próprio tempo limite e não espera as outras
function buscaFonte(k, q, my) {
  if (k === 'se' && !langsBusca().includes('en')) return;
  lib.extra = lib.extra || {}; lib.extraErr = lib.extraErr || {};
  lib.extra[k] = undefined; delete lib.extraErr[k];
  const limite = new Promise((_, nao) => setTimeout(() => nao(new Error('A biblioteca demorou demais para responder.')), 45000));
  Promise.race([FONTES_BUSCA[k](q, langsBusca()), limite])
    .then(r => { if (my !== lib.req) return; lib.extra[k] = Array.isArray(r) ? r : []; })
    .catch(e => { if (my !== lib.req) return; lib.extra[k] = null; lib.extraErr[k] = e.message; })
    .finally(() => { if (my === lib.req) libPaint(); });
}
function libPaint() {
  if (view !== 'library') return;
  const el = $('#sres'); if (el) el.innerHTML = libResults(); else render();
}
libSearch = async function (reset) {
  const my = ++lib.req;
  if (reset) { lib.page = 1; lib.items = []; }
  lib.loading = true; lib.error = ''; libPaint();
  try {
    const params = { page: lib.page };
    if (lib.q.trim()) params.search = lib.q.trim();
    const langs = lib.lang === 'mine' ? userLangs().join(',') : lib.lang;
    if (langs) params.languages = langs;
    if (lib.topic) params.topic = lib.topic;
    if (lib.page === 1) {
      lib.extra = null; lib.extraErr = {}; lib.extraLoading = false; lib.gutErr = '';
      const q = lib.q.trim();
      if (q) { lib.extra = {}; Object.keys(FONTES_BUSCA).forEach(k => buscaFonte(k, q, my)); }
    }
    let data = { results: [] };
    // o Gutenberg também é só mais uma fonte: se falhar numa busca, as outras bibliotecas continuam aparecendo
    try { data = await gutendex(params); lib.gutErr = ''; } catch (e) { if (!lib.q.trim()) throw e; lib.gutErr = e.message; }
    if (my !== lib.req) return;
    lib.items = lib.items.concat((data.results || []).map(normBook).filter(b => b.textUrl));
    lib.hasMore = !!data.next; lib.total = data.count || 0;
  } catch (e) { if (my !== lib.req) return; lib.error = e.message; }
  lib.loading = false; libPaint();
};
function renderLibrary2() {
  if (!lib.started) { lib.started = true; setTimeout(() => libSearch(true), 0); }
  const langOpts = [['mine', 'Meus idiomas'], ['', 'Todos']].concat(LANGS.map(l => [l.id, l.label])).map(([v, l]) => `<option value="${v}" ${lib.lang === v ? 'selected' : ''}>${l}</option>`).join('');
  return `<section class="card"><h2>Pesquisar livros</h2>
    <p class="muted small" style="margin-top:0">Busque por título ou autor em três bibliotecas gratuitas: Projeto Gutenberg, Wikisource e Internet Archive. Os livros abrem aqui dentro, com o progresso salvo.</p>
    <form id="libForm" class="row"><label style="flex:3">Título ou autor<input id="libQ" type="search" data-xin="libq" value="${esc(lib.q)}" placeholder="ex.: Machado de Assis, Dom Casmurro, Sherlock" autocomplete="off"></label>
    <label>Idioma<select data-xin="liblang">${langOpts}</select></label><button class="btn primary" type="submit">Buscar</button></form></section>
  <div id="sres">${libResults()}</div>`;
}

/* ---------- ligação com o app ---------- */
VIEWS.foryou = renderForYou2;
VIEWS.library = renderLibrary2;
const _finishOnb = finishOnb;
finishOnb = function () { feed.status = 'idle'; feed.items = []; feed.filter = ''; feed.shown.clear(); feed.seed = 0; _finishOnb(); };

document.addEventListener('click', e => {
  const el = e.target.closest('[data-x]'); if (!el) return;
  const x = el.dataset.x, id = el.dataset.id;
  switch (x) {
    case 'pfilter': feed.filter = id; feed.seed++; loadFeed(false); break;
    case 'pmore': feed.seed++; loadFeed(true); break;
    case 'prefresh': feed.seed++; feed.shown.clear(); loadFeed(false); break;
    case 'plike': case 'psave': {
      ensure(); const m = x === 'plike' ? state.likes : state.saved;
      if (m[id]) delete m[id]; else m[id] = 1;
      Store.save(state);
      const p = feed.byId[id] || CONTENT.find(c => c.id === id), art = el.closest('.post');
      if (art && p) art.querySelector('.pact').outerHTML = acts(p);
      const nb = art && art.querySelector('.pbtn.on[data-x="' + x + '"]'); if (nb) nb.classList.add('just');
      break;
    }
    case 'pcopy': {
      const p = CONTENT.find(c => c.id === id); if (!p) break;
      try { navigator.clipboard.writeText('“' + p.text + '” — ' + p.by + ', ' + p.work); toast('Frase copiada.'); } catch (err) { toast('Não consegui copiar.'); }
      break;
    }
    case 'pquiz': {
      feed.quiz[id] = Number(el.dataset.v);
      const p = feed.byId[id], art = el.closest('.post');
      if (p && art) art.outerHTML = postHtml(p);
      break;
    }
    case 'psearch': searchFor(el.dataset.q, ''); break;
  }
});
document.addEventListener('submit', e => {
  if (e.target.id === 'feedSearch') searchFor($('#feedQ').value.trim(), '');
  else if (e.target.id === 'libForm') addRecent(lib.q);
});
document.addEventListener('input', e => {
  if (e.target.dataset && e.target.dataset.xin === 'libq') {
    clearTimeout(lib.dt);
    lib.dt = setTimeout(() => { if (view === 'library') libSearch(true); }, 550);
  }
});
render();
</script>
<style>
:root{--sh:0 1px 2px rgba(60,35,15,.06),0 8px 24px -12px rgba(60,35,15,.25);--sh2:0 2px 4px rgba(60,35,15,.08),0 20px 38px -16px rgba(60,35,15,.4);--ease:cubic-bezier(.2,.7,.2,1)}
:root.escuro{--sh:0 1px 2px rgba(0,0,0,.4),0 8px 24px -12px rgba(0,0,0,.7);--sh2:0 2px 4px rgba(0,0,0,.5),0 20px 38px -16px rgba(0,0,0,.9)}
*{scrollbar-width:thin;scrollbar-color:var(--line) transparent}
body{background:radial-gradient(900px 420px at 8% -8%,color-mix(in srgb,var(--accent) 14%,transparent),transparent 70%),radial-gradient(700px 380px at 100% 0,color-mix(in srgb,var(--warn) 10%,transparent),transparent 70%),var(--bg)}
header{background:var(--card);box-shadow:0 1px 0 var(--line)}
.brand{background:linear-gradient(90deg,var(--accent),var(--warn));-webkit-background-clip:text;background-clip:text;color:transparent;font-size:1.65rem}
.tab{transition:color .2s,background .25s,transform .2s,box-shadow .25s}
.tab:hover{transform:translateY(-1px)}
.tab.on{box-shadow:0 8px 18px -8px var(--accent)}
.card,.post,.tile,.stat,.srow{box-shadow:var(--sh);border-radius:18px}
.tile,.srow,.stat,.post{transition:transform .35s var(--ease),box-shadow .35s var(--ease),border-color .3s}
.tile:hover,.srow:hover,.stat:hover{transform:translateY(-4px);box-shadow:var(--sh2);border-color:color-mix(in srgb,var(--accent) 50%,var(--line))}
.btn{transition:transform .15s,box-shadow .2s,border-color .2s,background .2s}
.btn:hover{transform:translateY(-1px)}
.btn:active{transform:scale(.96)}
.btn.primary{background:linear-gradient(180deg,color-mix(in srgb,var(--accent) 86%,#fff),var(--accent));box-shadow:0 8px 16px -8px var(--accent)}
.btn.primary:hover{box-shadow:0 12px 22px -8px var(--accent)}
.gchip{transition:transform .15s,background .2s,border-color .2s,box-shadow .2s}
.gchip:hover{transform:translateY(-1px)}
.gchip.on{box-shadow:0 6px 14px -6px var(--accent)}
.prog>i{background:linear-gradient(90deg,var(--accent),var(--warn))}
.story .ring2{transition:transform .25s var(--ease)}
.story:hover .ring2{transform:scale(1.08)}
.hscroll{scrollbar-width:none}
/* animações de entrada (só ao trocar de tela) */
@keyframes fadeUp{from{opacity:0;transform:translateY(14px)}}
@keyframes pop{0%{transform:scale(.4)}60%{transform:scale(1.2)}100%{transform:scale(1)}}
@keyframes shimmer{to{background-position:-200% 0}}
@keyframes dlg{from{opacity:0;transform:translateY(14px) scale(.97)}}
@keyframes fade{from{opacity:0}}
@keyframes pageIn{from{opacity:0;transform:translateX(12px)}}
#main.enter>*:not(.feed),#main.enter .feed>*,#main.enter #sres>*{animation:fadeUp .55s var(--ease) both}
#main.enter .bgrid .tile,#main.enter .cards .stat{animation:fadeUp .5s var(--ease) both}
#main.enter .dot.done{animation:pop .5s var(--ease) both}
.srow{animation:fadeUp .35s var(--ease) both}
dialog[open]{animation:dlg .28s var(--ease)}
dialog[open]::backdrop{animation:fade .28s}
.rbody article{animation:pageIn .4s var(--ease)}
.pbtn.just{animation:pop .45s var(--ease)}
.qopt.right{animation:pop .4s var(--ease)}
#toast{transform:translate(-50%,14px);transition:opacity .3s,transform .3s var(--ease);box-shadow:var(--sh2)}
#toast.show{transform:translate(-50%,0)}
/* capas */
.cover{display:block;padding:0;border-radius:6px;background:linear-gradient(135deg,hsl(var(--h,20) 45% 38%),hsl(calc(var(--h,20) + 30) 45% 22%));box-shadow:0 12px 20px -10px rgba(0,0,0,.55),0 2px 4px rgba(0,0,0,.25);transition:transform .4s var(--ease),box-shadow .4s}
.srow .cover,.fbook .cover,.bcov .cover{padding:0}
.cover::after{content:'';position:absolute;inset:0;border-radius:inherit;pointer-events:none;z-index:2;background:linear-gradient(90deg,rgba(255,255,255,.3) 0,rgba(255,255,255,.08) 3.5%,rgba(0,0,0,.2) 5.5%,transparent 11%,transparent 88%,rgba(0,0,0,.16))}
.tile:hover .cover,.srow:hover .cover{transform:translateY(-3px) rotate(-1.2deg) scale(1.03);box-shadow:0 18px 26px -10px rgba(0,0,0,.6)}
.cfb{position:absolute;inset:0;display:flex;flex-direction:column;justify-content:space-between;padding:13% 11% 10% 17%;color:#fff;text-align:left}
.cfb i{display:block;width:34%;border-top:2px solid rgba(255,255,255,.55)}
.cfb b{font:700 1em/1.2 Georgia,serif;display:-webkit-box;-webkit-line-clamp:5;-webkit-box-orient:vertical;overflow:hidden;margin:.5em 0 auto}
.cfb small{font-size:.74em;opacity:.8;letter-spacing:.04em;text-transform:uppercase;display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical;overflow:hidden}
.cover img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover;opacity:0;transition:opacity .6s;z-index:1}
.cover img.in{opacity:1}
.cover.load::before{content:'';position:absolute;inset:0;z-index:3;border-radius:inherit;background:linear-gradient(110deg,transparent 30%,rgba(255,255,255,.28) 50%,transparent 70%);background-size:200% 100%;animation:shimmer 1.3s linear infinite}
.card.book.withcov{display:grid;grid-template-columns:76px 1fr;column-gap:1rem;align-items:start}
.card.book.withcov .bcov{grid-row:1/span 9;font-size:.6rem}
.card.book.withcov .bcov .cover{margin:0}
.card.book.withcov>.bmain{min-width:0}
/* carregando */
/* ---- leitura estilo Kindle: Aa, tela cheia, folhear, marcadores ---- */
.reader.th-noite{--rbg:#1c1610;--rink:#c8b597;--rmut:#86765f;--rline:#2e251b}
.reader.th-noite .rbody img,.reader.th-noite .pdfpg canvas,.reader.th-noite .pdffig canvas{filter:brightness(.8) sepia(.25)}
html .reader .rbody article{font-family:var(--r-fonte,var(--serif))!important;line-height:var(--r-lh,1.8);max-width:var(--r-larg,680px)}
html .reader .rbody{padding:2rem var(--r-marg,1rem)}
.reader .rbody p{text-align:var(--r-alin,left)}
html[data-virada=virar] .rbody article,html[data-virada=nenhuma] .rbody article{animation:none!important}
.rbody article{position:relative}
.rbody article.marcada::before{content:'';position:absolute;top:-2rem;right:.2rem;width:18px;height:34px;background:var(--accent);clip-path:polygon(0 0,100% 0,100% 100%,50% 76%,0 100%);opacity:.9}
.rinfo .rtempo{display:block;font-size:.78em;opacity:.85;margin-top:1px}
.virada{position:absolute;left:0;right:0;z-index:20;pointer-events:none;perspective:2200px;overflow:hidden}
.virada .folha{position:absolute;inset:0;background:var(--rbg);color:var(--rink);transform-origin:left center;backface-visibility:hidden;box-shadow:0 0 40px rgba(0,0,0,.25)}
.virada .folha .rbody{height:100%}
.virada .sombra{position:absolute;inset:0;background:linear-gradient(90deg,rgba(0,0,0,0) 40%,rgba(0,0,0,.22) 100%);opacity:0}
.virada.frente .folha{animation:folhaVai .62s cubic-bezier(.45,.05,.3,1) forwards}
.virada.frente .sombra{animation:sombraVai .62s ease forwards}
.virada.tras .folha{animation:folhaVem .55s cubic-bezier(.3,.6,.3,1) forwards}
@keyframes folhaVai{0%{transform:rotateY(0)}100%{transform:rotateY(-105deg)}}
@keyframes folhaVem{0%{transform:rotateY(-100deg)}100%{transform:rotateY(0)}}
@keyframes sombraVai{0%{opacity:0}60%{opacity:1}100%{opacity:.4}}
.rpainel{position:fixed;z-index:90;right:16px;top:64px;width:min(380px,calc(100vw - 20px));max-height:calc(100vh - 90px);overflow:auto;padding:14px 16px;border-radius:18px;background:var(--card);color:var(--ink);border:1px solid var(--line);box-shadow:0 24px 60px -14px rgba(0,0,0,.5);animation:atuSobe2 .25s ease}
@media(max-width:600px){.rpainel{right:10px;left:10px;top:auto;bottom:10px;width:auto;max-height:72vh}}
.aa-l{display:flex;flex-direction:column;gap:6px;margin:12px 0}
.aa-l>span{font-size:.78rem;color:var(--muted);text-transform:uppercase;letter-spacing:.05em}
.aa-seg{display:flex;gap:4px;padding:3px;border-radius:12px;background:color-mix(in srgb,var(--ink) 6%,transparent)}
.aa-seg button{flex:1;font:inherit;font-size:.86rem;padding:.5rem .3rem;border:0;border-radius:9px;background:none;color:var(--ink);cursor:pointer}
.aa-seg button.on{background:var(--card);box-shadow:0 2px 8px -2px rgba(0,0,0,.25);font-weight:700}
.aa-temas{display:grid;grid-template-columns:repeat(4,1fr);gap:6px}
.aa-temas button{font:inherit;font-size:.82rem;padding:.7rem .2rem;border-radius:12px;border:2px solid transparent;cursor:pointer;box-shadow:inset 0 0 0 1px rgba(0,0,0,.15)}
.aa-temas button.on{border-color:var(--accent)}
.aa-tam{display:flex;align-items:center;gap:10px}
.aa-tam button{font:inherit;font-weight:700;padding:.45rem 1rem;border-radius:10px;border:1px solid var(--line);background:none;color:var(--ink);cursor:pointer}
.aa-tam b{min-width:2.4rem;text-align:center}
.caps-abas{display:flex;gap:4px;margin:.4rem 0;padding:3px;border-radius:12px;background:color-mix(in srgb,var(--ink) 6%,transparent)}
.caps-abas button{flex:1;font:inherit;font-size:.84rem;padding:.45rem .3rem;border:0;border-radius:9px;background:none;color:var(--ink);cursor:pointer}
.caps-abas button.on{background:var(--card);font-weight:700;box-shadow:0 2px 8px -2px rgba(0,0,0,.25)}
.caps-i mark,mark.rbusca{background:color-mix(in srgb,#f5c542 70%,transparent);color:inherit;border-radius:3px;padding:0 1px}
.rbusca-in{font:inherit;font-size:1rem;width:100%;margin:.5rem 0;padding:.7rem .8rem;border-radius:12px;border:1px solid var(--line);background:var(--bg);color:var(--ink)}
.voc-rev{padding:.4rem .2rem .6rem}
.voc-i{padding:.6rem .7rem;border-bottom:1px solid var(--line)}.voc-i p{margin:.25rem 0;font-size:.9rem}
.voc-card{display:flex;flex-direction:column;gap:.5rem;align-items:center;text-align:center;padding:2rem 1rem;margin:.6rem 0;border-radius:18px;border:1px solid var(--line);background:color-mix(in srgb,var(--accent) 6%,transparent);cursor:pointer}
.voc-card b{font-size:1.6rem;font-family:var(--serif)}
.voc-card p{margin:.4rem 0 0;font-size:1rem;line-height:1.5}
.voc-toca{font-size:.85rem;color:var(--accent);margin-top:.6rem}
.hapar{margin:.6rem 0;padding:.6rem .75rem;border-radius:12px;background:color-mix(in srgb,var(--accent) 9%,transparent)}
.hapar b{display:block;margin-bottom:.2rem}.hapar p{margin:.2rem 0}
.hpa a.btn{text-decoration:none}
.pdffig{margin:1.2em auto;text-align:center}
.pdffig canvas{max-width:100%;border-radius:6px;background:#fff;box-shadow:0 6px 20px -10px rgba(0,0,0,.4)}
.pdffig.inteira canvas{max-height:78vh;width:auto!important;box-shadow:none;background:transparent}
.pdffig figcaption{font-size:.78rem;color:var(--rmut);margin-top:.35rem;font-family:var(--ui)}
html.tela-cheia .reader .rhead{padding-top:.4rem}
.som-p .som-play{display:flex;gap:12px;align-items:center;margin:6px 0 10px}
.som-bt{flex:none;width:52px;height:52px;border-radius:50%;border:0;background:var(--accent);color:#fff;font-size:1.1rem;font-weight:700;cursor:pointer;box-shadow:0 8px 20px -8px var(--accent)}
.som-bt.on{background:var(--ink);color:var(--card)}
.som-play b{display:block}.som-play small{display:flex;gap:6px;align-items:center}
.som-chips{display:grid;grid-template-columns:repeat(3,1fr);gap:6px}
.som-chips button{display:flex;flex-direction:column;align-items:center;gap:2px;font:inherit;font-size:.8rem;padding:.55rem .2rem;border-radius:12px;border:1px solid var(--line);background:none;color:var(--ink);cursor:pointer}
.som-chips button span{font-size:1.25rem}
.som-chips button.on{border-color:var(--accent);background:color-mix(in srgb,var(--accent) 12%,transparent);font-weight:700}
.som-p .som-vol{display:flex!important;flex-direction:row!important;align-items:center;gap:8px;margin-top:6px;font-size:.85rem;color:var(--muted)}
.som-vol input{flex:1;accent-color:var(--accent)}
.som-vol i{display:none}
.som-p .btn.sm{margin-top:6px;width:100%}
.som-resta{color:var(--accent);text-transform:none;letter-spacing:0}
.som-mini{position:fixed;left:14px;bottom:14px;z-index:80;display:flex;gap:2px;padding:4px;border-radius:999px;background:var(--card);border:1px solid var(--line);box-shadow:0 10px 30px -10px rgba(0,0,0,.45)}
.som-mini button{font:inherit;font-size:.95rem;border:0;background:none;color:var(--ink);padding:.45rem .7rem;border-radius:999px;cursor:pointer;display:flex;align-items:center;gap:6px}
.som-mini button:hover{background:color-mix(in srgb,var(--ink) 7%,transparent)}
.som-ondas{display:inline-flex;gap:2px;align-items:flex-end;height:12px}
.som-ondas i{width:3px;background:var(--accent);border-radius:2px;animation:somOnda 1s ease-in-out infinite}
.som-ondas i:nth-child(2){animation-delay:.2s}.som-ondas i:nth-child(3){animation-delay:.4s}
@keyframes somOnda{0%,100%{height:3px}50%{height:12px}}
#reader:not([hidden]) ~ #sommini{display:none}
.rhead .btn.sm.on{border-color:var(--accent);color:var(--accent)}
@media(max-width:560px){.som-mini{bottom:76px}}
.pdfpg{display:flex;justify-content:center;margin:0 auto}
.pdfpg canvas{max-width:100%;background:#fff;border-radius:4px;box-shadow:0 6px 24px -10px rgba(0,0,0,.45)}
.pdfv{position:absolute;inset:0;z-index:30;display:flex;flex-direction:column;background:var(--rbg);color:var(--rink)}
.pdfv-top{display:flex;gap:.6rem;align-items:center;justify-content:space-between;padding:.6rem .9rem;border-bottom:1px solid color-mix(in srgb,currentColor 15%,transparent)}
.pdfv-n{font-size:.9rem;opacity:.75}
.pdfv-corpo{flex:1;overflow:auto;padding:1rem}
body.soltar-pdf::after{content:'📄 Solte o PDF para virar um livro no Páginas';position:fixed;inset:14px;z-index:200;display:grid;place-items:center;font:600 1.3rem/1.4 inherit;color:var(--accent);background:color-mix(in srgb,var(--bg) 85%,transparent);border:3px dashed var(--accent);border-radius:22px;pointer-events:none}
.caps-b{max-height:min(80vh,640px);display:flex;flex-direction:column}
.caps-l{overflow:auto;display:flex;flex-direction:column;gap:2px;margin-top:.4rem}
.caps-i{display:flex;justify-content:space-between;gap:.8rem;text-align:left;font:inherit;color:var(--ink);background:none;border:0;border-radius:10px;padding:.6rem .7rem;cursor:pointer}
.caps-i:hover{background:color-mix(in srgb,var(--ink) 6%,transparent)}.caps-i.on{background:color-mix(in srgb,var(--accent) 14%,transparent);font-weight:600}
.caps-i small{color:var(--muted);flex:none}
.atu-f{position:fixed;inset:0;z-index:300;display:grid;place-items:center;padding:20px;background:var(--bg)}
.atu-c{width:min(460px,100%);text-align:center}
.atu-logo{font-size:3rem;margin-bottom:.4rem;animation:atuPulsa 1.6s ease-in-out infinite}
@keyframes atuPulsa{50%{transform:translateY(-6px)}}
.atu-c h2{margin:.2rem 0 .5rem;font-family:var(--serif)}
.atu-barra{margin:1.4rem 0 .8rem;height:10px}
.atu-barra.andando i{width:35%!important;animation:atuAnda 1.2s ease-in-out infinite}
@keyframes atuAnda{0%{margin-left:-35%}100%{margin-left:100%}}
.atu-msg{min-height:3em;line-height:1.5}
.atu-c .atu-bts{display:flex;flex-direction:column;gap:8px;align-items:center;margin-top:.8rem}
.fonte-erro{display:flex;gap:.6rem;align-items:center;justify-content:space-between;flex-wrap:wrap;padding:.7rem .85rem;margin:.3rem 0 .8rem;border-radius:12px;background:color-mix(in srgb,#c0392b 9%,transparent);font-size:.9rem}
.fonte-carrega{display:flex;align-items:center;gap:.5rem;justify-content:center}
.qz-spin.pequeno{width:16px;height:16px;border-width:2px}
.skel{padding:.9rem 1rem}
.sk{height:12px;border-radius:8px;margin:.65rem 0;background:linear-gradient(90deg,var(--track) 25%,color-mix(in srgb,var(--track) 45%,var(--card)) 50%,var(--track) 75%);background-size:200% 100%;animation:shimmer 1.4s linear infinite}
@media(prefers-reduced-motion:reduce){*,*::before,*::after{animation-duration:.01ms!important;animation-iteration-count:1!important;transition-duration:.01ms!important}}
</style>
<script>
/* ====================================================================
   PARTE 4: capas reais (Open Library), carregamento elegante e animações
   ==================================================================== */
const CVINFO = {}, cvQ = [], cvPending = new Set();
let cvBusy = 0;
const CV = (() => { try { return JSON.parse(localStorage.getItem('paginas.cv') || '{}'); } catch (e) { return {}; } })();
const cvSave = () => { try { localStorage.setItem('paginas.cv', JSON.stringify(CV)); } catch (e) {} };
const cleanTitle = t => String(t || '').split(/[:;—–]|\s\/\s|\s-\s/)[0].replace(/\(.*?\)/g, '').replace(/\s+/g, ' ').trim();
const cleanAuthor = a => (!a || a === 'Autor desconhecido') ? '' : String(a).replace(/\(.*?\)/g, '').replace(/\s+/g, ' ').trim();

function cv(g) {
  CVINFO[g.gid] = { gid: g.gid, title: g.title, author: g.author };
  return `<div class="cover" data-cv="${g.gid}" style="--h:${hue(g.gid + g.title)}"><div class="cfb"><i></i><b>${esc(g.title)}</b><small>${esc(g.author || '')}</small></div></div>`;
}
coverHtml = cv;
tile = function (g) {
  const tit = ortoLigada() && g.lang === 'pt' ? modernizar(g.title) : g.title;
  const capa = g.fonte && g.cover ? `<div class="cover"><img src="${esc(g.cover)}" alt="" loading="lazy" decoding="async" referrerpolicy="no-referrer" onerror="this.remove()"><span>${esc(tit)}</span></div>` : cv(g);
  return `<article class="tile">${capa}<div class="tt" title="${esc(tit)}">${esc(tit)}</div>
    <div class="au">${esc(g.author)}${g.lang ? `<span class="tag">${esc(g.lang.toUpperCase())}</span>` : ''}${g.fonte ? `<span class="tag fonte">${esc(FONTE_NOME[g.rotulo || g.fonte])}</span>` : ''}</div><div class="tact">${tileAct(g)}</div></article>`;
};
const _bookCard = bookCard;
bookCard = function (b) {
  const h = _bookCard(b), k = '<article class="card book">', i = h.lastIndexOf('</article>');
  if (!b.gid || !h.startsWith(k) || i < 0) return h;
  return '<article class="card book withcov"><div class="bcov">' + cv(b) + '</div><div class="bmain">' + h.slice(k.length, i) + '</div></article>';
};

async function cvFind(g) {
  const t = cleanTitle(g.title); if (!t) return '';
  const a = cleanAuthor(g.author);
  const r = await api('/api/cover?title=' + encodeURIComponent(t) + (a ? '&author=' + encodeURIComponent(a) : ''));
  const d = await r.json();
  const hit = (d.docs || []).find(x => x.cover_i);
  return hit ? 'https://covers.openlibrary.org/b/id/' + hit.cover_i + '-M.jpg?default=false' : '';
}
function setCover(el, url) {
  const key = el.dataset.cv, img = new Image();
  img.alt = ''; img.referrerPolicy = 'no-referrer';
  img.onload = () => { el.appendChild(img); requestAnimationFrame(() => img.classList.add('in')); };
  img.onerror = () => { if (CV[key] === url) { CV[key] = ''; cvSave(); } };
  img.src = url;
}
function applyCover(key) {
  const url = CV[key];
  document.querySelectorAll('.cover[data-cv="' + key + '"]').forEach(el => {
    el.classList.remove('load');
    if (url && !el.querySelector('img')) setCover(el, url);
  });
}
function cvPump() {
  while (cvBusy < 3 && cvQ.length) {
    const g = cvQ.shift(); cvBusy++;
    cvFind(g).catch(() => null).then(url => {
      cvBusy--;
      if (url !== null) { CV[g.gid] = url; cvSave(); }
      cvPending.delete(String(g.gid));
      applyCover(String(g.gid));
      cvPump();
    });
  }
}
function hydrateCovers() {
  if (!IS_APP) return;
  document.querySelectorAll('.cover[data-cv]:not([data-done])').forEach(el => {
    el.dataset.done = '1';
    const key = el.dataset.cv, g = CVINFO[key]; if (!g) return;
    if (key in CV) { if (CV[key]) setCover(el, CV[key]); return; }
    el.classList.add('load');
    if (!cvPending.has(key)) { cvPending.add(key); cvQ.push(g); cvPump(); }
  });
}

/* ---------- esqueletos de carregamento ---------- */
const SKEL = '<div class="post skel"><div class="sk" style="width:40%"></div><div class="sk"></div><div class="sk" style="width:85%"></div><div class="sk" style="width:60%"></div></div>'.repeat(2);
const _forYou = renderForYou2;
VIEWS.foryou = () => _forYou().replace('<p class="empty">Montando seu feed…</p>', SKEL);
const _libRes = libResults;
libResults = function () { return _libRes().replace('<p class="empty">Buscando…</p>', '<div class="srows">' + '<div class="srow skel" style="flex-direction:column;gap:.2rem"><div class="sk" style="width:50%"></div><div class="sk" style="width:30%"></div></div>'.repeat(3) + '</div>'); };
const _libPaint = libPaint;
libPaint = function () { _libPaint(); hydrateCovers(); };

/* ---------- animação de entrada ao trocar de tela ---------- */
let _sig = '', _enterT;
const _r4 = render;
render = function () {
  _r4();
  const sig = view + (view === 'foryou' ? '|' + (feed.items.length ? 'i' : 'e') : '');
  const m = $('#main');
  if (sig !== _sig) {
    _sig = sig; m.classList.remove('enter'); void m.offsetWidth; m.classList.add('enter');
    clearTimeout(_enterT); _enterT = setTimeout(() => m.classList.remove('enter'), 1300);
  }
  hydrateCovers();
};
(function () { let s = ''; for (let i = 2; i <= 9; i++) s += `#main.enter .feed>:nth-child(${i}),#main.enter #sres>:nth-child(${i}),#main.enter>:nth-child(${i}):not(.feed){animation-delay:${(i - 1) * 55}ms}`; s += '#main.enter .bgrid .tile:nth-child(n){animation-delay:.12s}'; const st = document.createElement('style'); st.textContent = s; document.head.appendChild(st); })();
render();
</script>
<style>
.brgrid{display:grid;grid-template-columns:repeat(auto-fill,minmax(min(100%,430px),1fr));gap:1rem}
.trc.feito{opacity:.72}
.trok{font-size:.82rem;font-weight:700;color:#3f8f55}
.trhead .trtop{display:flex;gap:.9rem;align-items:center}
.tremoji{font-size:2.2rem;width:3.4rem;height:3.4rem;flex:none;display:grid;place-items:center;border-radius:16px;background:color-mix(in srgb,var(--accent) 14%,transparent)}
.trescada{display:grid;grid-template-columns:repeat(6,1fr);gap:.35rem;margin:1rem 0 .8rem}
.trd{display:flex;flex-direction:column;align-items:center;gap:.2rem;text-align:center;padding:.45rem .2rem;border-radius:12px;background:color-mix(in srgb,var(--ink) 5%,transparent);opacity:.55}
.trd span{font-size:1.15rem}.trd small{font-size:.62rem;line-height:1.15}
.trd.ok{opacity:.9}.trd.ok span{color:#3f8f55;font-weight:800}
.trd.on{opacity:1;background:color-mix(in srgb,var(--accent) 18%,transparent);outline:2px solid var(--accent)}
.trnums{display:grid;grid-template-columns:repeat(auto-fit,minmax(150px,1fr));gap:.6rem;margin:.4rem 0 .6rem}
.trnums div{display:flex;flex-direction:column;padding:.55rem .7rem;border-radius:12px;background:color-mix(in srgb,var(--ink) 5%,transparent)}
.trnums small{color:var(--muted);font-size:.74rem}
.trquiz{display:flex;gap:.9rem;align-items:flex-start;margin-top:1rem}
.trquiz.pronto{border:1px solid var(--accent);background:color-mix(in srgb,var(--accent) 8%,var(--card))}
.qz-b{width:min(520px,100%);max-height:calc(100vh - 32px);overflow:auto}
.qz-b h2{margin:.3rem 0 .4rem;font-size:1.3rem}
.qz-top{display:flex;justify-content:space-between;align-items:center;margin-bottom:.4rem}
.qz-tag{font-size:.75rem;letter-spacing:.06em;text-transform:uppercase;color:var(--accent);font-weight:700}
.qz-x{background:none;border:0;color:var(--muted);font-size:1.1rem;cursor:pointer;padding:.3rem .5rem}
.qz-ic{font-size:2.6rem;text-align:center;margin:.2rem 0}
.qz-b>h2,.qz-b>.qz-ic{text-align:center}
.qz-livros{margin:.4rem 0 .8rem;padding-left:1.1rem}.qz-livros li{margin:.2rem 0}
.qz-regras{display:grid;grid-template-columns:repeat(3,1fr);gap:.5rem;margin:.6rem 0}
.qz-regras div{display:flex;flex-direction:column;align-items:center;text-align:center;padding:.55rem .3rem;border-radius:12px;background:color-mix(in srgb,var(--ink) 5%,transparent)}
.qz-regras b{font-size:1.1rem;color:var(--accent)}.qz-regras small{font-size:.72rem;color:var(--muted)}
.qz-p{font-size:1.12rem;line-height:1.4;margin:.3rem 0 1rem}
.qz-ops{display:flex;flex-direction:column;gap:.5rem}
.qz-op{display:flex;gap:.7rem;align-items:center;text-align:left;font:inherit;font-size:.98rem;color:var(--ink);background:color-mix(in srgb,var(--ink) 4%,transparent);border:1px solid color-mix(in srgb,var(--ink) 15%,transparent);border-radius:14px;padding:.75rem .85rem;cursor:pointer;transition:transform .12s,background .15s,border-color .15s}
.qz-op span{flex:none;width:1.8rem;height:1.8rem;border-radius:50%;display:grid;place-items:center;font-weight:700;font-size:.85rem;background:color-mix(in srgb,var(--accent) 15%,transparent);color:var(--accent)}
.qz-op:hover:not(:disabled){border-color:var(--accent);transform:translateY(-1px)}
.qz-op.certa{background:color-mix(in srgb,#3f8f55 22%,transparent);border-color:#3f8f55}.qz-op.certa span{background:#3f8f55;color:#fff}
.qz-op.errada{background:color-mix(in srgb,#c0392b 18%,transparent);border-color:#c0392b}.qz-op.errada span{background:#c0392b;color:#fff}
.qz-op:disabled{cursor:default}
.qz-placar{display:flex;flex-direction:column;align-items:center;margin:.6rem 0;padding:.8rem;border-radius:14px;background:color-mix(in srgb,#c0392b 10%,transparent)}
.qz-placar.ok{background:color-mix(in srgb,#3f8f55 15%,transparent)}
.qz-placar b{font-size:1.6rem}.qz-placar span{color:var(--muted);font-size:.85rem}
.qz-rev{margin:.6rem 0;font-size:.9rem}.qz-rev summary{cursor:pointer;color:var(--accent);font-weight:600}.qz-rev p{margin:.6rem 0}
.qz-carrega{display:flex;flex-direction:column;align-items:center;gap:.6rem;padding:2rem 0;text-align:center}
.qz-spin{width:42px;height:42px;border-radius:50%;border:4px solid color-mix(in srgb,var(--accent) 25%,transparent);border-top-color:var(--accent);animation:qzGira .8s linear infinite}
@keyframes qzGira{to{transform:rotate(360deg)}}
.btn.ghost{background:none;border-color:transparent;color:var(--muted)}
@media(max-width:560px){.qz-f{place-items:end center}.qz-b{border-radius:20px 20px 14px 14px}}
.trmeta{margin-top:.8rem;padding:.7rem .8rem;border-radius:12px;background:color-mix(in srgb,var(--accent) 10%,transparent);display:flex;gap:.7rem;align-items:center;justify-content:space-between;flex-wrap:wrap}
.trmeta>div{display:flex;flex-direction:column;gap:.1rem}
.trsug{margin-top:.8rem;padding:.7rem .8rem;border-radius:12px;background:color-mix(in srgb,var(--accent) 12%,transparent);display:flex;gap:.5rem;flex-wrap:wrap;align-items:center}
.trprox{display:grid;grid-template-columns:repeat(auto-fit,minmax(170px,1fr));gap:.5rem}
.trprox div{display:flex;flex-direction:column;padding:.6rem .8rem;border-radius:12px;border:1px dashed color-mix(in srgb,var(--ink) 25%,transparent);opacity:.75}
.trprox small{color:var(--muted)}
.trmini{display:flex;gap:.9rem;align-items:flex-start}
.onbplano{display:flex!important;flex-direction:row!important;gap:.7rem;align-items:flex-start;margin-top:1.4rem;padding:.8rem;border-radius:14px;background:color-mix(in srgb,var(--accent) 10%,transparent);cursor:pointer;text-align:left}
.onbplano input{width:1.2rem;height:1.2rem;flex:none;margin-top:.15rem;accent-color:var(--accent)}
@media(max-width:560px){.trd small{display:none}}
.brc{display:flex;gap:1rem;padding:1rem;margin:0}
.brc .cover{width:96px;flex:none;margin:0;font-size:.64rem}
.brc .brm{min-width:0;display:flex;flex-direction:column}
.brc h3{font-size:1.1rem;margin:.1rem 0 0}
.brth{font-size:.72rem;font-weight:700;color:var(--accent);text-transform:uppercase;letter-spacing:.07em}
.brc .by{color:var(--muted);font-size:.85rem;margin-bottom:.4rem}
.brc p{margin:0 0 .6rem;font-size:.9rem}
.bdgs{display:flex;gap:.35rem;flex-wrap:wrap;margin-bottom:.6rem}
.bdg{font-size:.7rem;font-weight:700;border-radius:999px;padding:.1rem .6rem;border:1px solid var(--line);color:var(--muted)}
.bdg.v{background:var(--accent);border-color:var(--accent);color:var(--accent-ink)}
.bract{margin-top:auto;display:flex;gap:.4rem;flex-wrap:wrap;align-items:center}
#main.enter #brgrid>*{animation:fadeUp .5s var(--ease) both}
</style>
<script>
/* ====================================================================
   PARTE 5: aba Brasil (um livro para cada tema)
   ==================================================================== */
const norm = s => String(s || '').normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase();
/* id, tema, emoji, título, autor, ano, termo p/ achar no catálogo, ainda protegido?, selo de vestibular 2027, por que ler */
const BRB = [
  { id: 'dc', th: 'Realismo', e: '🎩', t: 'Dom Casmurro', a: 'Machado de Assis', y: 1899, mt: 'dom casmurro', v: '', why: 'Bentinho jura que Capitu o traiu com o melhor amigo. O livro nunca confirma, e a dúvida rende debate há mais de um século.' },
  { id: 'mp', th: 'Ironia e humor', e: '⚰️', t: 'Memórias Póstumas de Brás Cubas', a: 'Machado de Assis', y: 1881, mt: 'bras cubas', v: 'Unicentro 2027', why: 'Quem conta a história é um defunto, e sem nenhuma pressa de ser simpático. Sátira afiada da elite do Império.' },
  { id: 'oc', th: 'Naturalismo', e: '🏘️', t: 'O Cortiço', a: 'Aluísio Azevedo', y: 1890, mt: 'cortico', v: '', why: 'O cortiço é o grande personagem: ambição, miséria e desejo num mesmo quintal do Rio de Janeiro.' },
  { id: 'ir', th: 'Indianismo', e: '🌿', t: 'Iracema', a: 'José de Alencar', y: 1865, mt: 'iracema', v: '', why: 'A “lenda do Ceará”: o amor entre a indígena Iracema e o colonizador Martim, escrito como poema em prosa.' },
  { id: 'lu', th: 'Epopeia', e: '⛵', t: 'Os Lusíadas', a: 'Luís de Camões', y: 1572, mt: 'lusiadas', v: '', why: 'O grande poema épico em língua portuguesa, sobre a viagem de Vasco da Gama à Índia.' },
  { id: 'ef', th: 'Poesia romântica', e: '🪶', t: 'Espumas Flutuantes', a: 'Castro Alves', y: 1870, mt: 'espumas flutuantes', v: '', why: 'Único livro que Castro Alves publicou em vida: poesia de amor e de natureza, de um poeta que ficou famoso como voz abolicionista.' },
  { id: 'pq', th: 'Crítica social', e: '🇧🇷', t: 'Triste Fim de Policarpo Quaresma', a: 'Lima Barreto', y: 1915, mt: 'policarpo quaresma', v: '', why: 'Um patriota exagerado e idealista esbarra na realidade do país. Lima Barreto também está na lista da UFSC 2027, com Clara dos Anjos.' },
  { id: 'os', th: 'Reportagem e história', e: '🏜️', t: 'Os Sertões', a: 'Euclides da Cunha', y: 1902, mt: 'sertoes', v: '', why: 'Nascido da cobertura da Guerra de Canudos, une jornalismo, ciência e literatura numa obra monumental.' },
  { id: 'vs', th: 'Regionalismo', e: '🌵', t: 'Vidas Secas', a: 'Graciliano Ramos', y: 1938, mt: 'vidas secas', v: '', why: 'A família de Fabiano foge da seca no sertão. Prosa seca e enxuta, com a cachorra Baleia como um dos personagens mais lembrados.' },
  { id: 'ma', th: 'Modernismo', e: '🎭', t: 'Macunaíma', a: 'Mário de Andrade', y: 1928, mt: 'macunaima', v: '', why: 'O “herói sem nenhum caráter” mistura lendas indígenas, humor e o Brasil de várias línguas e culturas.' },
  { id: 'gs', th: 'Sertão e linguagem', e: '🐎', t: 'Grande Sertão: Veredas', a: 'Guimarães Rosa', y: 1956, c: true, v: '', why: 'O ex-jagunço Riobaldo conta sua vida num monólogo que reinventa a língua portuguesa.' },
  { id: 'ca', th: 'Realismo social', e: '🌆', t: 'Capitães da Areia', a: 'Jorge Amado', y: 1937, c: true, v: '', why: 'Meninos de rua que vivem num trapiche abandonado em Salvador, entre a violência e a vontade de liberdade.' },
  { id: 'gh', th: 'Introspecção', e: '🪲', t: 'A Paixão Segundo G.H.', a: 'Clarice Lispector', y: 1964, c: true, v: 'Fuvest e UFSC 2027', why: 'Uma mulher entra no quarto da empregada e encontra uma barata. O encontro vira uma crise sobre quem ela é. Seu livro mais popular é A Hora da Estrela.' },
  { id: 'ac', th: 'Teatro', e: '🎪', t: 'Auto da Compadecida', a: 'Ariano Suassuna', y: 1955, c: true, v: '', why: 'João Grilo e Chicó, dois pobres espertos do sertão, enfrentam padre, bispo, cangaceiros e até o Diabo.' },
  { id: 'ai', th: 'Memória e ditadura', e: '📷', t: 'Ainda Estou Aqui', a: 'Marcelo Rubens Paiva', y: 2015, c: true, v: 'UERJ 2027', why: 'O filho conta como a mãe, Eunice, reconstruiu a vida depois do desaparecimento do pai durante a ditadura militar.' },
  { id: 'mm', th: 'Autoria feminina', e: '✒️', t: 'Memórias de Martha', a: 'Júlia Lopes de Almeida', y: 1899, mt: 'martha', v: 'Fuvest 2027', why: 'Romance de 1899 que está na lista da Fuvest 2027, um ciclo que reúne só autoras de língua portuguesa.' },
  { id: 'rn', th: 'Infantil', e: '🧸', t: 'Reinações de Narizinho', a: 'Monteiro Lobato', y: 1931, mt: 'narizinho', v: '', why: 'A porta de entrada para o Sítio do Picapau Amarelo, com Emília, Visconde e a imaginação sem limite.' }
];
const BR = { started: false, filter: 'all', res: {} };

function brAct(b) {
  const r = BR.res[b.id];
  if (b.c) return '<span class="muted small">Obra ainda protegida por direitos autorais.</span>';
  if (r === undefined) return '<span class="muted small">Verificando na biblioteca…</span>';
  if (r > 0) return tileAct({ gid: r });
  return `<span class="muted small">${r === -1 ? 'Sem conexão para verificar.' : 'Não encontrei o texto gratuito.'}</span><button class="btn sm" data-x="psearch" data-q="${esc(b.t)}">Procurar</button>`;
}
function brCard(b, i) {
  const cl = b.y <= 1950;
  return `<article class="card brc" data-br="${b.id}" style="animation-delay:${Math.min(i, 10) * 45}ms">${cv({ gid: 'br_' + b.id, title: b.t, author: b.a })}
    <div class="brm"><div class="brth">${b.e} ${esc(b.th)}</div><h3>${esc(b.t)}</h3><div class="by">${esc(b.a)} · ${b.y}</div>
    <div class="bdgs">${b.v ? `<span class="bdg v">${esc(b.v)}</span>` : ''}${cl ? '<span class="bdg">Clássico</span>' : ''}</div>
    <p>${esc(b.why)}</p><div class="bract">${brAct(b)}</div></div></article>`;
}
function brList() {
  const f = BR.filter;
  return BRB.filter(b => f === 'all' || (f === 'v' && b.v) || (f === 'c' && b.y <= 1950));
}
function renderBrasil() {
  if (!BR.started) { BR.started = true; setTimeout(brResolveAll, 0); }
  const fl = [['all', 'Todos'], ['v', 'Vestibular 2027'], ['c', 'Clássicos']].map(([k, l]) => `<button class="gchip ${BR.filter === k ? 'on' : ''}" data-x="brfilter" data-id="${k}">${l}</button>`).join('');
  return `<section class="card"><h2>Brasil: um livro para cada tema</h2>
    <p class="muted small" style="margin-top:0">Obras de referência da nossa literatura, dos clássicos que atravessam gerações às leituras cobradas nos vestibulares. Quando o texto é de domínio público e está na biblioteca gratuita, dá para ler aqui dentro.</p>
    <div class="gchips" style="margin-top:.4rem">${fl}</div>
    <p class="muted small" style="margin:.8rem 0 0">Selos de 2027 seguem as listas divulgadas por Fuvest, UFSC, UERJ e Unicentro. As listas mudam todo ano, então confira o edital da sua prova.</p></section>
  <div class="brgrid" id="brgrid">${brList().map(brCard).join('')}</div>`;
}
async function brResolve(b) {
  if (b.c || BR.res[b.id] !== undefined) return;
  const last = norm(b.a.split(' ').pop());
  const find = items => items.find(g => norm(g.title).includes(b.mt) && norm(g.author).includes(last));
  try {
    let hit = find(await fetchList({ search: b.a, languages: 'pt' }));
    if (!hit) hit = find(await fetchList({ search: b.mt }));
    BR.res[b.id] = hit ? hit.gid : 0;
  } catch (e) { BR.res[b.id] = -1; }
  const el = document.querySelector('[data-br="' + b.id + '"] .bract');
  if (el) el.innerHTML = brAct(b);
}
async function brResolveAll() {
  const q = BRB.filter(b => !b.c && BR.res[b.id] === undefined);
  const worker = async () => { while (q.length) await brResolve(q.shift()); };
  await Promise.all([worker(), worker(), worker()]);
}
VIEWS.brasil = renderBrasil;
document.addEventListener('click', e => {
  const el = e.target.closest('[data-x="brfilter"]'); if (!el) return;
  BR.filter = el.dataset.id; render();
  Object.keys(BR.res).forEach(k => { if (BR.res[k] === -1) delete BR.res[k]; });
  brResolveAll();
});
render();
</script>
<style>
:root{--ui:'Nunito',system-ui,-apple-system,'Segoe UI',Roboto,sans-serif;--serif:'Lora',Georgia,'Times New Roman',serif}
body{font-family:var(--ui)}
h1,h2,h3,.brand,.big,.ringtxt b,.stat b,.onbbrand,.pquote p,.cfb b,.cover,.rbody h4{font-family:var(--serif)!important}
.rbody article{font-family:var(--serif)!important}
.hl{background:rgba(255,213,79,.5);color:inherit;border-radius:3px;padding:.05em 0;cursor:pointer;-webkit-box-decoration-break:clone;box-decoration-break:clone}
.hl.has{border-bottom:2px solid var(--accent)}
.reader.th-dark .hl{background:rgba(255,213,79,.28)}
@keyframes sheet{from{opacity:0;transform:translate(-50%,16px)}}
.rtool{position:fixed;z-index:70;left:50%;transform:translateX(-50%);bottom:84px;width:max-content;max-width:calc(100vw - 16px);flex-wrap:wrap;justify-content:center;display:flex;gap:.2rem;background:#2a2420;color:#fff;border-radius:12px;padding:.3rem;box-shadow:0 12px 28px -8px rgba(0,0,0,.55);animation:rtsobe .22s var(--ease)}
@keyframes rtsobe{from{opacity:0;transform:translate(-50%,14px)}to{opacity:1;transform:translate(-50%,0)}}
.rtool button{background:none;border:0;color:#fff;font:inherit;font-size:.88rem;font-weight:600;padding:.4rem .7rem;border-radius:8px;cursor:pointer}
.rtool button:hover{background:rgba(255,255,255,.16)}
.hpanel{position:absolute;left:50%;bottom:4.6rem;transform:translateX(-50%);width:min(640px,94vw);max-height:55vh;overflow:auto;z-index:60;background:var(--rbg);color:var(--rink);border:1px solid var(--rline);border-radius:16px;padding:1rem 1.1rem;box-shadow:0 20px 44px -12px rgba(0,0,0,.5);animation:sheet .28s var(--ease)}
.hph{display:flex;justify-content:space-between;align-items:center;margin-bottom:.5rem;font-weight:700}
.hph button{background:none;border:0;color:var(--rmut);font-size:1.4rem;cursor:pointer;line-height:1}
.hpanel blockquote{margin:0 0 .7rem;padding:.3rem .8rem;border-left:3px solid var(--accent);color:var(--rmut);font-style:italic}
.hans{white-space:pre-wrap;line-height:1.6}
.hpa{display:flex;gap:.4rem;flex-wrap:wrap;margin-top:.8rem}
.hli{display:block;width:100%;text-align:left;background:none;border:0;border-top:1px solid var(--rline);padding:.6rem 0;color:var(--rink);cursor:pointer;font:inherit}
.hli small{display:block;color:var(--rmut)}
.gsteps{margin:.4rem 0 .8rem;padding-left:1.2rem;font-size:.88rem;color:var(--muted)}
.gsteps li{margin:.2rem 0}
.gsteps code{background:var(--bg);border:1px solid var(--line);border-radius:6px;padding:0 .3rem}
</style>
<script>
/* ====================================================================
   PARTE 6: grifos com explicação por IA, chave de IA e conta Google
   ==================================================================== */
const CFG = { loaded: false, hasKey: false, googleClientId: '', port: 0 };
async function loadCfg() {
  if (!IS_APP) return;
  try {
    const r = await api('/api/config');
    Object.assign(CFG, await r.json(), { loaded: true });
    if (view === 'settings') render();
  } catch (e) {}
}
async function cfgPost(o) {
  const r = await api('/api/config', { method: 'POST', body: JSON.stringify(o) });
  Object.assign(CFG, await r.json(), { loaded: true });
}
function cfgDo(o, msg) {
  cfgPost(o).then(() => { toast(msg); render(); }).catch(e => toast(e.message));
}

/* ---------- grifos ---------- */
const HS = { sel: null, panel: null, t: null };
const hls = () => (R && R.b.hl) || [];
const flat = x => String(x).replace(/\s+/g, ' ').trim();
const reEsc = s => s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
const fmtAns = t => esc(t).replace(/\*\*(.+?)\*\*/g, '<b>$1</b>');

function paraHtml(t, hs, used) {
  const s = esc(t), rs = [];
  for (const h of hs) {
    if (used.has(h.id)) continue;
    const pat = esc(h.text).split(/\s+/).filter(Boolean).map(reEsc).join('\\s+');
    if (!pat) continue;
    let m = null;
    try { m = new RegExp(pat).exec(s); } catch (e) {}
    if (!m) continue;
    const a = m.index, z = a + m[0].length;
    if (rs.some(r => a < r.z && z > r.a)) continue;
    used.add(h.id); rs.push({ a, z, h });
  }
  rs.sort((x, y) => x.a - y.a);
  let out = '', pos = 0;
  for (const r of rs) {
    out += s.slice(pos, r.a) + `<mark class="hl${r.h.note ? ' has' : ''}" data-hid="${r.h.id}">` + s.slice(r.a, r.z) + '</mark>';
    pos = r.z;
  }
  return out + s.slice(pos);
}
function pageBody() {
  if (!R) return '';
  const hs = hls().filter(h => h.page === R.idx), used = new Set();
  const it = h => h.replace(/(^|[^\w])_([^_<>\n]{1,300}?)_(?=[^\w]|$)/g, '$1<em>$2</em>');
  return R.pages[R.idx].map(x => x.h ? `<h4>${it(esc(x.t))}</h4>` : `<p>${it(paraHtml(x.t, hs, used))}</p>`).join('');
}
function repaintPage() { const a = $('#rbody article'); if (a) a.innerHTML = pageBody(); }
function ctxFor(text, page) {
  const f = (R.pages[page] || []).find(x => flat(x.t).includes(text));
  return f ? flat(f.t).slice(0, 2500) : '';
}
function readerSelection() {
  if (!R) return null;
  const s = getSelection(); if (!s || s.isCollapsed || !s.rangeCount) return null;
  const art = $('#rbody article'); if (!art) return null;
  const rg = s.getRangeAt(0);
  if (!art.contains(rg.commonAncestorContainer)) return null;
  const text = flat(s.toString());
  if (!text || text.length > 600) return null;
  let n = rg.startContainer; n = n.nodeType === 3 ? n.parentElement : n;
  const p = n && n.closest ? n.closest('p, h4') : null;
  return { text, rect: rg.getBoundingClientRect(), ctx: p ? flat(p.textContent).slice(0, 2500) : '', single: !!p && p.contains(rg.endContainer) };
}
function hideTool() { const el = $('#rtool'); if (el) el.remove(); }
function clearSel() { const s = getSelection(); if (s) s.removeAllRanges(); hideTool(); }
function showTool(sel) {
  hideTool();
  // fica presa embaixo, logo acima da barra de páginas, para não ficar sob o menu do próprio celular
  const ft = $('#reader .rfoot');
  const base = ft ? Math.max(0, innerHeight - ft.getBoundingClientRect().top) : 0;
  const el = document.createElement('div');
  el.id = 'rtool'; el.className = 'rtool';
  el.style.bottom = (base + 12) + 'px';
  el.setAttribute('onmousedown', 'event.preventDefault()');
  el.innerHTML = '<button data-x="hlmark">🖍 Grifar</button><button data-x="hlexplain">✨ Significado</button>';
  $('#reader').appendChild(el);
}
document.addEventListener('selectionchange', () => {
  clearTimeout(HS.t);
  HS.t = setTimeout(() => {
    if (!R) return;
    const s = readerSelection();
    if (s) { HS.sel = s; showTool(s); }
    else { const g = getSelection(); if (!g || g.isCollapsed) hideTool(); }
  }, 200);
});

function addHl(sel, note) {
  if (!sel || !R) return null;
  if (!sel.single) { toast('Grife um trecho dentro de um único parágrafo.'); return null; }
  const b = R.b; b.hl = b.hl || [];
  let h = b.hl.find(x => x.page === R.idx && x.text === sel.text);
  if (h) { if (note) h.note = note; }
  else { h = { id: uid(), page: R.idx, text: sel.text, color: 'y', note: note || '', ts: Date.now() }; b.hl.push(h); }
  Store.save(state);
  return h;
}
// um nome próprio: 1 a 4 palavras começando com maiúscula (aceita "de", "da", "do" no meio), sem frase
function ehNome(t) {
  t = String(t || '').replace(/[“”"«».,;:!?()—–]/g, ' ').replace(/\s+/g, ' ').trim();
  if (!t || t.length > 40) return '';
  const w = t.split(' ');
  if (w.length > 4 || !/^\p{Lu}/u.test(w[0])) return '';
  if (!w.every(x => /^\p{Lu}[\p{L}'’-]+$/u.test(x) || /^(de|da|do|das|dos|e|van|von|del|la|le)$/.test(x))) return '';
  if (w.length === 1 && /^(Ele|Ela|Eles|Elas|Você|Eu|Nós|Mas|Quando|Então|Depois|Antes|Não|Sim|Senhor|Senhora|Deus)$/.test(w[0])) return '';
  return t;
}
async function aparencia() {
  const p = HS.panel; if (!p || !R) return;
  const nome = ehNome(p.text), tok = p.tok;
  p.apar = 'loading'; paintPanel();
  let ans = '';
  try {
    const r = await api('/api/ai', { method: 'POST', body: JSON.stringify({ modo: 'aparencia', text: nome, context: p.ctx || '', title: R.b.title, author: R.b.author }) });
    ans = String((await r.json()).text || '').trim();
  } catch (e) { ans = '⚠️ ' + e.message; }
  if (!HS.panel || HS.panel.tok !== tok) return;
  HS.panel.apar = ans || 'Não encontrei como essa pessoa é descrita.'; paintPanel();
}
document.addEventListener('click', e => { if (e.target.closest('[data-g=hlaparencia]')) aparencia(); });
async function explain(o) {
  if (!R) return;
  const b = R.b, tok = {};
  HS.panel = { tok, mode: 'one', text: o.text, ctx: o.ctx || '', sel: o.sel || null, hid: o.hid || null, status: 'loading', ans: '', err: '' };
  paintPanel();
  let ans = '', err = '';
  try {
    const r = await api('/api/ai', { method: 'POST', body: JSON.stringify({ text: o.text, context: o.ctx || '', title: b.title, author: b.author }) });
    ans = String((await r.json()).text || '').trim();
    if (!ans) err = 'A IA não devolveu resposta. Tente de novo.';
  } catch (e) { err = e.message; }
  const p = HS.panel; if (!p || p.tok !== tok) return;
  if (err) { p.status = 'error'; p.err = err; }
  else {
    p.status = 'done'; p.ans = ans;
    if (p.hid) { const h = hls().find(x => x.id === p.hid); if (h) { h.note = ans; Store.save(state); repaintPage(); } }
  }
  paintPanel();
}
function openHl(id) {
  const h = hls().find(x => x.id === id); if (!h) return;
  HS.panel = { tok: {}, mode: 'one', text: h.text, ctx: ctxFor(h.text, h.page), sel: null, hid: h.id, status: h.note ? 'done' : 'idle', ans: h.note || '', err: '' };
  paintPanel();
}
function paintPanel() {
  let el = $('#hpanel'); const p = HS.panel;
  if (!p) { if (el) el.remove(); return; }
  if (!el) { el = document.createElement('div'); el.id = 'hpanel'; el.className = 'hpanel'; $('#reader').appendChild(el); }
  let h = '';
  if (p.mode === 'list') {
    const L = hls().slice().sort((a, b) => a.page - b.page || a.ts - b.ts);
    h = `<div class="hph"><span>Seus grifos (${L.length})</span><button data-x="hlclose" aria-label="Fechar">×</button></div>` +
      (L.length ? L.map(x => `<button class="hli" data-x="hlgo" data-id="${x.id}">“${esc(x.text.length > 110 ? x.text.slice(0, 110) + '…' : x.text)}”<small>Página ${x.page + 1}${x.note ? ' · com explicação' : ''}</small></button>`).join('')
        : '<p>Selecione um trecho do livro para grifar ou pedir o significado.</p>');
  } else {
    const q = p.text.length > 300 ? p.text.slice(0, 300) + '…' : p.text;
    let body = '';
    if (p.status === 'loading') body = '<p>Consultando a IA…</p>';
    else if (p.status === 'error') body = `<p>${esc(p.err)}</p>`;
    else if (p.status === 'done') body = `<div class="hans">${fmtAns(p.ans)}</div>`;
    const a = [];
    if (p.status === 'error' && /Configure/.test(p.err)) a.push('<button class="btn sm primary" data-x="hlsettings">Abrir Ajustes</button>');
    if (p.status !== 'loading') a.push(`<button class="btn sm ${p.status === 'idle' ? 'primary' : ''}" data-x="hlagain">✨ ${p.status === 'done' || p.status === 'error' ? 'Explicar de novo' : 'Explicar'}</button>`);
    if (!p.hid && p.sel) a.push('<button class="btn sm primary" data-x="hlsave">🖍 Grifar e guardar</button>');
    if (p.hid) a.push('<button class="btn sm" data-x="hldel">Remover grifo</button>');
    // parece nome de personagem? mostra como ele é no livro e imagens na internet
    const nome = ehNome(p.text);
    let apar = '';
    if (nome) {
      if (p.apar === 'loading') apar = '<div class="hapar"><b>👤 Como é ' + esc(nome) + '</b><p>Procurando no livro…</p></div>';
      else if (p.apar) apar = `<div class="hapar"><b>👤 Como é ${esc(nome)}</b>${fmtAns(p.apar)}</div>`;
      if (p.apar !== 'loading' && !p.apar) a.push('<button class="btn sm" data-g="hlaparencia">👤 Como é essa pessoa</button>');
      a.push(`<a class="btn sm" data-g="hlimagens" target="_blank" rel="noopener" href="https://www.google.com/search?tbm=isch&q=${encodeURIComponent(nome + ' ' + (R ? R.b.title.replace(/\s*[(:–-].*$/, '') : ''))}">🖼️ Ver imagens</a>`);
    }
    h = `<div class="hph"><span>${p.hid ? 'Trecho grifado' : 'Significado'}</span><button data-x="hlclose" aria-label="Fechar">×</button></div><blockquote>“${esc(q)}”</blockquote>${body}${apar}<div class="hpa">${a.join('')}</div>`;
  }
  el.innerHTML = h;
}

const _renderPage6 = renderPage;
renderPage = function () { HS.panel = null; _renderPage6(); };
const _closeReader6 = closeReader;
closeReader = function (a) { HS.panel = null; hideTool(); _closeReader6(a); };

document.addEventListener('keydown', e => {
  if (e.key === 'Escape' && R && (HS.panel || $('#rtool'))) {
    e.stopImmediatePropagation(); e.preventDefault();
    HS.panel = null; paintPanel(); hideTool();
  }
}, true);

/* ---------- Conta Google: login e cópia dos dados no Google Drive (pasta privada do app) ---------- */
const GS = { loaded: false, available: false, connected: false, email: '', name: '', picture: '', busy: false, last: 0, err: '', poll: null };
async function gStatus() {
  if (!IS_APP) return;
  try { Object.assign(GS, await (await api('/api/google/status')).json(), { loaded: true }); } catch (e) {}
}
function quietSave() { Sync.quiet = true; try { Store.save(state); } finally { Sync.quiet = false; } }
/* ---------- sincronização: JUNTA os dados dos aparelhos (nunca descarta leituras de um deles) ---------- */
const RANK_ST = { want: 0, reading: 1, finished: 2 };
function apagado(id) { if (!state.del) state.del = {}; state.del[id] = Date.now(); }
function mesclar(a, c) {
  const d = defaults(), out = Object.assign({}, d, a);
  const del = Object.assign({}, c.del || {}, a.del || {});
  const limite = Date.now() - 180 * 86400000;
  for (const k in del) if (del[k] < limite) delete del[k];
  out.del = del;
  // registros de leitura: união
  const logs = new Map();
  for (const l of (c.logs || []).concat(a.logs || [])) if (l && !del[l.id]) logs.set(l.id || (l.ts + '|' + l.bookId), l);
  out.logs = [...logs.values()].sort((x, y) => (x.ts || 0) - (y.ts || 0));
  // livros: o mais recente como base, juntando progresso, grifos e anotações
  const cb = new Map((c.books || []).map(b => [b.id, b]));
  const livros = [];
  const junta = (x, y) => {
    const novo = (y.lastRead || 0) > (x.lastRead || 0) ? y : x, velho = novo === x ? y : x;
    const r = Object.assign({}, velho, novo);
    r.currentPage = Math.max(x.currentPage || 0, y.currentPage || 0);
    r.lastRead = Math.max(x.lastRead || 0, y.lastRead || 0) || undefined;
    if ((RANK_ST[velho.status] || 0) > (RANK_ST[novo.status] || 0)) { r.status = velho.status; r.finishedAt = velho.finishedAt; }
    r.finishedAt = r.finishedAt || x.finishedAt || y.finishedAt || null;
    for (const k of ['rating', 'review', 'note']) if (!r[k] && (x[k] || y[k])) r[k] = x[k] || y[k];
    const hl = new Map();
    for (const h of (velho.hl || []).concat(novo.hl || [])) if (h && !del[h.id]) hl.set(h.id, Object.assign({}, hl.get(h.id) || {}, h));
    if (hl.size || r.hl) r.hl = [...hl.values()].sort((p, q) => (p.ts || 0) - (q.ts || 0));
    return r;
  };
  for (const b of a.books || []) { if (del[b.id]) continue; const o = cb.get(b.id); livros.push(o ? junta(b, o) : b); cb.delete(b.id); }
  for (const b of cb.values()) if (!del[b.id]) livros.push(b);
  out.books = livros;
  out.rests = [...new Set([...(a.rests || []), ...(c.rests || [])])].sort();
  // ajustes e perfil: os do aparelho que mudou por último
  const cNovo = (c.mod || 0) > (a.mod || 0);
  for (const k of ['settings', 'profile', 'prefs']) if (cNovo && c[k]) out[k] = c[k];
  out.settings = Object.assign({}, d.settings, out.settings || {});
  // jogo: conquistas, missões e contadores somados sem perder nada
  const ga = a.game || {}, gc = c.game || {}, g = Object.assign({}, gc, ga);
  g.conq = Object.assign({}, gc.conq || {}, ga.conq || {});
  for (const k in gc.conq || {}) if (ga.conq && ga.conq[k]) g.conq[k] = Math.min(ga.conq[k], gc.conq[k]);
  g.cont = Object.assign({}, gc.cont || {}); for (const k in ga.cont || {}) g.cont[k] = Math.max(ga.cont[k] || 0, g.cont[k] || 0);
  g.miss = Object.assign({}, gc.miss || {}); for (const k in ga.miss || {}) g.miss[k] = [...new Set([...(g.miss[k] || []), ...ga.miss[k]])];
  g.bau = Object.assign({}, gc.bau || {}, ga.bau || {});
  if (ga.dia && gc.dia && ga.dia.d === gc.dia.d) { g.dia = Object.assign({}, ga.dia); for (const k in gc.dia) if (k !== 'd') g.dia[k] = Math.max(ga.dia[k] || 0, gc.dia[k] || 0); }
  g.tutVisto = ga.tutVisto || gc.tutVisto; g.iniciado = ga.iniciado || gc.iniciado;
  g.nivel = Math.max(ga.nivel || 0, gc.nivel || 0) || undefined;
  out.game = g;
  // trilha do leitor: degrau do aparelho que mudou por último, livros lidos de todos
  if (a.trilha || c.trilha) {
    const ta = a.trilha || {}, tc = c.trilha || {};
    out.trilha = Object.assign({}, cNovo ? ta : tc, cNovo ? tc : ta);
    out.trilha.feitos = Object.assign({}, tc.feitos || {}, ta.feitos || {});
    out.trilha.gids = Object.assign({}, tc.gids || {}, ta.gids || {});
  }
  out.mod = Math.max(a.mod || 0, c.mod || 0);
  return out;
}
const marca = s => JSON.stringify([(s.books || []).map(b => [b.id, b.status, b.currentPage, b.rp, b.lastRead || 0, (b.hl || []).length, b.rating || 0]),
  (s.logs || []).map(l => l.id).sort(), (s.rests || []).slice().sort(), Object.keys(s.del || {}).sort(), s.settings, s.profile,
  s.game ? [Object.keys(s.game.conq || {}).sort(), JSON.stringify(s.game.cont || {}), Object.keys(s.game.miss || {}).length] : 0]);
function adotar(m) {
  const leitor = typeof R !== 'undefined' && R;
  // com um livro aberto, o leitor continua usando o mesmo livro (só recebe os grifos juntados)
  if (leitor) { const i = m.books.findIndex(b => b.id === R.b.id); if (i >= 0) { const hl = m.books[i].hl; m.books[i] = R.b; if (hl) R.b.hl = hl; } }
  state = m; _map = null;
  quietSave();
  if (!leitor) render();
}
window.Sync = {
  quiet: false, t: null, ult: 0,
  later() { if (!GS.connected || loadFailed) return; clearTimeout(this.t); this.t = setTimeout(() => Sync.push(), 8000); },
  async push() {
    clearTimeout(this.t);
    if (!GS.connected || GS.busy || loadFailed) return false;
    GS.busy = true;
    try {
      // antes de enviar, junta com o que outro aparelho mandou (assim ninguém apaga as leituras do outro)
      let c = null;
      try { const r = await api('/api/google/pull'); const t = r.status === 204 ? '' : await r.text(); if (t) c = JSON.parse(t); } catch (e) {}
      if (c && Array.isArray(c.books)) {
        const m = mesclar(state, c);
        if (marca(m) !== marca(state)) adotar(m);
      }
      quietSave();
      // se não conseguir salvar no disco, não envia: senão a conta receberia o arquivo antigo
      if (saveVoando) await saveVoando.catch(() => {});
      await flushSave({ lancar: true });
      await api('/api/google/push', { method: 'POST' });
      GS.last = Date.now(); GS.err = '';
      return true;
    } catch (e) { GS.err = e.message; return false; }
    finally { GS.busy = false; if (view === 'settings') render(); }
  },
  async pull(manual) {
    if (!GS.connected || GS.busy || loadFailed) return;
    GS.busy = true; this.ult = Date.now();
    let c = null, msg = '', enviar = false;
    try {
      const r = await api('/api/google/pull');
      const txt = r.status === 204 ? '' : await r.text();
      if (txt) { try { c = JSON.parse(txt); } catch (e) {} }
      if (!c || !Array.isArray(c.books)) enviar = true;
      else {
        const m = mesclar(state, c);
        const mudouAqui = marca(m) !== marca(state), mudouLa = marca(m) !== marca(c);
        if (mudouAqui) {
          const novos = m.logs.length - state.logs.length;
          adotar(m);
          msg = novos > 0 ? `Trouxe ${novos} ${novos === 1 ? 'leitura' : 'leituras'} do seu outro aparelho.` : 'Seus dados foram atualizados com os do outro aparelho.';
        }
        if (mudouLa) enviar = true;
        if (!mudouAqui && !mudouLa) msg = manual ? 'Tudo em dia: este aparelho e a sua conta Google têm os mesmos dados.' : '';
      }
      GS.err = '';
    } catch (e) { GS.err = e.message; if (manual) msg = 'Não consegui sincronizar: ' + e.message; }
    finally { GS.busy = false; }
    if (enviar) { const ok = await Sync.push(); if (manual && !msg) msg = ok ? 'Dados deste aparelho guardados na sua conta Google.' : 'Não consegui sincronizar: ' + GS.err; }
    if (!GS.err) GS.last = Date.now();
    if (msg && (manual || /Trouxe|atualizados/.test(msg))) toast(msg);
    if (view === 'settings') render();
  }
};
// confere a nuvem sempre que o app volta para a tela e a cada 2 minutos (o outro aparelho pode ter lido)
setInterval(() => { if (GS.connected && document.visibilityState === 'visible' && Date.now() - Sync.ult > 110000) Sync.pull(false); }, 30000);
document.addEventListener('visibilitychange', () => { if (document.visibilityState === 'visible' && GS.connected && Date.now() - Sync.ult > 15000) Sync.pull(false); });
function gConectado() { clearInterval(GS.poll); toast('Conta Google conectada.'); render(); Sync.pull(false); }
async function googleConnect() {
  if (!GS.available) return toast('O login com Google não está ativado nesta cópia do programa.');
  let u = '';
  try { u = (await (await api('/api/google/start')).json()).url; } catch (e) { return toast(e.message); }
  if (APP.plat === 'android') location.href = u;  // abre no navegador do celular (o Google não aceita login dentro do app)
  toast('Continue o login na página do Google que abriu no navegador.');
  const t0 = Date.now();
  clearInterval(GS.poll);
  GS.poll = setInterval(async () => {
    if (Date.now() - t0 > 300000) { clearInterval(GS.poll); return; }
    const antes = GS.connected; await gStatus();
    if (GS.connected && !antes) gConectado();
  }, 2000);
}
window.googleVoltou = async function (qs) {  // Android: o navegador devolve o login para o app
  try { Object.assign(GS, await (await api('/api/google/finish?' + qs)).json(), { loaded: true }); }
  catch (e) { clearInterval(GS.poll); return toast(e.message); }
  if (GS.connected) gConectado();
};
async function googleLogout() {
  if (!await confirma('Desconectar a conta Google?', 'Seus dados continuam neste aparelho e também na conta. Só para de sincronizar.', { ic: '🔌', ok: 'Desconectar' })) return;
  try { Object.assign(GS, await (await api('/api/google/logout')).json()); } catch (e) { toast(e.message); }
  render();
}

/* ---------- versão e atualização ---------- */
const UPD = { tag: '', notes: '', busy: false };
const verNum = v => String(v || '').replace(/^[vV]?[.\s-]*/, '').split('.').map(n => parseInt(n, 10) || 0);  // aceita v1.2, v.1.2, V 1.2
function isNewer(a, b) { const x = verNum(a), y = verNum(b); for (let i = 0; i < Math.max(x.length, y.length); i++) { const d = (x[i] || 0) - (y[i] || 0); if (d) return d > 0; } return false; }
const siteUrl = () => { const [o, r] = APP.repo.split('/'); return o && r ? 'https://' + o.toLowerCase() + '.github.io/' + r + '/' : ''; };
// arquivo que esta cópia usa: o aviso só aparece quando ele já está publicado na versão nova
const pacoteUpd = () => APP.plat === 'android' ? 'Paginas.apk' : 'Paginas.bat';
async function checkUpdate() {
  // versões de teste (geradas sem número de versão, "1.0") nunca se atualizam sozinhas
  if (!IS_APP || !APP.repo || APP.versao === '1.0' || /teste/.test(location.search)) return;
  try {
    const r = await fetch('https://api.github.com/repos/' + APP.repo + '/releases/latest', { headers: { Accept: 'application/vnd.github+json' } });
    if (!r.ok) return;
    const j = await r.json();
    const temArquivo = (j.assets || []).some(a => a.name === pacoteUpd());
    if (j.tag_name && temArquivo && isNewer(j.tag_name, APP.versao)) {
      UPD.tag = j.tag_name; UPD.notes = String(j.body || '').split('\n').map(x => x.trim()).filter(Boolean)[0] || '';
      UPD.notes = UPD.notes.slice(0, 160);
      atuTela();
      if (view === 'settings') render();
    }
  } catch (e) {}
}
// aviso de versão nova (igual ao do Investe.AI): fica no rodapé até a pessoa atualizar ou tocar em "Depois"
function atuBanner(forcar) {
  if (!UPD.tag || $('#atu-b')) return;
  let ign = ''; try { ign = localStorage.getItem('atu_ignorar') || ''; } catch (e) {}
  if (!forcar && ign === UPD.tag) return;
  const v = UPD.tag.replace(/^[vV]/, ''), and = APP.plat === 'android';
  document.body.insertAdjacentHTML('beforeend', `<div id="atu-b" class="atu-b" role="alert"><div class="atu-ic">⬆️</div><div class="atu-tx"><b>Nova versão ${esc(v)} do Páginas</b><span>Você está na ${esc(APP.versao)}.${UPD.notes ? ' ' + esc(UPD.notes) : ''}</span></div>
    <div class="atu-bts"><button class="btn primary" id="atu-ok">${and ? '⬇ Baixar a versão nova' : 'Atualizar agora'}</button><button class="btn" id="atu-no">Depois</button></div></div>`);
  $('#atu-no').onclick = () => { try { localStorage.setItem('atu_ignorar', UPD.tag); } catch (e) {} $('#atu-b').remove(); };
  $('#atu-ok').onclick = async () => {
    const b = $('#atu-ok'), box = $('#atu-b');
    if (and) {
      location.href = 'https://github.com/' + APP.repo + '/releases/latest/download/Paginas.apk';
      box.querySelector('.atu-tx').innerHTML = '<b>Baixando a versão nova…</b><span>Quando terminar, toque no arquivo <b>Paginas.apk</b> na notificação de download e em <b>Instalar</b>. Seus dados continuam aqui.</span>';
      b.textContent = '⬇ Baixar de novo';
      return;
    }
    b.disabled = true; b.textContent = 'Baixando…';
    try {
      await flushSave(); if (GS.connected) await Sync.push();
      await api('/api/atualizar', { method: 'POST' });
      box.querySelector('.atu-tx').innerHTML = '<b>Atualizado!</b><span>O Páginas vai fechar e abrir de novo já na versão nova.</span>';
      box.querySelector('.atu-bts').remove();
      setTimeout(() => { try { window.close(); } catch (e) {} }, 1800);
    } catch (e) { b.disabled = false; b.textContent = 'Tentar de novo'; toast('Não consegui atualizar: ' + e.message); }
  };
}
async function doUpdate() {
  if (UPD.tag) { ATU.pulou = false; atuTela(); return; }
  if (APP.plat === 'android') { location.href = 'https://github.com/' + APP.repo + '/releases/latest/download/Paginas.apk'; toast('Baixando a versão nova. Abra o arquivo para instalar.'); return; }
  if (UPD.busy) return;
  UPD.busy = true; render();
  try {
    await flushSave(); if (GS.connected) await Sync.push();
    await api('/api/atualizar', { method: 'POST' });
    toast('Atualizado! O Páginas vai reabrir na versão nova.');
    setTimeout(() => { try { window.close(); } catch (e) {} }, 1500);
  } catch (e) { UPD.busy = false; toast('Não consegui atualizar: ' + e.message); render(); }
}
/* ---------- atualização obrigatória (como um "client"): ao achar versão nova, o Páginas se atualiza antes de continuar ---------- */
const ATU = { estado: '', pulou: false };
function atuTela() {
  if (!UPD.tag || ATU.pulou) return;
  // não interrompe uma leitura: espera fechar o livro
  if (R && !$('#reader').hidden) { ATU.pendente = true; return; }
  if (document.getElementById('atu-f')) return;
  const v = UPD.tag.replace(/^[vV]?[.\s-]*/, '');
  document.body.insertAdjacentHTML('beforeend', `<div id="atu-f" class="atu-f" role="alertdialog" aria-modal="true"><div class="atu-c">
    <div class="atu-logo">⬆️</div><h2>Atualização do Páginas</h2>
    <p class="muted">Versão <b>${esc(v)}</b> disponível (você está na ${esc(APP.versao)}).${UPD.notes ? '<br>' + esc(UPD.notes) : ''}</p>
    <div class="mbar atu-barra"><i style="width:3%"></i></div><p class="atu-msg">Preparando…</p><div class="atu-bts"></div></div></div>`);
  atuComeca();
}
function atuMsg(txt, pct, botoes) {
  const f = document.getElementById('atu-f'); if (!f) return;
  f.querySelector('.atu-msg').innerHTML = txt;
  const bar = f.querySelector('.atu-barra');
  bar.classList.toggle('andando', pct === -1);
  if (pct >= 0) bar.querySelector('i').style.width = Math.max(3, Math.min(100, pct)) + '%';
  f.querySelector('.atu-bts').innerHTML = (botoes || []).map(([g, t, pri]) => `<button class="btn ${pri ? 'primary' : ''}" data-g="${g}">${t}</button>`).join('');
}
const atuErroBts = [['aturetry', 'Tentar de novo', true], ['atupula', 'Continuar nesta versão por enquanto']];
async function atuComeca() {
  ATU.estado = 'salvando';
  atuMsg('Guardando suas leituras antes de atualizar…', 8);
  try { await flushSave(); } catch (e) {}
  try { if (GS.connected) await Sync.push(); } catch (e) {}
  if (APP.plat === 'android') {
    const url = 'https://github.com/' + APP.repo + '/releases/latest/download/Paginas.apk';
    if (window.PaginasAndroid && PaginasAndroid.atualizarApp) { ATU.estado = 'baixando'; atuMsg('Baixando a versão nova…', 10); PaginasAndroid.atualizarApp(url); }
    else { location.href = url; atuMsg('Baixando… Quando terminar, toque no <b>Paginas.apk</b> na notificação e em <b>Instalar</b>.', -1, [['aturetry', 'Baixar de novo', true]]); }
    return;
  }
  ATU.estado = 'baixando';
  atuMsg('Baixando e instalando a versão nova… <small class="muted">(leva alguns segundos)</small>', -1);
  try {
    const r = await (await api('/api/atualizar', { method: 'POST', tempo: 180000 })).json();
    ATU.estado = 'pronto';
    atuMsg('✅ Pronto! O Páginas vai fechar e abrir de novo já na versão nova.' + (r && r.exe === false && IS_APP && /Paginas\.exe/i.test(navigator.userAgent + '') ? '' : ''), 100);
    setTimeout(() => { try { window.close(); } catch (e) {} }, 1600);
  } catch (e) {
    ATU.estado = 'erro';
    atuMsg('⚠️ Não consegui atualizar: ' + esc(e.message) + '<br><small class="muted">Confira a internet e tente de novo.</small>', 0, atuErroBts);
  }
}
// respostas do Android (download, permissão e a janela "Atualizar" do sistema)
window.atuAndroid = function (estado, valor) {
  ATU.estado = estado;
  if (estado === 'progresso') atuMsg(`Baixando a versão nova… ${Number(valor) >= 0 ? valor + '%' : ''}`, Number(valor) >= 0 ? 10 + Number(valor) * 0.8 : -1);
  else if (estado === 'permissao') atuMsg('Para se atualizar sozinho, o Páginas precisa de uma permissão (só desta vez):<br><b>ative "Permitir desta fonte"</b> na tela que abriu e volte para cá.', 10, [['aturetry', 'Já permiti, continuar', true], ['atupula', 'Continuar nesta versão por enquanto']]);
  else if (estado === 'instalando') atuMsg('Preparando a instalação…', 94);
  else if (estado === 'confirmar') atuMsg('Toque em <b>Atualizar</b> na janela do Android.<br><small class="muted">Seus livros e leituras continuam aqui. Depois, abra o Páginas de novo.</small>', 97, [['aturetry', 'A janela não apareceu? Tentar de novo']]);
  else if (estado === 'ok') atuMsg('✅ Atualizado! Abra o Páginas de novo.', 100);
  else if (estado === 'cancelado') atuMsg('A atualização foi cancelada.', 0, atuErroBts);
  else if (estado === 'erro') atuMsg('⚠️ Não consegui atualizar: ' + esc(valor || 'erro desconhecido'), 0, atuErroBts);
};
// voltou das configurações do Android depois de dar a permissão: continua sozinho
const _closeReaderAtu = closeReader;
closeReader = function () { const r = _closeReaderAtu.apply(this, arguments); if (ATU.pendente) { ATU.pendente = false; setTimeout(atuTela, 400); } return r; };
document.addEventListener('visibilitychange', () => { if (document.visibilityState === 'visible' && ATU.estado === 'permissao' && document.getElementById('atu-f')) setTimeout(atuComeca, 400); });
document.addEventListener('click', e => {
  const el = e.target.closest('#atu-f [data-g]'); if (!el) return;
  if (el.dataset.g === 'aturetry') atuComeca();
  else if (el.dataset.g === 'atupula') { ATU.pulou = true; const f = document.getElementById('atu-f'); if (f) f.remove(); toast('Tudo bem. Vou tentar atualizar de novo na próxima vez que abrir o Páginas.'); }
});
// procura de novo a cada 3 horas e quando o app volta para a tela (celular que ficou dias aberto)
let _updUlt = Date.now();
setInterval(() => { _updUlt = Date.now(); checkUpdate(); }, 3 * 3600 * 1000);
document.addEventListener('visibilitychange', () => { if (document.visibilityState === 'visible' && Date.now() - _updUlt > 3600 * 1000) { _updUlt = Date.now(); checkUpdate(); } });

/* ---------- Ajustes ---------- */
function settingsAI() {
  if (IS_APP && !CFG.loaded) setTimeout(loadCfg, 0);
  if (IS_APP && !GS.loaded) setTimeout(() => gStatus().then(() => { if (view === 'settings' && GS.loaded) render(); }), 0);
  const status = !IS_APP ? 'disponível só dentro do programa' : !CFG.loaded ? 'verificando…' : CFG.hasKey ? '✅ usando a sua chave da Anthropic' : CFG.proxy ? '✅ pronta para usar' : 'sem IA configurada nesta cópia';
  let gh;
  if (!IS_APP) gh = '<p class="muted small" style="margin-top:0">Disponível só dentro do programa.</p>';
  else if (!GS.loaded) gh = '<p class="muted small" style="margin-top:0">Verificando…</p>';
  else if (!GS.available) gh = `<p class="muted small" style="margin-top:0">O login com Google não está ativado nesta cópia do programa.${siteUrl() ? ` Baixe a versão oficial em <a href="${esc(siteUrl())}" target="_blank" rel="noopener">${esc(siteUrl())}</a>.` : ''}</p>`;
  else if (GS.connected) {
    const quando = GS.busy ? 'sincronizando…' : GS.err ? '⚠️ ' + esc(GS.err) : GS.last ? 'última sincronização às ' + new Date(GS.last).toLocaleTimeString('pt-BR', { hour: '2-digit', minute: '2-digit' }) : 'sincroniza sozinho quando você usa o app';
    gh = `<div class="gacct">${GS.picture ? `<img src="${esc(GS.picture)}" alt="" referrerpolicy="no-referrer">` : '<span class="gav">👤</span>'}<div><b>${esc(GS.name || GS.email)}</b>${GS.name && GS.email ? `<br><span class="muted small">${esc(GS.email)}</span>` : ''}</div></div>
      <p class="muted small">Seus livros, metas, progresso e grifos ficam guardados na sua conta Google (numa pasta privada do Páginas no seu Google Drive) e aparecem iguais no computador e no celular.</p>
      <p class="small" style="margin:.2rem 0 .8rem"><b>Situação:</b> ${quando}</p>
      <div class="bookact"><button class="btn primary" data-x="gsync" ${GS.busy ? 'disabled' : ''}>Sincronizar agora</button><button class="btn danger" data-x="gdisc">Desconectar</button></div>`;
  } else gh = `<p class="muted small" style="margin-top:0">Entre com sua conta Google para guardar seus dados na nuvem e continuar a leitura em outro aparelho (computador ou celular). O login abre no seu navegador.</p>
      <div class="bookact"><button class="btn primary" data-x="gconnect">Entrar com Google</button></div>`;
  const ver = APP.versao.charAt(0) === '_' ? 'em desenvolvimento' : APP.versao;
  const plat = APP.plat === 'android' ? 'Android' : APP.plat === 'windows' ? 'Windows' : '';
  const up = UPD.tag ? `<p style="margin:.4rem 0">🎉 <b>Nova versão ${esc(UPD.tag)} disponível.</b>${UPD.notes ? ' ' + esc(UPD.notes) : ''}</p>
      <div class="bookact"><button class="btn primary" data-x="doupd" ${UPD.busy ? 'disabled' : ''}>${UPD.busy ? 'Atualizando…' : APP.plat === 'android' ? 'Baixar a versão nova' : 'Atualizar agora'}</button></div>` : '';
  return `<section class="card"><h2>Conta Google</h2>${gh}</section>
  <section class="card"><h2>Assistente de IA (significado dos trechos)</h2>
    <p class="muted small" style="margin-top:0">Ao selecionar uma palavra ou frase no leitor, a IA explica o significado. Já vem pronta para usar, sem configurar nada.</p>
    <p style="margin:.2rem 0 .8rem"><b>Situação:</b> ${status}</p>
    <details ${IS_APP && CFG.loaded && !CFG.proxy && !CFG.hasKey ? 'open' : ''}><summary class="small">Usar a minha própria chave da Anthropic (opcional)</summary>
    <p class="muted small">Crie a chave em console.anthropic.com. Ela fica guardada só neste aparelho e não entra no backup. O uso é cobrado na sua conta da API.</p>
    <div class="row"><label style="flex:3">Chave da API<input id="cfgKey" type="password" autocomplete="off" placeholder="${CFG.hasKey ? 'Já configurada. Cole outra para trocar' : 'sk-ant-…'}"></label>
    <button class="btn primary" data-x="cfgkey">Salvar</button>${CFG.hasKey ? '<button class="btn danger" data-x="cfgkeydel">Remover</button>' : ''}</div></details>
  </section>
  <section class="card"><h2>Versão</h2><p class="muted small" style="margin-top:0">Páginas ${esc(ver)}${plat ? ' para ' + plat : ''}${siteUrl() ? ` · <a href="${esc(siteUrl())}" target="_blank" rel="noopener">site do Páginas</a>` : ''}</p>${up}</section>
  <style>.card a{color:var(--accent)}.gacct{display:flex;align-items:center;gap:.7rem;margin:.2rem 0 .4rem}.gacct img,.gacct .gav{width:44px;height:44px;border-radius:50%;object-fit:cover;display:flex;align-items:center;justify-content:center;background:var(--line);font-size:1.3rem}</style>`;
}
const _vsettings6 = VIEWS.settings;
VIEWS.settings = function () { return _vsettings6() + settingsAI(); };

/* ---------- cliques ---------- */
document.addEventListener('click', e => {
  const mk = e.target.closest && e.target.closest('mark.hl');
  if (mk && R) { const s = getSelection(); if (!s || s.isCollapsed) { openHl(mk.dataset.hid); return; } }
  const el = e.target.closest && e.target.closest('[data-x]'); if (!el) return;
  const x = el.dataset.x, id = el.dataset.id;
  switch (x) {
    case 'hlmark': {
      const s = HS.sel; if (!s) break;
      if (addHl(s, '')) { clearSel(); repaintPage(); toast('Trecho grifado.'); }
      break;
    }
    case 'hlexplain': {
      const s = HS.sel; if (!s) break;
      clearSel(); explain({ text: s.text, ctx: s.ctx, sel: s });
      break;
    }
    case 'hlagain': { const p = HS.panel; if (p) explain({ text: p.text, ctx: p.ctx, sel: p.sel, hid: p.hid }); break; }
    case 'hlsave': {
      const p = HS.panel; if (!p || p.hid || !p.sel) break;
      const h = addHl(p.sel, p.status === 'done' ? p.ans : '');
      if (h) { p.hid = h.id; repaintPage(); paintPanel(); }
      break;
    }
    case 'hldel': {
      const p = HS.panel; if (!p || !p.hid || !R) break;
      R.b.hl = hls().filter(h => h.id !== p.hid); apagado(p.hid); Store.save(state);
      HS.panel = null; repaintPage(); paintPanel();
      break;
    }
    case 'hlclose': HS.panel = null; paintPanel(); break;
    case 'hllist': HS.panel = { tok: {}, mode: 'list' }; paintPanel(); break;
    case 'hlgo': {
      const h = hls().find(z => z.id === id); if (!h) break;
      if (h.page !== R.idx) goPage(h.page);
      openHl(id);
      const m = document.querySelector('mark[data-hid="' + id + '"]'); if (m) m.scrollIntoView({ block: 'center' });
      break;
    }
    case 'hlsettings': closeReader(); view = 'settings'; render(); break;
    case 'cfgkey': { const v = ($('#cfgKey').value || '').trim(); if (!v) { toast('Cole a chave primeiro.'); break; } cfgDo({ apiKey: v }, 'Chave salva.'); break; }
    case 'cfgkeydel': cfgDo({ apiKey: '' }, 'Chave removida.'); break;
    case 'gconnect': googleConnect(); break;
    case 'gsync': Sync.pull(true); break;
    case 'gdisc': googleLogout(); break;
    case 'doupd': doUpdate(); break;
  }
});
loadCfg();
if (IS_APP) setTimeout(async () => {
  await gStatus();
  if (GS.connected) {
    for (let i = 0; i < 100 && !window.__booted; i++) await new Promise(r => setTimeout(r, 100));
    Sync.pull(false);
  }
  setTimeout(checkUpdate, 3000);
}, 500);
document.addEventListener('visibilitychange', () => { if (document.visibilityState === 'hidden' && GS.connected) Sync.push(); });
/* ======================================================================
   PARTE 7: tema, jogo (XP, níveis, missões, conquistas), tutorial,
   reflexões e comunidade (amigos, posts, rankings, comunidades)
   ====================================================================== */

/* ---------- tema claro / escuro / automático ---------- */
const temaEscolhido = () => (state.settings && state.settings.tema) || 'auto';
function aplicaTema() {
  const t = temaEscolhido();
  const escuro = t === 'escuro' || (t === 'auto' && matchMedia('(prefers-color-scheme: dark)').matches);
  const h = document.documentElement;
  h.classList.toggle('escuro', escuro); h.classList.toggle('claro', !escuro);
  try { localStorage.setItem('pg_tema', t); } catch (e) {}
  const m = document.querySelector('meta[name=theme-color]');
  if (m) m.content = escuro ? '#1b1815' : '#f6f1e7';
}
try { matchMedia('(prefers-color-scheme: dark)').addEventListener('change', aplicaTema); } catch (e) {}

/* ---------- utilidades ---------- */
const G = () => {
  if (!state.game) state.game = {};
  const g = state.game;
  g.conq = g.conq || {}; g.cont = g.cont || {}; g.miss = g.miss || {};
  if (!g.dia || g.dia.d !== todayStr()) g.dia = { d: todayStr(), ia: 0, quiz: 0, posts: 0, curtidas: 0 };
  return g;
};
function gameConta(k, n) {
  const g = G(); n = n || 1;
  g.cont[k] = (g.cont[k] || 0) + n;
  if (k in g.dia) g.dia[k] += n;
  Store.save(state);
}
const nf = n => Number(n || 0).toLocaleString('pt-BR');
function hashStr(s) { let h = 2166136261; for (let i = 0; i < s.length; i++) { h ^= s.charCodeAt(i); h = Math.imul(h, 16777619); } return h >>> 0; }

/* ---------- números do jogador (tudo calculado a partir dos registros) ---------- */
let _st = null, _stKey = '';
function jogoStats() {
  const g = G();
  const key = state.logs.length + '|' + state.books.length + '|' + JSON.stringify(g.cont) + '|' + Object.keys(g.conq).length + '|' + Object.keys(g.miss).length + '|' + todayStr();
  if (_st && key === _stKey) return _st;
  let min = 0, pg = 0, noite = false, manha = false;
  const logs = state.logs.slice().sort((a, b) => (a.ts || 0) - (b.ts || 0));
  const dias = new Set(); let maxSess = 0, sess = 0, prev = null;
  for (const l of logs) {
    min += l.minutes || 0; pg += l.pages || 0; dias.add(l.date);
    const h = new Date(l.ts || 0).getHours();
    if ((l.minutes || l.pages) && (h >= 22 || h < 4)) noite = true;
    if ((l.minutes || l.pages) && h >= 4 && h < 7) manha = true;
    if (prev && prev.bookId === l.bookId && (l.ts - prev.ts) <= ((l.minutes || 0) * 60000 + 180000)) sess += l.minutes || 0; else sess = l.minutes || 0;
    maxSess = Math.max(maxSess, sess); prev = l;
  }
  let fds = false;
  for (const d of dias) { const dt = new Date(d + 'T12:00:00'); if (dt.getDay() === 6 && dias.has(addDays(d, 1))) { fds = true; break; } }
  const fin = state.books.filter(b => b.status === 'finished').length;
  const hl = state.books.reduce((n, b) => n + ((b.hl || []).length), 0);
  const autores = new Set(state.books.filter(b => b.status === 'finished' || logs.some(l => l.bookId === b.id)).map(b => (b.author || '').toLowerCase()).filter(Boolean)).size;
  let metas = 0; for (const d of dias) if (goalMet(d)) metas++;
  const miss = Object.values(g.miss).reduce((n, l) => n + l.length, 0);
  const s = { min, pg, fin, hl, autores, metas, miss, noite, manha, fds, maxSess, best: Math.max(bestStreak(), computeStreak()), streak: computeStreak(),
    ia: g.cont.ia || 0, quizOk: g.cont.quizOk || 0, posts: g.cont.posts || 0, seguindo: g.cont.seguindo || 0, comunidades: g.cont.comunidades || 0,
    top10: !!g.cont.top10, tut: !!g.cont.tutorial };
  // XP: leitura vale mais; conquistas e missões dão bônus
  let xp = min * 2 + pg + fin * 150 + hl * 5 + s.ia * 3 + s.quizOk * 10 + s.posts * 15 + miss * 40;
  for (const id in g.conq) { const c = CQ_BY[id]; if (c) xp += c[5]; }
  for (const d in g.miss) if (g.miss[d].length >= 3) xp += 60;
  s.xp = xp;
  Object.assign(s, nivelDe(xp));
  _st = s; _stKey = key;
  return s;
}
const xpPara = L => 100 + 40 * (L - 1);
function nivelDe(xp) {
  let L = 1, r = xp;
  while (r >= xpPara(L) && L < 999) { r -= xpPara(L); L++; }
  return { nivel: L, dentro: r, prox: xpPara(L) };
}
const TITULOS = [[1, 'Leitor curioso'], [3, 'Aprendiz de biblioteca'], [5, 'Devorador de páginas'], [8, 'Explorador de mundos'], [12, 'Guardião das estantes'], [16, 'Sábio das letras'], [20, 'Lenda da biblioteca'], [30, 'Imortal da Academia']];
const tituloDe = L => TITULOS.filter(t => L >= t[0]).pop()[1];

/* ---------- conquistas: [id, emoji, nome, descrição, progresso(s) -> [atual, meta], XP] ---------- */
const CQ = [
  ['streak3', '🔥', 'Chama acesa', '3 dias seguidos de leitura', s => [s.best, 3], 50],
  ['streak7', '🔥', 'Semana inteira', '7 dias seguidos de leitura', s => [s.best, 7], 100],
  ['streak14', '🌶️', 'Duas semanas', '14 dias seguidos de leitura', s => [s.best, 14], 180],
  ['streak30', '🌋', 'Hábito de ferro', '30 dias seguidos de leitura', s => [s.best, 30], 300],
  ['streak100', '☄️', 'Lenda da constância', '100 dias seguidos de leitura', s => [s.best, 100], 800],
  ['streak365', '🌞', 'Um ano lendo', '365 dias seguidos de leitura', s => [s.best, 365], 2000],
  ['min60', '⏱️', 'Primeira hora', '1 hora de leitura no total', s => [s.min, 60], 40],
  ['min600', '⌛', 'Dez horas de mundos', '10 horas de leitura', s => [s.min, 600], 150],
  ['min3000', '🕰️', 'Cinquenta horas', '50 horas de leitura', s => [s.min, 3000], 400],
  ['min6000', '🏛️', 'Cem horas de biblioteca', '100 horas de leitura', s => [s.min, 6000], 800],
  ['pg100', '📄', 'Cem páginas', '100 páginas lidas', s => [s.pg, 100], 40],
  ['pg1000', '📚', 'Mil páginas', '1.000 páginas lidas', s => [s.pg, 1000], 200],
  ['pg5000', '🗻', 'Montanha de papel', '5.000 páginas lidas', s => [s.pg, 5000], 600],
  ['liv1', '🏁', 'Primeiro da estante', 'Termine um livro', s => [s.fin, 1], 100],
  ['liv5', '🎖️', 'Cinco histórias', 'Termine 5 livros', s => [s.fin, 5], 250],
  ['liv10', '🏆', 'Dez livros', 'Termine 10 livros', s => [s.fin, 10], 500],
  ['liv25', '👑', 'Devorador de livros', 'Termine 25 livros', s => [s.fin, 25], 1000],
  ['hl1', '🖍️', 'Marca-texto', 'Grife o primeiro trecho', s => [s.hl, 1], 20],
  ['hl50', '🖌️', 'Colecionador de frases', 'Grife 50 trechos', s => [s.hl, 50], 200],
  ['ia1', '✨', 'Curiosidade', 'Peça à IA o significado de um trecho', s => [s.ia, 1], 20],
  ['ia30', '🔎', 'Detetive das palavras', 'Use a IA 30 vezes', s => [s.ia, 30], 150],
  ['quiz1', '🧠', 'Primeira resposta', 'Acerte um quiz na aba Para você', s => [s.quizOk, 1], 20],
  ['quiz25', '🎓', 'Sabe-tudo', 'Acerte 25 quizzes', s => [s.quizOk, 25], 250],
  ['noite', '🦉', 'Coruja', 'Leia depois das 22h', s => [s.noite ? 1 : 0, 1], 30],
  ['manha', '🐦', 'Madrugador', 'Leia antes das 7h da manhã', s => [s.manha ? 1 : 0, 1], 30],
  ['marat', '🏃', 'Maratona', 'Leia 60 minutos seguidos', s => [s.maxSess, 60], 80],
  ['fds', '🛋️', 'Fim de semana literário', 'Leia no sábado e no domingo', s => [s.fds ? 1 : 0, 1], 40],
  ['meta10', '🎯', 'Na mosca', 'Cumpra a meta diária em 10 dias', s => [s.metas, 10], 120],
  ['meta50', '🏹', 'Arqueiro da leitura', 'Cumpra a meta diária em 50 dias', s => [s.metas, 50], 400],
  ['autores5', '🗺️', 'Explorador', 'Leia livros de 5 autores diferentes', s => [s.autores, 5], 120],
  ['missoes10', '📜', 'Missão cumprida', 'Complete 10 missões diárias', s => [s.miss, 10], 120],
  ['missoes100', '🗡️', 'Aventureiro', 'Complete 100 missões diárias', s => [s.miss, 100], 500],
  ['nivel5', '⭐', 'Nível 5', 'Chegue ao nível 5', s => [s.nivel, 5], 0],
  ['nivel10', '🌟', 'Nível 10', 'Chegue ao nível 10', s => [s.nivel, 10], 0],
  ['nivel20', '💫', 'Nível 20', 'Chegue ao nível 20', s => [s.nivel, 20], 0],
  ['post1', '💬', 'Primeira palavra', 'Publique algo na Comunidade', s => [s.posts, 1], 30],
  ['post10', '📣', 'Voz ativa', 'Publique 10 vezes', s => [s.posts, 10], 120],
  ['seg1', '🤝', 'Primeira amizade', 'Siga um leitor', s => [s.seguindo, 1], 30],
  ['seg10', '👥', 'Clube do livro', 'Siga 10 leitores', s => [s.seguindo, 10], 100],
  ['comun1', '🏘️', 'Em comunidade', 'Entre numa comunidade de leitura', s => [s.comunidades, 1], 30],
  ['top10', '🥇', 'Destaque da cidade', 'Fique entre os 10 da sua cidade na semana', s => [s.top10 ? 1 : 0, 1], 200],
  ['tutorial', '🧭', 'Guia completo', 'Termine o tutorial do Páginas', s => [s.tut ? 1 : 0, 1], 20],
];
const CQ_BY = Object.fromEntries(CQ.map(c => [c[0], c]));

/* ---------- missões diárias ---------- */
function hojeLido() {
  const t = todayStr(); let m = 0, p = 0;
  for (const l of state.logs) if (l.date === t) { m += l.minutes || 0; p += l.pages || 0; }
  if (typeof R !== 'undefined' && R) { m += Math.floor(R.secs / 60); p += R.pagesAcc || 0; }
  return { m, p };
}
function grifosHoje() {
  const ini = new Date(todayStr() + 'T00:00:00').getTime();
  return state.books.reduce((n, b) => n + (b.hl || []).filter(h => (h.ts || 0) >= ini).length, 0);
}
const MP = {
  ler15: { e: '📖', t: 'Leia 15 minutos', alvo: 15, prog: () => hojeLido().m },
  ler30: { e: '📖', t: 'Leia 30 minutos', alvo: 30, prog: () => hojeLido().m },
  pag10: { e: '📄', t: 'Leia 10 páginas', alvo: 10, prog: () => hojeLido().p },
  pag25: { e: '📄', t: 'Leia 25 páginas', alvo: 25, prog: () => hojeLido().p },
  meta: { e: '🎯', t: 'Cumpra sua meta do dia', alvo: 1, prog: () => goalMet(todayStr()) ? 1 : 0 },
  grifo: { e: '🖍️', t: 'Grife 2 trechos', alvo: 2, prog: grifosHoje },
  ia: { e: '✨', t: 'Peça à IA o significado de uma palavra', alvo: 1, prog: () => G().dia.ia },
  quiz: { e: '🧠', t: 'Responda um quiz em Para você', alvo: 1, prog: () => G().dia.quiz },
  post: { e: '💬', t: 'Compartilhe algo na Comunidade', alvo: 1, prog: () => G().dia.posts, social: true },
  curtir: { e: '❤️', t: 'Curta 3 posts de outros leitores', alvo: 3, prog: () => G().dia.curtidas, social: true },
};
function missoesHoje() {
  const t = todayStr(), h = hashStr(t + (state.profile && state.profile.name || ''));
  const leitura = ['ler15', 'ler30', 'pag10', 'pag25', 'meta'];
  const outras = ['grifo', 'ia', 'quiz'].concat(SOC.token ? ['post', 'curtir'] : []);
  const a = leitura[h % leitura.length];
  const b = outras[(h >>> 4) % outras.length];
  const rest = outras.filter(x => x !== b);
  const c = rest[(h >>> 9) % rest.length];
  return [a, b, c].map(id => {
    const m = MP[id], v = Math.min(m.alvo, m.prog() || 0);
    return { id, ...m, v, ok: v >= m.alvo };
  });
}

/* ---------- verificação: conquistas e missões novas ---------- */
let _jogoT = null, _jogoAndando = false;
function agendaJogo() { clearTimeout(_jogoT); _jogoT = setTimeout(verificaJogo, 700); }
function verificaJogo() {
  if (_jogoAndando || loadFailed || !window.__booted) return;
  _jogoAndando = true;
  try {
    const g = G(), t = todayStr(), novas = [];
    // missões
    const feitas = g.miss[t] || [];
    for (const m of missoesHoje()) if (m.ok && !feitas.includes(m.id)) { feitas.push(m.id); novas.push({ tipo: 'missao', e: m.e, nome: 'Missão cumprida!', desc: m.t, xp: 40 }); }
    if (feitas.length) g.miss[t] = feitas;
    if (feitas.length >= 3 && !g.bau) g.bau = {};
    if (feitas.length >= 3 && g.bau && !g.bau[t]) { g.bau[t] = 1; novas.push({ tipo: 'bau', e: '🎁', nome: 'Baú do dia!', desc: 'Você completou as 3 missões de hoje.', xp: 60 }); }
    _st = null;
    // conquistas (mais de uma rodada: uma conquista pode subir o nível e liberar outra)
    const primeira = !g.iniciado;
    for (let volta = 0; volta < 3; volta++) {
      const s = jogoStats(); let achou = false;
      for (const c of CQ) {
        if (g.conq[c[0]]) continue;
        const [v, meta] = c[4](s);
        if (v >= meta) { g.conq[c[0]] = Date.now(); achou = true; if (!primeira) novas.push({ tipo: 'conq', e: c[1], nome: c[2], desc: c[3], xp: c[5] }); _st = null; }
      }
      if (!achou) break;
    }
    const nv = jogoStats().nivel;
    if (g.nivel && nv > g.nivel && !primeira && !novas.some(x => x.nome === 'Nível ' + nv)) novas.push({ tipo: 'nivel', e: '⬆️', nome: 'Nível ' + nv + '!', desc: tituloDe(nv), xp: 0 });
    const mudou = novas.length || primeira || g.nivel !== nv;
    g.nivel = nv;
    if (primeira) { g.iniciado = Date.now(); const n = Object.keys(g.conq).length; if (n) setTimeout(() => toast(`Você já tem ${n} ${n === 1 ? 'conquista' : 'conquistas'} e está no nível ${nv}! Veja em Estatísticas.`), 2500); }
    if (mudou) { Sync.quiet = !novas.length; try { Store.save(state); } finally { Sync.quiet = false; } }
    if (novas.length) { CEL.fila.push(...novas); celebra(); socPerfilDepois(); if (view === 'today' && !R) render(); }
  } finally { _jogoAndando = false; }
}

/* ---------- comemoração ---------- */
const CEL = { fila: [], aberta: false };
function celebra() {
  if (CEL.aberta || !CEL.fila.length) return;
  const c = CEL.fila.shift(); CEL.aberta = true;
  const el = document.createElement('div');
  el.id = 'cel'; el.className = 'cel';
  const cores = ['#e08a5c', '#e0b04a', '#7bc08a', '#6aa6e0', '#c47bd6'];
  const conf = Array.from({ length: 28 }, (_, i) => `<i style="left:${(i * 37) % 100}%;background:${cores[i % 5]};animation-delay:${(i % 7) * 0.08}s;--r:${(i * 53) % 360}deg"></i>`).join('');
  const rot = { conq: 'Conquista desbloqueada', missao: 'Missão diária', bau: 'Recompensa', nivel: 'Você subiu de nível', trilha: 'Trilha do Leitor' }[c.tipo];
  el.innerHTML = `<div class="celconf">${conf}</div><div class="celbox"><small>${rot}</small><div class="cele">${c.e}</div><h2>${esc(c.nome)}</h2><p>${esc(c.desc)}</p>${c.xp ? `<b class="celxp">+${c.xp} XP</b>` : ''}
    <div class="bookact" style="justify-content:center">${c.tipo === 'conq' && SOC.token ? '<button class="btn" data-g="celshare">Compartilhar</button>' : ''}<button class="btn primary" data-g="celok">Continuar</button></div></div>`;
  el.dataset.nome = c.nome; el.dataset.e = c.e;
  document.body.appendChild(el);
  try { if (navigator.vibrate) navigator.vibrate(60); } catch (e) {}
}
function fechaCel() { const el = $('#cel'); if (el) el.remove(); CEL.aberta = false; setTimeout(celebra, 250); }

/* ---------- cartão do jogo na aba Hoje ---------- */
function cartaoJogo() {
  const s = jogoStats(), ms = missoesHoje(), g = G(), feitas = (g.miss[todayStr()] || []).length;
  const pct = Math.round(s.dentro / s.prox * 100);
  const nconq = Object.keys(g.conq).length;
  return `<section class="card jogo" id="jogo">
    <div class="jtop"><div class="jlvl"><span>${s.nivel}</span></div><div style="flex:1;min-width:0"><b>${esc(tituloDe(s.nivel))}</b>
      <div class="xpbar"><i style="width:${pct}%"></i></div><small class="muted">${nf(s.dentro)} / ${nf(s.prox)} XP para o nível ${s.nivel + 1} · ${nf(s.xp)} XP no total</small></div>
      <button class="jstreak" data-g="irconq" title="Sequência de dias">🔥<b>${s.streak}</b></button></div>
    <div class="jmiss"><div class="jmh"><b>Missões de hoje</b><span class="muted small">${feitas}/3 ${feitas >= 3 ? '· 🎁 baú aberto!' : '· complete as 3 e ganhe um baú'}</span></div>
      ${ms.map(m => `<div class="jm ${m.ok ? 'ok' : ''}"><span class="jme">${m.ok ? '✅' : m.e}</span><div style="flex:1"><div>${esc(m.t)}</div><div class="mbar"><i style="width:${Math.round(m.v / m.alvo * 100)}%"></i></div></div><small>${m.v}/${m.alvo}</small><small class="jxp">+40</small></div>`).join('')}
    </div>
    <div class="jfoot"><button class="btn sm" data-g="irconq">🏅 Conquistas (${nconq}/${CQ.length})</button>${SOC.url ? '<button class="btn sm" data-g="irrank">🏆 Rankings</button>' : ''}</div>
  </section>${cartaoReflexao()}`;
}
function gradeConquistas() {
  const s = jogoStats(), g = G();
  const l = CQ.map(c => {
    const [v, meta] = c[4](s), ok = !!g.conq[c[0]];
    return `<div class="cq ${ok ? 'ok' : ''}" title="${esc(c[3])}"><div class="cqe">${ok ? c[1] : '🔒'}</div><b>${esc(c[2])}</b><small>${esc(c[3])}</small>
      ${ok ? `<small class="cqd">${new Date(g.conq[c[0]]).toLocaleDateString('pt-BR')}</small>` : `<div class="mbar"><i style="width:${Math.min(100, Math.round(v / meta * 100))}%"></i></div><small>${nf(Math.min(v, meta))}/${nf(meta)}</small>`}</div>`;
  }).join('');
  return `<section class="card" id="conq"><h2>🏅 Conquistas <span class="muted small">${Object.keys(g.conq).length} de ${CQ.length}</span></h2><div class="cqgrid">${l}</div></section>`;
}

/* ---------- reflexões (notificações e cartão do dia) ---------- */
let _refl = null;
function reflexoes() {
  if (_refl) return _refl;
  try { _refl = JSON.parse(document.getElementById('reflexoes').textContent); } catch (e) { _refl = []; }
  return _refl;
}
function reflexaoDoDia() { const l = reflexoes(); return l.length ? l[hashStr('r' + todayStr()) % l.length] : null; }
function cartaoReflexao() {
  const r = reflexaoDoDia(); if (!r) return '';
  return `<section class="card refl"><small class="muted">💭 Reflexão do dia</small><p>${esc(r.t)}</p>${r.a ? `<small class="muted">— ${esc(r.a)}</small>` : ''}
    ${SOC.token ? '<div style="margin-top:.5rem"><button class="btn sm" data-g="reflshare">💬 Comentar com a comunidade</button></div>' : ''}</section>`;
}
const notifCfg = () => Object.assign({ on: false, horas: ['09:00', '20:00'] }, state.settings.reflex || {});
async function aplicaNotif(avisar) {
  const c = notifCfg();
  try {
    if (APP.plat === 'android' && window.PaginasAndroid && PaginasAndroid.agendarReflexoes) {
      PaginasAndroid.agendarReflexoes(JSON.stringify(c));
    } else if (IS_APP) {
      const r = await api('/api/notif', { method: 'POST', body: JSON.stringify(c) });
      await r.json();
    }
    if (avisar) toast(c.on ? `Pronto: reflexões às ${c.horas.join(' e ')}.` : 'Reflexões desligadas.');
  } catch (e) { toast('Não consegui agendar as reflexões: ' + e.message); }
}

/* ---------- tutorial ---------- */
const TUT_PASSOS = [
  { t: 'Bem-vindo(a) ao Páginas! 📖', x: 'Em 1 minuto eu te mostro onde fica cada coisa. Você pode pular quando quiser e rever em Ajustes.' },
  { sel: '.tab[data-v=today]', v: 'today', t: 'Hoje', x: 'Sua meta do dia, a sequência de dias seguidos 🔥 e o cronômetro. Leia um pouco todo dia para não perder a sequência.' },
  { sel: '#jogo', v: 'today', t: 'Nível, XP e missões', x: 'Cada minuto lido dá XP e sobe o seu nível. Todo dia aparecem 3 missões novas: complete as três e ganhe um baú de bônus.' },
  { sel: '.tab[data-v=trilha]', v: 'trilha', t: 'Trilha do Leitor 🧭', x: 'Seu nível de leitor e um plano de livros no seu ritmo: começa com textos curtos e simples e fica mais desafiador aos poucos. Leia os livros do degrau para subir de nível.' },
  { sel: '.tab[data-v=foryou]', v: 'foryou', t: 'Para você', x: 'Um feed com sugestões de livros, frases, curiosidades e quizzes, misturado com os posts dos seus amigos.' },
  { sel: '.tab[data-v=social]', v: 'social', t: 'Comunidade', x: 'Siga outros leitores, publique resenhas e frases, entre em comunidades de leitura e dispute os rankings da sua cidade, do estado, do país e do mundo.' },
  { sel: '.tab[data-v=library]', v: 'library', t: 'Pesquisar', x: 'Milhares de livros gratuitos para ler aqui dentro. Busque por título, autor ou tema.' },
  { sel: '.tab[data-v=shelf]', v: 'shelf', t: 'Estante', x: 'Seus livros. No leitor, selecione um trecho para grifar 🖍, pedir o significado à IA ✨ ou compartilhar 💬.' },
  { sel: '.tab[data-v=stats]', v: 'stats', t: 'Estatísticas e conquistas', x: 'Seus números de leitura e as conquistas para desbloquear. Tem conquista para coruja, madrugador, maratona e muito mais.' },
  { sel: '.tab[data-v=settings]', v: 'settings', t: 'Ajustes', x: 'Tema claro ou escuro, sua conta Google (para sincronizar e usar a Comunidade) e as reflexões diárias.' },
  { t: 'Tudo pronto! 🎉', x: 'Comece pela aba Pesquisar ou pela Estante e leia alguns minutos hoje. Boa leitura!' },
];
const TUT = { i: -1 };
function tutorialInicia() { TUT.i = 0; tutorialMostra(); }
function tutorialFim(concluiu) {
  TUT.i = -1; const el = $('#tut'); if (el) el.remove();
  const g = G(); g.tutVisto = 1;
  if (concluiu && !g.cont.tutorial) gameConta('tutorial'); else Store.save(state);
  view = state.trilha && state.trilha.on && !state.trilha.vistaTut ? 'trilha' : 'today';
  if (state.trilha) state.trilha.vistaTut = 1;
  render(); window.scrollTo(0, 0);
}
function tutorialMostra() {
  const p = TUT_PASSOS[TUT.i]; if (!p) return tutorialFim(true);
  if (p.v && view !== p.v) { view = p.v; render(); }
  let el = $('#tut');
  if (!el) { el = document.createElement('div'); el.id = 'tut'; document.body.appendChild(el); }
  const alvo = p.sel ? document.querySelector(p.sel) : null;
  if (alvo) alvo.scrollIntoView({ block: 'nearest', inline: 'center' });
  const n = TUT_PASSOS.length;
  const caixa = `<div class="tutbox"><small class="muted">${TUT.i + 1} de ${n}</small><h3>${esc(p.t)}</h3><p>${esc(p.x)}</p>
    <div class="bookact">${TUT.i < n - 1 ? '<button class="btn" data-g="tutpular">Pular</button>' : ''}${TUT.i > 0 ? '<button class="btn" data-g="tutvolta">Voltar</button>' : ''}<button class="btn primary" data-g="tutprox">${TUT.i === n - 1 ? 'Começar' : 'Próximo'}</button></div></div>`;
  requestAnimationFrame(() => {
    if (alvo) {
      const r = alvo.getBoundingClientRect(), pad = 6;
      const lt = Math.max(4, r.left - pad), tp = Math.max(4, r.top - pad);
      const w = Math.min(innerWidth - 8, r.width + pad * 2), h = Math.min(innerHeight * 0.6, r.height + pad * 2);
      const embaixo = tp + h + 220 < innerHeight;
      el.innerHTML = `<div class="tutspot" style="left:${lt}px;top:${tp}px;width:${w}px;height:${h}px"></div>${caixa}`;
      const bx = el.querySelector('.tutbox');
      bx.style.top = (embaixo ? tp + h + 12 : Math.max(8, tp - bx.offsetHeight - 12)) + 'px';
      bx.style.left = Math.max(8, Math.min(innerWidth - bx.offsetWidth - 8, lt + w / 2 - bx.offsetWidth / 2)) + 'px';
    } else {
      el.innerHTML = `<div class="tutspot meio"></div>${caixa}`;
      const bx = el.querySelector('.tutbox'); bx.classList.add('meio');
    }
  });
}
addEventListener('resize', () => { if (TUT.i >= 0) tutorialMostra(); });

/* ======================================================================
   COMUNIDADE (servidor social do Páginas)
   ====================================================================== */
const SOC = { url: '__SOCIAL__', token: '', eu: null, aba: 'feed', feed: null, feedErr: '', desc: false, rank: null, rq: { tipo: 'tempo', periodo: 'semana', escopo: 'cidade' },
  pessoas: null, pq: '', comus: null, cq: '', comu: null, perfil: null, coment: {}, carregando: false, sid: '', ultimoPulso: 0, entrando: false };
if (SOC.url.charAt(0) === '_') SOC.url = '';
SOC.url = SOC.url.replace(/\/+$/, '');
try { SOC.token = localStorage.getItem('pg_soc') || ''; SOC.eu = JSON.parse(localStorage.getItem('pg_soc_eu') || 'null'); } catch (e) {}
function socGuarda() { try { localStorage.setItem('pg_soc', SOC.token || ''); localStorage.setItem('pg_soc_eu', JSON.stringify(SOC.eu)); } catch (e) {} }
async function socApi(path, o) {
  o = o || {};
  if (!SOC.url) throw new Error('A Comunidade ainda não foi ativada nesta versão.');
  const h = { 'Content-Type': 'application/json' };
  if (SOC.token) h.Authorization = 'Bearer ' + SOC.token;
  let r;
  try { r = await fetch(SOC.url + path, { method: o.method || 'GET', headers: h, body: o.body ? JSON.stringify(o.body) : undefined }); }
  catch (e) { throw new Error('Sem conexão com a Comunidade. Confira a internet.'); }
  let j = {}; try { j = await r.json(); } catch (e) {}
  if (r.status === 401 && path !== '/auth/google') { SOC.token = ''; SOC.eu = null; socGuarda(); }
  if (!r.ok) throw new Error(j.erro || ('Erro ' + r.status));
  return j;
}
async function socEntrar(silencioso) {
  if (SOC.entrando) return;
  if (!SOC.url) return silencioso || toast('A Comunidade ainda não foi ativada nesta versão.');
  if (!GS.connected) { if (!silencioso) { toast('Primeiro entre com sua conta Google.'); googleConnect(); } return; }
  SOC.entrando = true; if (view === 'social') render();
  try {
    const at = (await (await api('/api/google/token')).json()).token;
    const j = await socApi('/auth/google', { method: 'POST', body: { access_token: at, tz: -new Date().getTimezoneOffset() } });
    SOC.token = j.token; SOC.eu = j.eu; socGuarda();
    SOC.feed = null; socPerfilDepois(true);
    if (!silencioso) toast('Bem-vindo(a) à Comunidade, ' + (j.eu.nome || '').split(' ')[0] + '!');
  } catch (e) { if (!silencioso) toast(e.message); }
  finally { SOC.entrando = false; if (view === 'social') render(); }
}
let _perfT = null, _perfUlt = 0;
function socPerfilDepois(ja) {
  if (!SOC.token) return;
  clearTimeout(_perfT);
  _perfT = setTimeout(async () => {
    _perfUlt = Date.now();
    const s = jogoStats(), lendo = state.books.filter(b => b.status === 'reading').sort((a, b) => (b.lastRead || 0) - (a.lastRead || 0))[0];
    try { await socApi('/perfil', { method: 'POST', body: { nivel: s.nivel, conquistas: Object.keys(G().conq).length, lendo: lendo ? lendo.title : '' } }); } catch (e) {}
  }, ja ? 500 : Math.max(5000, 300000 - (Date.now() - _perfUlt)));
}

/* ---------- tempo de leitura contado pelo servidor (vale para os rankings) ---------- */
async function socLeitura() {
  if (!SOC.token) return;
  const lendo = typeof R !== 'undefined' && R;
  try {
    if (lendo && (!SOC.sid || SOC.sidLivro !== R.b.id)) {
      if (SOC.sid) { try { await socApi('/leitura/fim', { method: 'POST', body: { sid: SOC.sid } }); } catch (e) {} }
      const j = await socApi('/leitura/inicio', { method: 'POST', body: { livro: R.b.title, autor: R.b.author } });
      SOC.sid = j.sid; SOC.sidLivro = R.b.id; SOC.ultimoPulso = Date.now();
    } else if (lendo && SOC.sid) {
      const ativo = document.visibilityState === 'visible' && Date.now() - R.lastAct < 120000;
      if (ativo && Date.now() - SOC.ultimoPulso >= 58000) {
        SOC.ultimoPulso = Date.now();
        const j = await socApi('/leitura/pulso', { method: 'POST', body: { sid: SOC.sid } });
        if (j.streak != null && SOC.eu) { SOC.eu.streak = j.streak; socGuarda(); }
      }
    } else if (!lendo && SOC.sid) {
      const sid = SOC.sid; SOC.sid = '';
      await socApi('/leitura/fim', { method: 'POST', body: { sid } });
    }
  } catch (e) { if (/encerrada/.test(e.message)) SOC.sid = ''; }
}
setInterval(socLeitura, 5000);

/* ---------- desenho dos posts ---------- */
const TIPO_POST = { texto: ['💬', ''], resenha: ['⭐', 'Resenha'], frase: ['❝', 'Frase'], pagina: ['📄', 'Trecho'], pergunta: ['❓', 'Pergunta'], progresso: ['📈', 'Progresso'], conquista: ['🏅', 'Conquista'] };
function avatar(u, cls) {
  const ini = esc(((u && u.nome) || '?').trim().charAt(0).toUpperCase());
  return u && u.foto ? `<img class="av ${cls || ''}" src="${esc(u.foto)}" alt="" loading="lazy" decoding="async" referrerpolicy="no-referrer">` : `<span class="av ${cls || ''}" style="--h:${hashStr((u && u.id) || '') % 360}">${ini}</span>`;
}
function quando(ts) {
  const d = Date.now() / 1000 - ts;
  if (d < 60) return 'agora'; if (d < 3600) return Math.floor(d / 60) + ' min'; if (d < 86400) return Math.floor(d / 3600) + ' h';
  if (d < 7 * 86400) return Math.floor(d / 86400) + ' d';
  return new Date(ts * 1000).toLocaleDateString('pt-BR', { day: '2-digit', month: 'short' });
}
function socPostHtml(p) {
  const [ic, rot] = TIPO_POST[p.tipo] || TIPO_POST.texto;
  const corpo = p.tipo === 'frase' || p.tipo === 'pagina'
    ? `<blockquote class="spq">${esc(p.texto)}</blockquote>`
    : `<p class="spt">${esc(p.texto)}</p>`;
  const livro = p.livro ? `<button class="splv" data-g="buscalivro" data-q="${esc(p.livro)}">📘 ${esc(p.livro)}${p.livro_autor ? ' · ' + esc(p.livro_autor) : ''}${p.pagina ? ' · pág. ' + p.pagina : ''}</button>` : '';
  const nota = p.nota ? `<span class="spst">${'★'.repeat(p.nota)}${'☆'.repeat(5 - p.nota)}</span>` : '';
  const com = SOC.coment[p.id];
  return `<article class="post spost" data-sp="${esc(p.id)}">
    <div class="sph">${avatar(p.autor)}<div style="flex:1;min-width:0"><button class="spn" data-g="perfil" data-id="${esc(p.autor.id)}">${esc(p.autor.nome)}</button> <span class="lv">nv ${p.autor.nivel || 1}</span>
      <div class="muted small">${rot ? ic + ' ' + rot + ' · ' : ''}${quando(p.criado)}${p.comunidade ? ` · <button class="spc" data-g="comu" data-id="${esc(p.comunidade.id)}">${esc(p.comunidade.emoji || '📚')} ${esc(p.comunidade.nome)}</button>` : ''}</div></div>
      <button class="spm" data-g="postmenu" data-id="${esc(p.id)}" aria-label="Mais opções">⋯</button></div>
    <div class="pbody">${nota}${corpo}${livro}</div>
    <div class="spa"><button class="${p.curti ? 'on' : ''}" data-g="curtir" data-id="${esc(p.id)}">${p.curti ? '❤️' : '🤍'} ${p.curtidas || ''}</button>
      <button data-g="coments" data-id="${esc(p.id)}">💬 ${p.comentarios || ''}</button></div>
    ${com ? `<div class="spcm">${com.lista ? com.lista.map(c => `<div class="cmi">${avatar(c.autor, 'sm')}<div><button class="spn" data-g="perfil" data-id="${esc(c.autor.id)}">${esc(c.autor.nome)}</button> ${esc(c.texto)} <small class="muted">${quando(c.criado)}</small>${c.meu ? ` <button class="lnk" data-g="cmdel" data-id="${esc(c.id)}" data-p="${esc(p.id)}">apagar</button>` : ''}</div></div>`).join('') || '<p class="muted small">Seja o primeiro a comentar.</p>' : '<p class="muted small">Carregando…</p>'}
      <form class="cmf" data-p="${esc(p.id)}"><input name="t" maxlength="500" placeholder="Escreva um comentário…" autocomplete="off"><button class="btn sm primary">Enviar</button></form></div>` : ''}
  </article>`;
}
function achaPost(id) {
  for (const l of [SOC.feed, SOC.comu && SOC.comu.posts, SOC.perfil && SOC.perfil.posts]) if (l) { const p = l.find(x => x.id === id); if (p) return p; }
  return null;
}
function repintaPost(id) {
  const p = achaPost(id); if (!p) return;
  document.querySelectorAll(`[data-sp="${CSS.escape(id)}"]`).forEach(el => { el.outerHTML = socPostHtml(p); });
}

/* ---------- compor post ---------- */
const COMP = { aberto: false, d: {} };
function abrirComposer(d) {
  if (!SOC.token) { view = 'social'; render(); return toast('Entre na Comunidade para publicar.'); }
  COMP.d = Object.assign({ tipo: 'texto', texto: '', livro: '', livro_autor: '', gid: '', pagina: 0, nota: 0, comunidade: (SOC.aba === 'comu' && SOC.comu && SOC.comu.comunidade.eu_membro) ? SOC.comu.comunidade.id : '' }, d || {});
  COMP.aberto = true; pintaComposer();
}
function pintaComposer() {
  let el = $('#scomp');
  if (!COMP.aberto) { if (el) el.remove(); return; }
  if (!el) { el = document.createElement('div'); el.id = 'scomp'; el.className = 'smodal'; document.body.appendChild(el); }
  const d = COMP.d;
  const livros = state.books.filter(b => b.status !== 'want' || b.lastRead).slice(0, 40);
  const comus = (SOC.minhas || []);
  el.innerHTML = `<form class="smbox" id="compForm"><div class="hph"><span>Nova publicação</span><button type="button" data-g="compfecha" aria-label="Fechar">×</button></div>
    <div class="ctipos">${['texto', 'resenha', 'frase', 'pergunta', 'pagina'].map(t => `<button type="button" class="chip ${d.tipo === t ? 'on' : ''}" data-g="comptipo" data-v="${t}">${TIPO_POST[t][0]} ${TIPO_POST[t][1] || 'Texto'}</button>`).join('')}</div>
    ${d.tipo === 'resenha' ? `<div class="cstars">${[1, 2, 3, 4, 5].map(n => `<button type="button" class="star ${n <= d.nota ? 'on' : ''}" data-g="compnota" data-v="${n}">★</button>`).join('')}</div>` : ''}
    <textarea id="compTxt" rows="${d.tipo === 'pagina' ? 7 : 4}" maxlength="2000" placeholder="${{ texto: 'O que você está pensando sobre o que lê?', resenha: 'O que achou do livro? (sem spoilers, por favor!)', frase: 'Cole a frase que te marcou', pergunta: 'Pergunte algo aos outros leitores', pagina: 'Cole o trecho que quer compartilhar' }[d.tipo]}">${esc(d.texto)}</textarea>
    <label class="small">Livro (opcional)<select id="compLivro"><option value="">Nenhum</option>${livros.map(b => `<option value="${esc(b.id)}" ${b.title === d.livro ? 'selected' : ''}>${esc(b.title)}</option>`).join('')}${d.livro && !livros.some(b => b.title === d.livro) ? `<option value="__x" selected>${esc(d.livro)}</option>` : ''}</select></label>
    <label class="small">Publicar em<select id="compComu"><option value="">Meu perfil (seguidores)</option>${comus.map(c => `<option value="${esc(c.id)}" ${c.id === d.comunidade ? 'selected' : ''}>${esc(c.emoji)} ${esc(c.nome)}</option>`).join('')}</select></label>
    <div class="bookact" style="justify-content:flex-end"><button type="button" class="btn" data-g="compfecha">Cancelar</button><button class="btn primary" ${COMP.enviando ? 'disabled' : ''}>${COMP.enviando ? 'Publicando…' : 'Publicar'}</button></div></form>`;
  setTimeout(() => { const t = $('#compTxt'); if (t) t.focus(); }, 30);
}
function lerComposer() {
  const d = COMP.d, t = $('#compTxt'), lv = $('#compLivro'), cm = $('#compComu');
  if (t) d.texto = t.value;
  if (lv && lv.value && lv.value !== '__x') { const b = state.books.find(x => x.id === lv.value); if (b) { d.livro = b.title; d.livro_autor = b.author || ''; d.gid = b.gid || ''; } }
  else if (lv && !lv.value) { d.livro = ''; d.livro_autor = ''; d.gid = ''; }
  if (cm) d.comunidade = cm.value;
}
async function publicar() {
  lerComposer();
  const d = COMP.d;
  if ((d.texto || '').trim().length < 2) return toast('Escreva alguma coisa antes de publicar.');
  COMP.enviando = true; pintaComposer();
  try {
    const j = await socApi('/posts', { method: 'POST', body: d });
    COMP.aberto = false; COMP.enviando = false; pintaComposer();
    if (SOC.feed) SOC.feed.unshift(j.post);
    if (SOC.comu && SOC.comu.comunidade.id === d.comunidade) SOC.comu.posts.unshift(j.post);
    gameConta('posts'); toast('Publicado!');
    if (view === 'social' || view === 'foryou') render();
  } catch (e) { COMP.enviando = false; pintaComposer(); toast(e.message); }
}

/* ---------- carregar dados ---------- */
async function carrega(fn) {
  try { await fn(); SOC.erro = ''; } catch (e) { SOC.erro = e.message; SOC.erroEm = Date.now(); toast(e.message); }
  SOC.carregando = false;
  if (view === 'social' || view === 'foryou') render();
}
// não tenta de novo sozinho por 15 s depois de um erro (evita repetir pedidos sem parar)
const podeCarregar = () => !SOC.carregando && Date.now() - (SOC.erroEm || 0) > 15000;
const falhou = () => SOC.erro && !podeCarregar() ? `<div class="card empty">${esc(SOC.erro)}<br><button class="btn sm" data-g="retry">Tentar de novo</button></div>` : SKEL;
async function carregaFeed(mais) {
  const antes = mais && SOC.feed && SOC.feed.length ? '?antes=' + SOC.feed[SOC.feed.length - 1].criado : '';
  const j = await socApi('/feed' + antes);
  let posts = j.posts;
  if (!mais && posts.length < 5) { const d = await socApi('/descobrir'); const ids = new Set(posts.map(p => p.id)); posts = posts.concat(d.posts.filter(p => !ids.has(p.id))); SOC.desc = true; }
  SOC.feed = mais ? (SOC.feed || []).concat(posts) : posts;
  SOC.feedFim = j.posts.length < 30;
}
async function carregaMinhas() { SOC.minhas = (await socApi('/comunidades?minhas=1')).comunidades; G().cont.comunidades = SOC.minhas.length; }

/* ---------- tela da Comunidade ---------- */
const ESCOPOS = [['amigos', '👥 Amigos'], ['cidade', '🏙️ Cidade'], ['estado', '🗺️ Estado'], ['pais', '🏳️ País'], ['global', '🌎 Mundo']];
let _nomePais = null;
function nomePais(c) { try { _nomePais = _nomePais || new Intl.DisplayNames(['pt-BR'], { type: 'region' }); return _nomePais.of(c); } catch (e) { return c; } }
function renderSocial() {
  if (!SOC.url) return `<section class="card"><h2>Comunidade</h2><p class="muted">A Comunidade (amigos, posts, rankings e comunidades de leitura) ainda não foi ativada nesta versão do Páginas. Ela chega numa próxima atualização.</p></section>`;
  if (!SOC.token) {
    if (GS.connected && !SOC.entrando && !SOC.tentou) { SOC.tentou = true; setTimeout(() => socEntrar(true), 0); }
    return `<section class="card center socin"><div style="font-size:3rem">👥</div><h2>Leia junto com outras pessoas</h2>
      <p class="muted">Siga amigos, compartilhe frases e resenhas, entre em comunidades de leitura e dispute os rankings da sua cidade, do estado, do país e do mundo.</p>
      <p class="small muted">Os rankings usam só o tempo lido no leitor do Páginas, contado pelo servidor, para ninguém conseguir inventar horas.</p>
      <button class="btn primary" data-g="socentrar" ${SOC.entrando ? 'disabled' : ''}>${SOC.entrando ? 'Entrando…' : GS.connected ? 'Entrar na Comunidade' : 'Entrar com Google'}</button></section>`;
  }
  const abas = [['feed', '🏠 Feed'], ['rank', '🏆 Rankings'], ['pessoas', '👥 Amigos'], ['comus', '🏘️ Comunidades'], ['eu', '👤 Perfil']];
  let h = `<div class="stabs">${abas.map(([k, l]) => `<button class="chip ${SOC.aba === k || (SOC.aba === 'comu' && k === 'comus') || (SOC.aba === 'perfil' && k === 'pessoas') ? 'on' : ''}" data-g="saba" data-v="${k}">${l}</button>`).join('')}</div>`;
  if (SOC.aba === 'feed') h += telaFeed();
  else if (SOC.aba === 'rank') h += telaRank();
  else if (SOC.aba === 'pessoas') h += telaPessoas();
  else if (SOC.aba === 'comus') h += telaComus();
  else if (SOC.aba === 'comu') h += telaComu();
  else if (SOC.aba === 'perfil' || SOC.aba === 'eu') h += telaPerfil();
  return `<div class="feed social">${h}</div>`;
}
function caixaPublicar(dica) {
  return `<button class="card scomp" data-g="compor">${avatar(SOC.eu)}<span class="muted">${esc(dica || 'Compartilhe o que você está lendo…')}</span></button>`;
}
function telaFeed() {
  if (!SOC.feed) { if (podeCarregar()) { SOC.carregando = true; carrega(() => Promise.all([carregaFeed(false), carregaMinhas()])); } return caixaPublicar() + falhou(); }
  return caixaPublicar() + (SOC.desc && SOC.feed.length ? '<p class="muted small" style="margin:.2rem .3rem .8rem">Novidades de leitores de todo lugar. Siga pessoas e entre em comunidades para montar o seu feed.</p>' : '') +
    (SOC.feed.length ? SOC.feed.map(socPostHtml).join('') : '<div class="card empty">Ainda não há publicações. Que tal a primeira?</div>') +
    (SOC.feed.length && !SOC.feedFim ? '<p class="center"><button class="btn" data-g="feedmais">Ver mais</button></p>' : '');
}
function fmtValor(v, tipo) {
  if (tipo === 'streak') return v + (v === 1 ? ' dia' : ' dias');
  const m = Math.round(v / 60); return m >= 60 ? (Math.floor(m / 60) + ' h ' + (m % 60) + ' min') : (m + ' min');
}
function telaRank() {
  const q = SOC.rq;
  const sel = (k, op) => `<div class="rsel">${op.map(([v, l]) => `<button class="chip ${q[k] === v ? 'on' : ''}" data-g="rq" data-k="${k}" data-v="${v}">${l}</button>`).join('')}</div>`;
  let h = `<section class="card"><h2>🏆 Rankings de leitura</h2>
    ${sel('tipo', [['tempo', '⏱️ Tempo lendo'], ['streak', '🔥 Sequência']])}
    ${q.tipo === 'tempo' ? sel('periodo', [['semana', 'Últimos 7 dias'], ['mes', '30 dias'], ['total', 'Desde sempre']]) : ''}
    ${sel('escopo', ESCOPOS)}
    <p class="muted small" style="margin:.4rem 0 0">Só conta o tempo lido no leitor do Páginas, medido pelo servidor a cada minuto (máximo de 8 h por dia). A cidade vem da sua conexão de internet.</p></section>`;
  const r = SOC.rank;
  const chave = q.tipo + q.periodo + q.escopo;
  if (!r || r.chave !== chave) {
    if (podeCarregar()) { SOC.carregando = true; carrega(async () => { try { const j = await socApi(`/ranking?tipo=${q.tipo}&periodo=${q.periodo}&escopo=${q.escopo}`); j.chave = chave; SOC.rank = j; if (q.escopo === 'cidade' && q.tipo === 'tempo' && q.periodo === 'semana' && j.eu && j.eu.pos && j.eu.pos <= 10 && j.eu.valor >= 600 && j.lista.length >= 3 && !G().cont.top10) gameConta('top10'); } finally { SOC.carregando = false; } }); }
    return h + falhou();
  }
  const local = { cidade: r.local.cidade, estado: r.local.estado, pais: nomePais(r.local.pais) }[q.escopo];
  const med = p => p === 1 ? '🥇' : p === 2 ? '🥈' : p === 3 ? '🥉' : p;
  const linha = x => `<button class="rk ${x.usuario.id === SOC.eu.id ? 'eu' : ''}" data-g="perfil" data-id="${esc(x.usuario.id)}"><span class="rkp">${x.pos ? med(x.pos) : '–'}</span>${avatar(x.usuario, 'sm')}<span class="rkn">${esc(x.usuario.nome)}<small class="muted"> ${esc([x.usuario.cidade, x.usuario.estado].filter(Boolean).join(', '))}</small></span><b>${fmtValor(x.valor, r.tipo)}</b></button>`;
  h += `<section class="card"><h3 style="margin-bottom:.6rem">${esc(ESCOPOS.find(e => e[0] === q.escopo)[1])}${local ? ': ' + esc(local) : ''}</h3>
    ${r.lista.length ? r.lista.map(linha).join('') : '<p class="muted">Ninguém leu neste período ainda. Leia alguns minutos e seja o primeiro!</p>'}
    ${r.eu && !r.lista.some(x => x.usuario.id === SOC.eu.id) ? '<div class="rksep">⋯</div>' + linha(r.eu) : ''}
    ${q.escopo === 'amigos' && r.lista.length <= 1 ? '<p class="small muted">Siga outros leitores na aba Amigos para disputar com eles.</p>' : ''}</section>`;
  return h;
}
function cartaoPessoa(u) {
  return `<div class="pess">${avatar(u)}<button class="pessn" data-g="perfil" data-id="${esc(u.id)}"><b>${esc(u.nome)}</b><small class="muted">nível ${u.nivel} · 🔥 ${u.streak} · ${u.horas} h lidas${u.cidade ? ' · ' + esc(u.cidade) : ''}</small></button>
    ${u.id !== (SOC.eu && SOC.eu.id) ? `<button class="btn sm ${u.eu_sigo ? '' : 'primary'}" data-g="seguir" data-id="${esc(u.id)}" data-v="${u.eu_sigo ? 1 : 0}">${u.eu_sigo ? 'Seguindo' : 'Seguir'}</button>` : ''}</div>`;
}
function telaPessoas() {
  if (!SOC.pessoas) { if (podeCarregar()) { SOC.carregando = true; carrega(async () => { try { SOC.pessoas = (await socApi('/usuarios?q=' + encodeURIComponent(SOC.pq))).usuarios; } finally { SOC.carregando = false; } }); } }
  return `<section class="card"><h2>👥 Encontre leitores</h2>
    <form class="fsearch" id="pessForm"><input id="pessQ" type="search" value="${esc(SOC.pq)}" placeholder="Nome de um amigo…" autocomplete="off"><button class="btn primary">Buscar</button></form>
    <p class="muted small">${SOC.pq ? 'Resultados' : 'Sugestões perto de você'}</p>
    ${SOC.pessoas ? (SOC.pessoas.length ? SOC.pessoas.map(cartaoPessoa).join('') : '<p class="muted">Ninguém encontrado.</p>') : '<p class="muted">Carregando…</p>'}
    <div class="bookact" style="margin-top:.6rem"><button class="btn sm" data-g="lista" data-v="seguindo" data-id="${esc(SOC.eu.id)}">Quem eu sigo</button><button class="btn sm" data-g="lista" data-v="seguidores" data-id="${esc(SOC.eu.id)}">Meus seguidores</button></div></section>`;
}
function cartaoComu(c) {
  return `<button class="comuc" data-g="comu" data-id="${esc(c.id)}"><span class="comue">${esc(c.emoji || '📚')}</span><span style="flex:1;min-width:0"><b>${esc(c.nome)}</b><small class="muted">${c.membros} ${c.membros === 1 ? 'membro' : 'membros'} · ${c.posts} posts${c.eu_membro ? ' · ✓ você participa' : ''}</small>${c.descricao ? `<small>${esc(c.descricao)}</small>` : ''}</span></button>`;
}
function telaComus() {
  if (!SOC.comus) { if (podeCarregar()) { SOC.carregando = true; carrega(async () => { try { const [a] = await Promise.all([socApi('/comunidades?q=' + encodeURIComponent(SOC.cq)), carregaMinhas()]); SOC.comus = a.comunidades; } finally { SOC.carregando = false; } }); } }
  const minhas = SOC.minhas || [];
  return `${minhas.length ? `<section class="card"><h2>Minhas comunidades</h2>${minhas.map(cartaoComu).join('')}</section>` : ''}
    <section class="card"><h2>🏘️ Comunidades de leitura</h2>
    <form class="fsearch" id="comuForm"><input id="comuQ" type="search" value="${esc(SOC.cq)}" placeholder="Tema, livro ou autor…" autocomplete="off"><button class="btn primary">Buscar</button></form>
    ${SOC.comus ? (SOC.comus.length ? SOC.comus.map(cartaoComu).join('') : '<p class="muted">Nenhuma comunidade encontrada. Crie a primeira!</p>') : '<p class="muted">Carregando…</p>'}</section>
    <section class="card"><h2>Criar comunidade</h2><form id="novaComu" class="ncomu">
      <div class="row"><label style="flex:0 0 5rem">Emoji<input name="emoji" maxlength="4" value="📚"></label><label style="flex:1">Nome<input name="nome" maxlength="60" required placeholder="Ex.: Clube do Machado de Assis"></label></div>
      <label>Tema<input name="tema" maxlength="60" placeholder="Ex.: literatura brasileira, terror, vestibular…"></label>
      <label>Descrição<textarea name="descricao" rows="2" maxlength="300" placeholder="Sobre o que vocês vão conversar?"></textarea></label>
      <button class="btn primary">Criar</button></form></section>`;
}
function telaComu() {
  const c = SOC.comu;
  if (!c) return falhou();
  const k = c.comunidade;
  return `<section class="card comuh"><button class="lnk" data-g="saba" data-v="comus">← Comunidades</button><div class="comut"><span class="comue big">${esc(k.emoji || '📚')}</span><div style="flex:1"><h2 style="margin:0">${esc(k.nome)}</h2><small class="muted">${k.membros} membros · ${k.posts} posts${k.tema ? ' · ' + esc(k.tema) : ''}</small></div>
    <button class="btn ${k.eu_membro ? '' : 'primary'}" data-g="comuentra" data-id="${esc(k.id)}" data-v="${k.eu_membro ? 1 : 0}">${k.eu_membro ? 'Sair' : 'Participar'}</button></div>${k.descricao ? `<p>${esc(k.descricao)}</p>` : ''}</section>
    ${k.eu_membro ? caixaPublicar('Escreva para a comunidade ' + k.nome + '…') : ''}
    ${c.posts.length ? c.posts.map(socPostHtml).join('') : '<div class="card empty">Nenhuma publicação ainda.</div>'}`;
}
function telaPerfil() {
  const alvo = SOC.aba === 'eu' ? SOC.eu.id : SOC.perfilId;
  const P = SOC.perfil;
  if (!P || P.usuario.id !== alvo) {
    if (podeCarregar()) { SOC.carregando = true; carrega(async () => { try { SOC.perfil = await socApi('/usuarios/' + encodeURIComponent(alvo)); } finally { SOC.carregando = false; } }); }
    return falhou();
  }
  const u = P.usuario, eu = u.eu;
  const local = [u.cidade, u.estado, u.pais ? nomePais(u.pais) : ''].filter(Boolean).join(', ');
  return `<section class="card perf">${avatar(u, 'lg')}<div style="flex:1;min-width:0"><h2 style="margin:0">${esc(u.nome)}</h2><small class="muted">Nível ${u.nivel} · ${esc(tituloDe(u.nivel))}${local ? ' · ' + esc(local) : ''}</small>
      ${u.bio ? `<p style="margin:.4rem 0">${esc(u.bio)}</p>` : ''}${u.lendo ? `<p class="small" style="margin:.3rem 0">📖 Lendo: <b>${esc(u.lendo)}</b></p>` : ''}
      <div class="pstats"><span><b>🔥 ${u.streak}</b>sequência</span><span><b>${u.horas} h</b>lidas</span><span><b>${u.conquistas}</b>conquistas</span><button data-g="lista" data-v="seguidores" data-id="${esc(u.id)}"><b>${u.seguidores}</b>seguidores</button><button data-g="lista" data-v="seguindo" data-id="${esc(u.id)}"><b>${u.seguindo}</b>seguindo</button></div>
      <div class="bookact">${eu ? '<button class="btn sm" data-g="editbio">✏️ Editar perfil</button><button class="btn sm" data-g="socsair">Sair da Comunidade</button>'
        : `<button class="btn sm ${u.eu_sigo ? '' : 'primary'}" data-g="seguir" data-id="${esc(u.id)}" data-v="${u.eu_sigo ? 1 : 0}">${u.eu_sigo ? 'Seguindo' : 'Seguir'}</button><button class="btn sm" data-g="bloquear" data-id="${esc(u.id)}" data-v="${u.bloqueado ? 1 : 0}">${u.bloqueado ? 'Desbloquear' : 'Bloquear'}</button>`}</div></div></section>
    ${P.lista ? `<section class="card"><h3>${P.lista.titulo}</h3>${P.lista.usuarios.length ? P.lista.usuarios.map(cartaoPessoa).join('') : '<p class="muted">Ninguém por aqui ainda.</p>'}</section>` : ''}
    ${eu ? caixaPublicar() : ''}
    ${P.posts.length ? P.posts.map(socPostHtml).join('') : '<div class="card empty">Nenhuma publicação ainda.</div>'}
    ${eu ? '<p class="center"><button class="btn sm danger" data-g="apagaconta">Apagar minha conta da Comunidade</button></p>' : ''}`;
}

/* ---------- posts dos amigos dentro do "Para você" ---------- */
function misturaSocial(html) {
  if (!SOC.token || !SOC.feed || !SOC.feed.length || feed.filter === 'saved') return html;
  const partes = html.split('<article class="post"');
  if (partes.length < 3) return html;
  const sp = SOC.feed.slice(0, 8);
  let out = partes[0], k = 0;
  for (let i = 1; i < partes.length; i++) {
    out += '<article class="post"' + partes[i];
    if (i % 3 === 0 && k < sp.length) out += socPostHtml(sp[k++]);
  }
  return out;
}

/* ---------- ligações com as telas que já existem ---------- */
const _vToday7 = VIEWS.today;
VIEWS.today = () => cartaoJogo() + _vToday7();
const _vStats7 = VIEWS.stats;
VIEWS.stats = () => _vStats7() + gradeConquistas();
const _vFor7 = VIEWS.foryou;
VIEWS.foryou = () => {
  if (SOC.token && !SOC.feed && podeCarregar()) { SOC.carregando = true; carrega(async () => { try { await carregaFeed(false); } finally { SOC.carregando = false; } }); }
  const h = _vFor7();
  const comp = SOC.token ? caixaPublicar() : '';
  return misturaSocial(h.replace('<div class="stories">', comp + '<div class="stories">'));
};
VIEWS.social = renderSocial;
const _vSet7 = VIEWS.settings;
VIEWS.settings = () => {
  const t = temaEscolhido(), n = notifCfg();
  const ap = `<section class="card"><h2>Aparência</h2><div class="rsel">${[['auto', '🌗 Automático'], ['claro', '☀️ Claro'], ['escuro', '🌙 Escuro']].map(([v, l]) => `<button class="chip ${t === v ? 'on' : ''}" data-g="tema" data-v="${v}">${l}</button>`).join('')}</div>
    <p class="muted small" style="margin:.5rem 0 0">Automático segue o tema do celular ou do computador.</p>
    <label class="tgl" style="margin-top:.9rem"><input type="checkbox" data-g="orto" ${ortoLigada() ? 'checked' : ''}> Ortografia atual nos livros antigos</label>
    <p class="muted small" style="margin:.3rem 0 0">Livros em português escritos antes de 1943 aparecem com a escrita de hoje (<i>elle</i> → ele, <i>pharmacia</i> → farmácia). Desligue para ler a grafia original.</p></section>
    <section class="card"><h2>💭 Reflexões</h2><p class="muted small" style="margin-top:0">Notificações com frases e perguntas que puxam o pensamento crítico, ${APP.plat === 'android' ? 'no celular' : 'no Windows'}, mesmo com o app fechado.</p>
      <label class="tgl"><input type="checkbox" id="notOn" ${n.on ? 'checked' : ''} data-g="notif"> Receber reflexões</label>
      <div class="row" style="margin-top:.4rem">${[0, 1, 2].map(i => `<label style="flex:1">${i + 1}º horário<input type="time" class="notH" value="${esc(n.horas[i] || '')}" ${n.on ? '' : 'disabled'}></label>`).join('')}</div>
      <div class="bookact" style="margin-top:.5rem"><button class="btn sm primary" data-g="notifsalva">Salvar horários</button><button class="btn sm" data-g="notifteste">Ver uma agora</button></div></section>
    <section class="card"><h2>🧭 Tutorial</h2><p class="muted small" style="margin-top:0">Reveja o passo a passo de como usar o Páginas.</p><button class="btn sm" data-g="tutorial">Ver o tutorial</button></section>`;
  return _vSet7() + ap;
};

/* ---------- compartilhar a partir do leitor, do livro e das resenhas ---------- */
const _showTool7 = showTool;
showTool = function (sel) {
  _showTool7(sel);
  const el = $('#rtool');
  if (el && SOC.token) { el.insertAdjacentHTML('beforeend', '<button data-g="sharesel">💬 Compartilhar</button>'); }
};
const _readerShell7 = readerShell;
readerShell = function (inner, theme) {
  if (SOC.token) inner = inner.replace('<button class="btn sm" data-x="hllist"', '<button class="btn sm" data-g="sharepage" title="Compartilhar este trecho">💬</button><button class="btn sm" data-x="hllist"');
  return _readerShell7(inner, theme);
};
const _paintPanel7 = paintPanel;
paintPanel = function () {
  _paintPanel7();
  const p = HS.panel, a = document.querySelector('.hpa');
  if (SOC.token && p && p.text && a && !a.querySelector('[data-g=sharepanel]')) a.insertAdjacentHTML('beforeend', '<button class="btn sm" data-g="sharepanel">💬 Compartilhar</button>');
};
const _explain7 = explain;
explain = function (o) { gameConta('ia'); return _explain7.apply(this, arguments); };
function trechoDaPagina() {
  const el = $('#rbody article'); if (!el) return '';
  const t = el.innerText.replace(/\s+\n/g, '\n').trim();
  return t.length > 700 ? t.slice(0, 700).replace(/\s+\S*$/, '') + '…' : t;
}
document.addEventListener('submit', e => {
  const f = e.target;
  if (f.id === 'finForm' && SOC.token) {
    const b = state.books.find(x => x.id === fin.id), note = (f.note && f.note.value || '').trim(), nota = fin.rating;
    if (b) setTimeout(async () => { if (await confirma('Livro concluído!', 'Quer compartilhar ' + (note ? 'sua resenha' : 'que terminou “' + b.title + '”') + ' com a Comunidade?', { ic: '🎉', ok: 'Compartilhar', nao: 'Agora não' })) abrirComposer({ tipo: 'resenha', texto: note || ('Terminei de ler “' + b.title + '”!'), nota, livro: b.title, livro_autor: b.author || '', gid: b.gid || '' }); }, 400);
  }
  if (f.id === 'compForm') { e.preventDefault(); publicar(); }
  if (f.classList.contains('cmf')) {
    e.preventDefault();
    const id = f.dataset.p, t = f.t.value.trim(); if (!t) return;
    f.t.value = '';
    carrega(async () => { await socApi('/posts/' + id + '/comentarios', { method: 'POST', body: { texto: t } }); const p = achaPost(id); if (p) p.comentarios++; SOC.coment[id] = { lista: (await socApi('/posts/' + id + '/comentarios')).comentarios }; repintaPost(id); });
  }
  if (f.id === 'pessForm') { e.preventDefault(); SOC.pq = $('#pessQ').value.trim(); SOC.pessoas = null; render(); }
  if (f.id === 'comuForm') { e.preventDefault(); SOC.cq = $('#comuQ').value.trim(); SOC.comus = null; render(); }
  if (f.id === 'novaComu') {
    e.preventDefault();
    const d = { nome: f.nome.value, emoji: f.emoji.value, tema: f.tema.value, descricao: f.descricao.value };
    carrega(async () => { const j = await socApi('/comunidades', { method: 'POST', body: d }); gameConta('comunidades'); SOC.comus = null; SOC.minhas = null; await abreComu(j.comunidade.id); toast('Comunidade criada!'); });
  }
}, true);
async function abreComu(id) {
  SOC.aba = 'comu'; SOC.comu = null; render();
  SOC.comu = await socApi('/comunidades/' + encodeURIComponent(id));
}
function irSocial(aba) { view = 'social'; SOC.aba = aba || SOC.aba; render(); window.scrollTo(0, 0); }

/* ---------- cliques ---------- */
document.addEventListener('click', e => {
  // quiz respondido (conta para missões e conquistas)
  const qz = e.target.closest('[data-x=pquiz]');
  if (qz && !(qz.dataset.id in feed.quiz)) {
    const id = qz.dataset.id, v = Number(qz.dataset.v);
    setTimeout(() => { const p = feed.byId[id]; gameConta('quiz'); if (p && p.a === v) gameConta('quizOk'); }, 0);
  }
  const el = e.target.closest('[data-g]'); if (!el) return;
  const a = el.dataset.g, id = el.dataset.id, v = el.dataset.v;
  switch (a) {
    case 'tema': state.settings.tema = v; Store.save(state); aplicaTema(); render(); break;
    case 'orto': {
      state.prefs = Object.assign({}, state.prefs || {}, { orto: !ortoLigada() }); Store.save(state);
      toast(ortoLigada() ? 'Ortografia atual ligada.' : 'Mostrando a grafia original dos livros.');
      if (typeof R !== 'undefined' && R) { const id = R.b.id; flushReading(false); openReader(id); } else render();
      break;
    }
    case 'irconq': view = 'stats'; render(); setTimeout(() => { const c = $('#conq'); if (c) c.scrollIntoView({ behavior: 'smooth' }); }, 50); break;
    case 'irrank': irSocial('rank'); break;
    case 'celok': fechaCel(); break;
    case 'celshare': { const c = $('#cel'); const n = c && c.dataset.nome, em = c && c.dataset.e; fechaCel(); abrirComposer({ tipo: 'conquista', texto: `${em} Desbloqueei a conquista “${n}” no Páginas!` }); break; }
    case 'tutorial': tutorialInicia(); break;
    case 'tutprox': TUT.i++; tutorialMostra(); break;
    case 'tutvolta': TUT.i = Math.max(0, TUT.i - 1); tutorialMostra(); break;
    case 'tutpular': tutorialFim(false); break;
    case 'notif': {
      const on = el.checked;
      document.querySelectorAll('.notH').forEach(i => { i.disabled = !on; });
      if (on && APP.plat === 'android' && window.PaginasAndroid && PaginasAndroid.pedirPermissao) PaginasAndroid.pedirPermissao();
      state.settings.reflex = Object.assign(notifCfg(), { on }); Store.save(state); aplicaNotif(true);
      break;
    }
    case 'notifsalva': {
      const horas = [...document.querySelectorAll('.notH')].map(i => i.value).filter(Boolean);
      state.settings.reflex = Object.assign(notifCfg(), { horas: horas.length ? horas : ['09:00'] }); Store.save(state); aplicaNotif(true);
      break;
    }
    case 'notifteste': {
      const l = reflexoes(), r = l[Math.floor(Math.random() * l.length)];
      if (APP.plat === 'android' && window.PaginasAndroid && PaginasAndroid.reflexaoAgora) PaginasAndroid.reflexaoAgora();
      else if (IS_APP && APP.plat === 'windows') api('/api/notif/teste', { method: 'POST' }).catch(() => toast('💭 ' + r.t));
      else toast('💭 ' + r.t);
      break;
    }
    case 'reflshare': { const r = reflexaoDoDia(); abrirComposer({ tipo: 'frase', texto: r.t + (r.a ? ' — ' + r.a : '') }); break; }
    case 'socentrar': socEntrar(false); break;
    case 'socsair': confirma('Sair da Comunidade?', 'Você sai só neste aparelho. Sua conta, posts e amigos continuam.', { ic: '👋', ok: 'Sair' }).then(ok => { if (ok) { socApi('/sair', { method: 'POST' }).catch(() => {}); SOC.token = ''; SOC.eu = null; SOC.tentou = true; socGuarda(); render(); } }); break;
    case 'apagaconta':
      confirma('Apagar sua conta da Comunidade?', 'Seus posts, comentários, seguidores e posição nos rankings serão apagados para sempre. Seus livros e progresso neste aparelho continuam.', { ic: '⚠️', ok: 'Apagar conta', perigo: true }).then(ok => ok &&
        carrega(async () => { await socApi('/eu', { method: 'DELETE' }); SOC.token = ''; SOC.eu = null; SOC.tentou = true; socGuarda(); toast('Conta da Comunidade apagada.'); }));
      break;
    case 'saba': SOC.aba = v; if (v === 'eu') SOC.perfil = null; if (v === 'feed') SOC.feed = SOC.feed; render(); window.scrollTo(0, 0); break;
    case 'compor': abrirComposer(); break;
    case 'compfecha': COMP.aberto = false; pintaComposer(); break;
    case 'comptipo': lerComposer(); COMP.d.tipo = v; pintaComposer(); break;
    case 'compnota': lerComposer(); COMP.d.nota = Number(v); pintaComposer(); break;
    case 'feedmais': carrega(() => carregaFeed(true)); break;
    case 'curtir': {
      const p = achaPost(id); if (!p) break;
      p.curti = !p.curti; p.curtidas += p.curti ? 1 : -1; repintaPost(id);
      socApi('/posts/' + id + '/curtir', { method: 'POST' }).then(j => { p.curti = j.curti; p.curtidas = j.curtidas; repintaPost(id); if (j.curti && !p.meu) gameConta('curtidas'); })
        .catch(err => { p.curti = !p.curti; p.curtidas += p.curti ? 1 : -1; repintaPost(id); toast(err.message); });
      break;
    }
    case 'coments':
      if (SOC.coment[id]) { delete SOC.coment[id]; repintaPost(id); break; }
      SOC.coment[id] = {}; repintaPost(id);
      socApi('/posts/' + id + '/comentarios').then(j => { SOC.coment[id] = { lista: j.comentarios }; repintaPost(id); }).catch(err => toast(err.message));
      break;
    case 'cmdel': confirma('Apagar este comentário?', '', { ic: '🗑️', ok: 'Apagar', perigo: true }).then(ok => ok && carrega(async () => { await socApi('/comentarios/' + id, { method: 'DELETE' }); const p = achaPost(el.dataset.p); if (p) p.comentarios--; SOC.coment[el.dataset.p] = { lista: (await socApi('/posts/' + el.dataset.p + '/comentarios')).comentarios }; repintaPost(el.dataset.p); })); break;
    case 'postmenu': {
      const p = achaPost(id); if (!p) break;
      if (p.meu) { confirma('Apagar esta publicação?', 'Ela some do seu perfil e do feed de todo mundo.', { ic: '🗑️', ok: 'Apagar', perigo: true }).then(ok => ok && carrega(async () => { await socApi('/posts/' + id, { method: 'DELETE' }); for (const l of [SOC.feed, SOC.comu && SOC.comu.posts, SOC.perfil && SOC.perfil.posts]) if (l) { const i = l.findIndex(x => x.id === id); if (i >= 0) l.splice(i, 1); } toast('Publicação apagada.'); })); }
      else confirma('Denunciar esta publicação?', 'Use se ela for ofensiva, spam ou imprópria. Com algumas denúncias ela some para todos.', { ic: '🚩', ok: 'Denunciar', perigo: true }).then(ok => ok && carrega(async () => { await socApi('/denunciar', { method: 'POST', body: { alvo: id } }); toast('Obrigado. A denúncia foi registrada.'); }));
      break;
    }
    case 'perfil': SOC.perfilId = id; SOC.aba = id === (SOC.eu && SOC.eu.id) ? 'eu' : 'perfil'; SOC.perfil = null; irSocial(); break;
    case 'lista': {
      const tit = v === 'seguidores' ? 'Seguidores' : 'Seguindo';
      carrega(async () => {
        const j = await socApi('/usuarios/' + encodeURIComponent(id) + '/' + v);
        if (!SOC.perfil || SOC.perfil.usuario.id !== id) { SOC.perfilId = id; SOC.aba = id === SOC.eu.id ? 'eu' : 'perfil'; SOC.perfil = await socApi('/usuarios/' + encodeURIComponent(id)); view = 'social'; }
        SOC.perfil.lista = { titulo: tit, usuarios: j.usuarios };
      });
      break;
    }
    case 'seguir': {
      const segue = v === '1';
      carrega(async () => {
        const j = await socApi('/seguir/' + id, { method: segue ? 'DELETE' : 'POST' });
        for (const l of [SOC.pessoas, SOC.perfil && SOC.perfil.lista && SOC.perfil.lista.usuarios]) if (l) l.forEach(u => { if (u.id === id) u.eu_sigo = j.eu_sigo; });
        if (SOC.perfil && SOC.perfil.usuario.id === id) { SOC.perfil.usuario.eu_sigo = j.eu_sigo; SOC.perfil.usuario.seguidores += j.eu_sigo ? 1 : -1; }
        G().cont.seguindo = Math.max(0, (G().cont.seguindo || 0) + (j.eu_sigo ? 1 : -1)); Store.save(state);
        SOC.feed = null; SOC.rank = null;
      });
      break;
    }
    case 'bloquear': {
      const bl = v === '1';
      (bl ? Promise.resolve(true) : confirma('Bloquear esta pessoa?', 'Vocês deixam de se seguir e você não verá mais as publicações dela.', { ic: '🚫', ok: 'Bloquear', perigo: true })).then(ok => ok &&
        carrega(async () => { await socApi('/bloquear/' + id, { method: bl ? 'DELETE' : 'POST' }); SOC.perfil = null; SOC.feed = null; toast(bl ? 'Desbloqueado.' : 'Bloqueado.'); }));
      break;
    }
    case 'editbio': {
      const u = SOC.perfil.usuario;
      aviso({ ic: '✏️', t: 'Editar perfil', ok: 'Salvar', nao: 'Cancelar', campos: [{ rot: 'Seu nome na Comunidade', valor: u.nome, max: 40 }, { rot: 'Uma frase sobre você como leitor(a)', valor: u.bio || '', max: 160, area: true }] }).then(r => {
        if (!r) return;
        const [nome, bio] = r;
        carrega(async () => { await socApi('/perfil', { method: 'POST', body: { nome, bio } }); SOC.perfil = null; SOC.eu = Object.assign(SOC.eu || {}, { nome }); socGuarda(); });
      });
      break;
    }
    case 'comu': carrega(() => abreComu(id)); view = 'social'; break;
    case 'comuentra': {
      const sair = v === '1';
      carrega(async () => { await socApi('/comunidades/' + id + (sair ? '/sair' : '/entrar'), { method: 'POST' }); await abreComu(id); await carregaMinhas(); SOC.comus = null; SOC.feed = null; if (!sair) toast('Você entrou na comunidade!'); Store.save(state); });
      break;
    }
    case 'retry': SOC.erroEm = 0; SOC.erro = ''; render(); break;
    case 'rq': SOC.rq[el.dataset.k] = v; render(); break;
    case 'buscalivro': view = 'library'; render(); setTimeout(() => { const q = $('#libQ') || document.querySelector('#libForm input,[type=search]'); if (q) { q.value = el.dataset.q; const f = q.closest('form'); if (f) f.requestSubmit(); } }, 30); break;
    case 'sharesel': { const s = HS.sel; if (!s || !R) break; clearSel(); abrirComposer({ tipo: 'frase', texto: s.text, livro: R.b.title, livro_autor: R.b.author || '', gid: R.b.gid || '', pagina: R.idx + 1 }); break; }
    case 'sharepanel': { const p = HS.panel; if (!p || !R) break; abrirComposer({ tipo: 'frase', texto: p.text, livro: R.b.title, livro_autor: R.b.author || '', gid: R.b.gid || '', pagina: R.idx + 1 }); break; }
    case 'sharepage': if (R) abrirComposer({ tipo: 'pagina', texto: trechoDaPagina(), livro: R.b.title, livro_autor: R.b.author || '', gid: R.b.gid || '', pagina: R.idx + 1 }); break;
  }
});
document.addEventListener('keydown', e => { if (e.key === 'Escape') { if (COMP.aberto) { COMP.aberto = false; pintaComposer(); } if ($('#cel')) fechaCel(); } });

/* ---------- aba ativa sempre visível na barra (celular) ---------- */
const _render7 = render;
render = function () { _render7(); const t = document.querySelector('.tab.on'); if (t && t.parentNode.scrollWidth > t.parentNode.clientWidth) t.parentNode.scrollTo({ left: t.offsetLeft - 40, behavior: 'smooth' }); };

/* ---------- início ---------- */
aplicaTema();
const _save7 = Store.save;
Store.save = function (s) { const r = _save7.call(Store, s); if (!_jogoAndando) agendaJogo(); return r; };
setTimeout(function inicio7() {
  if (!window.__booted) return setTimeout(inicio7, 200);
  aplicaTema(); verificaJogo();
  const n = notifCfg(); if (n.on) aplicaNotif(false);
  // tutorial na primeira vez (depois do questionário de gostos)
  const onbAberto = () => { const o = $('#onb'); return o && !o.hidden; };
  (function espera() {
    if (onbAberto() || $('#splash')) return setTimeout(espera, 600);
    if (!G().tutVisto && state.profile) setTimeout(tutorialInicia, 400);
  })();
  if (SOC.token) { socApi('/eu').then(j => { SOC.eu = j.eu; socGuarda(); }).catch(() => {}); socPerfilDepois(true); }
  else if (SOC.url) setTimeout(async () => { await gStatus(); if (GS.connected) socEntrar(true); }, 2500);
}, 300);
setInterval(() => { if (typeof R !== 'undefined' && R) agendaJogo(); }, 60000);

(function () {
  const sp = document.getElementById('splash'); if (!sp) return;
  const t0 = performance.now();
  const minimo = /[?&]j=1/.test(location.search) ? 0 : 1100;  // vindo da abertura do Paginas.exe: entra direto
  const hide = () => { sp.classList.add('out'); setTimeout(() => sp.remove(), 700); };
  const tick = () => {
    const t = performance.now() - t0;
    if ((window.__booted && t > minimo) || t > 9000) hide(); else setTimeout(tick, 120);
  };
  tick();
})();
</script>
<script>
/* ============ Trilha do Leitor: nível de leitor e um plano de livros que fica mais difícil aos poucos ============ */
const TR_DEGRAUS = [
  null,
  { e: '🌱', n: 'Primeiros passos', leitor: 'Leitor iniciante', d: 'Textos curtos e de linguagem simples: contos, fábulas e histórias que dá para terminar numa sentada.', meta: 3, min: 5 },
  { e: '🌿', n: 'Histórias curtas', leitor: 'Leitor em formação', d: 'Novelas leves e contos um pouco maiores. O vocabulário começa a variar, mas a história puxa você.', meta: 2, min: 10 },
  { e: '🌳', n: 'Romances acessíveis', leitor: 'Leitor constante', d: 'Seus primeiros romances inteiros, com enredo envolvente e linguagem ainda tranquila.', meta: 2, min: 15 },
  { e: '📚', n: 'Clássicos', leitor: 'Leitor de clássicos', d: 'Os grandes clássicos. Frases mais longas e palavras de outra época: use o ✨ Significado sem medo.', meta: 2, min: 20 },
  { e: '🦉', n: 'Clássicos densos', leitor: 'Leitor experiente', d: 'Narradores irônicos, ideias mais profundas e um vocabulário rico. Leitura para saborear devagar.', meta: 2, min: 25 },
  { e: '🏛️', n: 'Grandes desafios', leitor: 'Leitor mestre', d: 'Obras monumentais, de linguagem difícil e muitas páginas. Quem chega aqui lê qualquer coisa.', meta: 2, min: 30 }
];
const TR_PT = [
  // degrau 1: curtos e simples
  { id: 'javanes', t: 'O Homem que Sabia Javanês', a: 'Lima Barreto', mt: ['javanes', 'javanez'], d: 1, g: ['humor', 'classics'], tam: 'Conto', why: 'Um malandro finge falar javanês para conseguir emprego. Curto, rápido e muito engraçado.' },
  { id: 'novacal', t: 'A Nova Califórnia', a: 'Lima Barreto', mt: ['nova california'], d: 1, g: ['humor', 'fantasy', 'mystery'], tam: 'Conto', why: 'Um químico misterioso descobre como transformar ossos em ouro, e a cidade inteira enlouquece.' },
  { id: 'cartomante', t: 'A Cartomante', a: 'Machado de Assis', mt: ['cartomante'], d: 1, g: ['mystery', 'romance', 'classics'], tam: 'Conto', why: 'Um triângulo amoroso, uma cartomante e um final que pega todo mundo de surpresa.' },
  { id: 'missagalo', t: 'Missa do Galo', a: 'Machado de Assis', mt: ['missa do galo'], d: 1, g: ['romance', 'classics'], tam: 'Conto', why: 'Uma conversa de madrugada entre um rapaz e uma mulher mais velha. Pouca ação, muito clima.' },
  { id: 'enfermeiro', t: 'O Enfermeiro', a: 'Machado de Assis', mt: ['enfermeiro'], d: 1, g: ['mystery', 'drama', 'classics'], tam: 'Conto', why: 'Um enfermeiro cuida de um velho insuportável… até que algo acontece. Curto e cheio de culpa.' },
  { id: 'saci', t: 'O Saci', a: 'Monteiro Lobato', mt: ['saci'], d: 1, g: ['children', 'fantasy', 'adventure'], tam: 'Infantojuvenil', why: 'Pedrinho captura um saci e descobre os seres da mata brasileira. Leve e divertido em qualquer idade.' },
  { id: 'fabulas', t: 'Fábulas', a: 'Monteiro Lobato', mt: ['fabulas'], d: 1, g: ['children', 'humor', 'philosophy'], tam: 'Fábulas', why: 'Fábulas curtinhas, cada uma com uma moral para pensar. Perfeitas para ler 5 minutos por dia.' },
  { id: 'poesinf', t: 'Poesias Infantis', a: 'Olavo Bilac', mt: ['poesias infantis'], d: 1, g: ['poetry', 'children'], tam: 'Poemas', why: 'Poemas curtos e musicais. Bom para pegar o ritmo da leitura sem compromisso.' },
  // degrau 2: novelas e contos maiores
  { id: 'alienista', t: 'O Alienista', a: 'Machado de Assis', mt: ['alienista'], d: 2, g: ['humor', 'classics', 'philosophy'], tam: 'Novela', why: 'Um médico decide internar quem ele acha louco… e a lista não para de crescer. Crítica divertida.' },
  { id: 'cincomin', t: 'Cinco Minutos', a: 'José de Alencar', mt: ['cinco minutos'], d: 2, g: ['romance'], tam: 'Novela', why: 'Um atraso de cinco minutos faz um rapaz conhecer uma mulher misteriosa. Romance curto e fácil.' },
  { id: 'viuvinha', t: 'A Viuvinha', a: 'José de Alencar', mt: ['viuvinha'], d: 2, g: ['romance', 'drama'], tam: 'Novela', why: 'Um casamento interrompido na noite de núpcias e um segredo que muda tudo.' },
  { id: 'narizinho', t: 'Reinações de Narizinho', a: 'Monteiro Lobato', mt: ['narizinho'], d: 2, g: ['children', 'fantasy', 'adventure'], tam: 'Infantojuvenil', why: 'As aventuras do Sítio do Picapau Amarelo, com Emília, Pedrinho e companhia.' },
  { id: 'paicontra', t: 'Pai contra Mãe', a: 'Machado de Assis', mt: ['pai contra mae'], d: 2, g: ['drama', 'history', 'classics'], tam: 'Conto', why: 'Um conto forte sobre a escravidão no Rio de Janeiro. Curto, mas fica na cabeça por dias.' },
  { id: 'noitetaverna', t: 'Noite na Taverna', a: 'Álvares de Azevedo', mt: ['noite na taverna'], d: 2, g: ['horror', 'mystery', 'drama'], tam: 'Contos', why: 'Amigos bêbados numa taverna contam histórias macabras, cada uma mais sombria que a outra.' },
  { id: 'contosamaz', t: 'Contos Amazônicos', a: 'Inglês de Sousa', mt: ['contos amazonicos'], d: 2, g: ['horror', 'mystery', 'adventure'], tam: 'Contos', why: 'Lendas, assombrações e mistérios da Amazônia. Ótimo para quem gosta de suspense.' },
  // degrau 3: romances acessíveis
  { id: 'moreninha', t: 'A Moreninha', a: 'Joaquim Manuel de Macedo', mt: ['moreninha'], d: 3, g: ['romance', 'humor'], tam: 'Romance', why: 'Uma aposta entre estudantes vira um romance numa ilha. Leve, divertido e um dos primeiros best-sellers do Brasil.' },
  { id: 'sargento', t: 'Memórias de um Sargento de Milícias', a: 'Manuel Antônio de Almeida', mt: ['sargento de milicias'], d: 3, g: ['humor', 'adventure', 'history'], tam: 'Romance', why: 'As trapalhadas de Leonardo, um malandro no Rio dos tempos do rei. Engraçado do começo ao fim.' },
  { id: 'isaura', t: 'A Escrava Isaura', a: 'Bernardo Guimarães', mt: ['escrava isaura'], d: 3, g: ['romance', 'drama', 'history'], tam: 'Romance', why: 'A luta de Isaura pela liberdade. A história que virou uma das novelas mais famosas do Brasil.' },
  { id: 'inocencia', t: 'Inocência', a: 'Visconde de Taunay', mt: ['innocencia', 'inocencia'], d: 3, g: ['romance', 'drama'], tam: 'Romance', why: 'Um amor proibido no sertão de Mato Grosso. Narrativa simples e envolvente.' },
  { id: 'helena', t: 'Helena', a: 'Machado de Assis', mt: ['helena'], d: 3, g: ['romance', 'drama', 'classics'], tam: 'Romance', why: 'Uma moça chega a uma família rica guardando um segredo. Machado ainda no modo romântico, fácil de ler.' },
  { id: 'policarpo', t: 'Triste Fim de Policarpo Quaresma', a: 'Lima Barreto', mt: ['policarpo'], d: 3, g: ['humor', 'history', 'drama'], tam: 'Romance', why: 'Um patriota exagerado quer que o Brasil fale tupi. Engraçado e triste ao mesmo tempo.' },
  { id: 'luciola', t: 'Lucíola', a: 'José de Alencar', mt: ['luciola'], d: 3, g: ['romance', 'drama'], tam: 'Romance', why: 'Um rapaz se apaixona por uma cortesã da corte. Romance intenso e de leitura fluida.' },
  // degrau 4: clássicos
  { id: 'domcasmurro', t: 'Dom Casmurro', a: 'Machado de Assis', mt: ['dom casmurro'], d: 4, g: ['romance', 'mystery', 'classics'], tam: 'Romance', why: 'Capitu traiu ou não traiu? O livro mais discutido da literatura brasileira.' },
  { id: 'cortico', t: 'O Cortiço', a: 'Aluísio Azevedo', mt: ['cortico'], d: 4, g: ['drama', 'history', 'classics'], tam: 'Romance', why: 'Um cortiço inteiro como personagem: ambição, desejo e briga de vizinhos no Rio.' },
  { id: 'iracema', t: 'Iracema', a: 'José de Alencar', mt: ['iracema'], d: 4, g: ['romance', 'history', 'poetry'], tam: 'Romance', why: 'Prosa que parece poesia. Vocabulário cheio de palavras indígenas: ótimo para treinar o ✨ Significado.' },
  { id: 'guarani', t: 'O Guarani', a: 'José de Alencar', mt: ['guarany', 'guarani'], d: 4, g: ['adventure', 'romance', 'history'], tam: 'Romance', why: 'Peri, um indígena guerreiro, protege Ceci em plena selva. Aventura com muita ação.' },
  { id: 'senhora', t: 'Senhora', a: 'José de Alencar', mt: ['senhora'], d: 4, g: ['romance', 'drama'], tam: 'Romance', why: 'Uma moça rica "compra" o marido que a desprezou quando era pobre. Vingança e orgulho.' },
  { id: 'primobas', t: 'O Primo Basílio', a: 'Eça de Queirós', mt: ['primo basilio'], d: 4, g: ['romance', 'drama', 'classics'], tam: 'Romance', why: 'Uma traição em Lisboa e uma empregada chantagista. Suspense de verdade.' },
  { id: 'cidadeserras', t: 'A Cidade e as Serras', a: 'Eça de Queirós', mt: ['cidade e as serras'], d: 4, g: ['humor', 'philosophy', 'classics'], tam: 'Romance', why: 'Um ricaço cansado da vida moderna em Paris descobre a vida simples no campo.' },
  // degrau 5: clássicos densos
  { id: 'brascubas', t: 'Memórias Póstumas de Brás Cubas', a: 'Machado de Assis', mt: ['bras cubas', 'braz cubas'], d: 5, g: ['humor', 'philosophy', 'classics'], tam: 'Romance', why: 'Um defunto conta a própria vida sem nenhuma vergonha. Irônico, moderno e genial.' },
  { id: 'quincas', t: 'Quincas Borba', a: 'Machado de Assis', mt: ['quincas borba'], d: 5, g: ['philosophy', 'drama', 'classics'], tam: 'Romance', why: 'Uma herança, um cachorro e uma filosofia maluca: "ao vencedor, as batatas".' },
  { id: 'maias', t: 'Os Maias', a: 'Eça de Queirós', mt: ['os maias'], d: 5, g: ['drama', 'romance', 'classics'], tam: 'Romance', why: 'A saga de uma família da elite de Lisboa e um amor impossível. Longo e recompensador.' },
  { id: 'ateneu', t: 'O Ateneu', a: 'Raul Pompeia', mt: ['atheneu', 'ateneu'], d: 5, g: ['drama', 'classics'], tam: 'Romance', why: 'Memórias de um colégio interno. Vocabulário rico e difícil: um ótimo desafio.' },
  { id: 'esau', t: 'Esaú e Jacó', a: 'Machado de Assis', mt: ['esau e jaco'], d: 5, g: ['drama', 'history', 'philosophy'], tam: 'Romance', why: 'Gêmeos que discordam em tudo, até sobre Império e República.' },
  { id: 'mensagem', t: 'Mensagem', a: 'Fernando Pessoa', mt: ['mensagem'], d: 5, g: ['poetry', 'history'], tam: 'Poemas', why: 'O único livro em português que Pessoa publicou em vida. Poemas curtos, mas para ler devagar.' },
  // degrau 6: grandes desafios
  { id: 'sertoes', t: 'Os Sertões', a: 'Euclides da Cunha', mt: ['sertoes'], d: 6, g: ['history', 'science', 'philosophy'], tam: 'Ensaio', why: 'A Guerra de Canudos contada entre ciência, história e literatura. Um dos livros mais difíceis do Brasil.' },
  { id: 'lusiadas', t: 'Os Lusíadas', a: 'Luís de Camões', mt: ['lusiadas'], d: 6, g: ['poetry', 'history', 'adventure'], tam: 'Epopeia', why: 'A viagem de Vasco da Gama em versos. O grande poema da língua portuguesa.' },
  { id: 'sermoes', t: 'Sermões', a: 'Padre Antônio Vieira', mt: ['sermoes', 'sermao'], d: 6, g: ['philosophy', 'history'], tam: 'Sermões', why: 'A oratória mais poderosa da língua. Argumentação de altíssimo nível.' },
  { id: 'quixote', t: 'Dom Quixote', a: 'Miguel de Cervantes', mt: ['quixote', 'quichote'], d: 6, g: ['adventure', 'humor', 'classics'], tam: 'Romance', why: 'O cavaleiro que enlouqueceu de tanto ler. Longo, engraçado e o pai do romance moderno.' }
];
const TR_EN = [
  { id: 'en_aesop', t: "Aesop's Fables", a: 'Aesop', mt: ['aesop'], d: 1, g: ['children', 'philosophy'], tam: 'Fábulas', why: 'Fábulas curtíssimas em inglês simples. Ótimo para treinar o idioma.' },
  { id: 'en_rabbit', t: 'The Tale of Peter Rabbit', a: 'Beatrix Potter', mt: ['peter rabbit'], d: 1, g: ['children'], tam: 'Infantil', why: 'Uma historinha curtinha e clássica, perfeita para começar a ler em inglês.' },
  { id: 'en_prince', t: 'The Happy Prince and Other Tales', a: 'Oscar Wilde', mt: ['happy prince'], d: 1, g: ['children', 'drama', 'fantasy'], tam: 'Contos', why: 'Contos de fadas de Oscar Wilde: simples, bonitos e um pouco tristes.' },
  { id: 'en_alice', t: "Alice's Adventures in Wonderland", a: 'Lewis Carroll', mt: ['alice'], d: 2, g: ['fantasy', 'children', 'humor'], tam: 'Novela', why: 'Alice cai na toca do coelho. Curto, maluco e cheio de jogos de palavras.' },
  { id: 'en_oz', t: 'The Wonderful Wizard of Oz', a: 'L. Frank Baum', mt: ['wizard of oz'], d: 2, g: ['fantasy', 'adventure', 'children'], tam: 'Novela', why: 'Dorothy, o Espantalho e o Homem de Lata. Inglês simples e história conhecida.' },
  { id: 'en_carol', t: 'A Christmas Carol', a: 'Charles Dickens', mt: ['christmas carol'], d: 2, g: ['drama', 'fantasy', 'classics'], tam: 'Novela', why: 'Scrooge e os três fantasmas do Natal. Curto e marcante.' },
  { id: 'en_timemach', t: 'The Time Machine', a: 'H. G. Wells', mt: ['time machine'], d: 2, g: ['scifi', 'adventure'], tam: 'Novela', why: 'A primeira grande história de viagem no tempo. Curta e cheia de ideias.' },
  { id: 'en_holmes', t: 'The Adventures of Sherlock Holmes', a: 'Arthur Conan Doyle', mt: ['adventures of sherlock holmes'], d: 3, g: ['mystery', 'adventure'], tam: 'Contos', why: 'Doze casos do detetive mais famoso do mundo. Cada conto é um mistério completo.' },
  { id: 'en_treasure', t: 'Treasure Island', a: 'Robert Louis Stevenson', mt: ['treasure island'], d: 3, g: ['adventure'], tam: 'Romance', why: 'Piratas, um mapa e um tesouro escondido. A aventura clássica.' },
  { id: 'en_jekyll', t: 'Strange Case of Dr Jekyll and Mr Hyde', a: 'Robert Louis Stevenson', mt: ['jekyll'], d: 3, g: ['horror', 'mystery', 'scifi'], tam: 'Novela', why: 'O médico e o monstro. Curto, sombrio e cheio de suspense.' },
  { id: 'en_anne', t: 'Anne of Green Gables', a: 'L. M. Montgomery', mt: ['anne of green gables'], d: 3, g: ['romance', 'children', 'humor'], tam: 'Romance', why: 'Uma órfã tagarela e cheia de imaginação conquista uma cidadezinha.' },
  { id: 'en_pride', t: 'Pride and Prejudice', a: 'Jane Austen', mt: ['pride and prejudice'], d: 4, g: ['romance', 'humor', 'classics'], tam: 'Romance', why: 'Elizabeth e Mr. Darcy. O romance mais amado da literatura inglesa.' },
  { id: 'en_frank', t: 'Frankenstein', a: 'Mary Shelley', mt: ['frankenstein'], d: 4, g: ['horror', 'scifi', 'classics'], tam: 'Romance', why: 'Um cientista cria vida e foge da própria criatura. O nascimento da ficção científica.' },
  { id: 'en_dracula', t: 'Dracula', a: 'Bram Stoker', mt: ['dracula'], d: 4, g: ['horror'], tam: 'Romance', why: 'O vampiro original, contado em cartas e diários.' },
  { id: 'en_dorian', t: 'The Picture of Dorian Gray', a: 'Oscar Wilde', mt: ['dorian gray'], d: 4, g: ['drama', 'philosophy', 'horror'], tam: 'Romance', why: 'Um rapaz não envelhece, mas o retrato dele sim. Frases afiadas em cada página.' },
  { id: 'en_wuther', t: 'Wuthering Heights', a: 'Emily Brontë', mt: ['wuthering heights'], d: 5, g: ['romance', 'drama', 'horror'], tam: 'Romance', why: 'Um amor obsessivo e destrutivo nos campos da Inglaterra.' },
  { id: 'en_expect', t: 'Great Expectations', a: 'Charles Dickens', mt: ['great expectations'], d: 5, g: ['drama', 'classics'], tam: 'Romance', why: 'Um órfão pobre recebe uma fortuna misteriosa. Longo e cheio de personagens.' },
  { id: 'en_crime', t: 'Crime and Punishment', a: 'Fyodor Dostoyevsky', mt: ['crime and punishment'], d: 5, g: ['philosophy', 'drama', 'mystery'], tam: 'Romance', why: 'Um estudante comete um crime e passa o livro inteiro lutando com a própria consciência.' },
  { id: 'en_moby', t: 'Moby Dick', a: 'Herman Melville', mt: ['moby dick'], d: 6, g: ['adventure', 'philosophy', 'classics'], tam: 'Romance', why: 'A caçada à baleia branca. Enorme, estranho e genial.' },
  { id: 'en_karam', t: 'The Brothers Karamazov', a: 'Fyodor Dostoyevsky', mt: ['karamazov'], d: 6, g: ['philosophy', 'drama'], tam: 'Romance', why: 'Fé, culpa e um assassinato em família. Um dos maiores romances já escritos.' },
  { id: 'en_middle', t: 'Middlemarch', a: 'George Eliot', mt: ['middlemarch'], d: 6, g: ['drama', 'romance', 'classics'], tam: 'Romance', why: 'A vida de uma cidade inglesa inteira. Para leitores de fôlego.' }
];
const TR_TODOS = TR_PT.map(b => Object.assign({ l: 'pt' }, b)).concat(TR_EN.map(b => Object.assign({ l: 'en' }, b)));
const TR_POR_ID = {}; TR_TODOS.forEach(b => { TR_POR_ID[b.id] = b; });
const TRS = { res: {}, buscando: false, todos: false };

function TRL() {
  if (!state.trilha) state.trilha = { on: false, nivel: 0, feitos: {}, gids: {}, resp: null, inicio: '' };
  const t = state.trilha; t.feitos = t.feitos || {}; t.gids = t.gids || {};
  return t;
}
function nivelInicial(freq, conf) {
  if (freq === 0) return 1;
  const base = conf <= 0 ? 1 : conf === 1 ? 2 : 4;
  if (freq === 1) return Math.min(base, 2);
  if (freq === 3) return Math.min(5, base + 1);
  return base;
}
function trilhaDoOnb(o) {
  if (!o || o.freq < 0 || o.conf < 0) return;
  const t = TRL();
  t.resp = { freq: o.freq, conf: o.conf, em: todayStr() };
  if (!t.nivel) t.nivel = nivelInicial(o.freq, o.conf);
  t.on = !!o.plano;
  if (t.on && !t.inicio) t.inicio = todayStr();
  if (t.on && t.metaAuto === undefined) t.metaAuto = !o.metaPropria;
  aplicaMetaTrilha();
  if (t.on) view = 'trilha';
  Store.save(state);
}
// frequência de verdade, pelos dias com leitura nos últimos 30 dias
function freqReal() {
  const hoje = todayStr(), dm = dayMap();
  let dias = 0;
  for (let i = 0; i < 30; i++) { const d = dm[addDays(hoje, -i)]; if (d && (d.minutes > 0 || d.pages > 0)) dias++; }
  const rot = dias === 0 ? 'Ainda não começou' : dias <= 4 ? 'De vez em quando' : dias <= 12 ? 'Algumas vezes por semana' : dias <= 24 ? 'Quase todo dia' : 'Todo dia';
  return { dias, rot };
}
const FREQ_DECL = ['Não lia ou quase nunca', 'Algumas vezes por mês', 'Algumas vezes por semana', 'Todo dia'];
function trLinguas() {
  const L = userLangs();
  const out = [];
  if (L.includes('pt') || !L.includes('en')) out.push('pt');
  if (L.includes('en')) out.push('en');
  return out;
}
function trLivrosDoDegrau(n) {
  const L = trLinguas(), gostos = new Set((state.profile && state.profile.genres) || []);
  return TR_TODOS.filter(b => b.d === n && L.includes(b.l)).map(b => {
    let p = 0; b.g.forEach(g => { if (gostos.has(g)) p += 2; });
    if (b.l === L[0]) p += 1;
    return { b, p };
  }).sort((x, y) => y.p - x.p || TR_TODOS.indexOf(x.b) - TR_TODOS.indexOf(y.b)).map(x => x.b);
}
// um livro da trilha conta como lido se o usuário marcou, ou se terminou ele na estante
function trFeito(b) {
  const t = TRL();
  if (t.feitos[b.id]) return true;
  const gid = t.gids[b.id];
  if (gid && state.books.some(x => String(x.gid) === String(gid) && x.status === 'finished')) { t.feitos[b.id] = Date.now(); return true; }
  const mt = b.mt.map(norm);
  const achou = state.books.find(x => x.status === 'finished' && mt.some(m => norm(x.title).includes(m)) && norm(x.author || '').includes(norm(b.a.split(' ').pop())));
  if (achou) { t.feitos[b.id] = Date.now(); return true; }
  return false;
}
/* os livros que a pessoa precisa ler neste degrau: escolhidos pelos gostos e guardados (não mudam a cada abertura) */
function trPlano(n) {
  const t = TRL(); t.plano = t.plano || {};
  const todos = trLivrosDoDegrau(n);
  let ids = (t.plano[n] || []).filter(id => TR_POR_ID[id] && todos.includes(TR_POR_ID[id]));
  if (!ids.length) { ids = todos.slice(0, Math.min(TR_DEGRAUS[n].meta, todos.length)).map(b => b.id); t.plano[n] = ids; }
  return ids.map(id => TR_POR_ID[id]);
}
// livros do mesmo degrau que ainda não entraram em nenhum plano (para quando a pessoa não passar no quiz)
function trNovosLivros(n) {
  const t = TRL(); t.usados = t.usados || {};
  const atual = trPlano(n).map(b => b.id);
  const usados = new Set((t.usados[n] || []).concat(atual));
  const todos = trLivrosDoDegrau(n);
  let novos = todos.filter(b => !usados.has(b.id) && !trFeito(b));
  if (novos.length < TR_DEGRAUS[n].meta) novos = novos.concat(todos.filter(b => !atual.includes(b.id) && !novos.includes(b) && !trFeito(b)));
  if (novos.length < TR_DEGRAUS[n].meta) novos = novos.concat(todos.filter(b => !atual.includes(b.id) && !novos.includes(b)));
  novos = novos.slice(0, Math.max(1, TR_DEGRAUS[n].meta));
  t.usados[n] = Array.from(new Set((t.usados[n] || []).concat(atual)));
  t.plano[n] = novos.map(b => b.id);
  t.tent = t.tent || {}; t.tent[n] = 0;
  t.lote = t.lote || {}; t.lote[n] = (t.lote[n] || 0) + 1;
  return novos;
}
function trFeitosNoDegrau(n) { return trPlano(n).filter(trFeito).length; }
const trTent = n => ((TRL().tent || {})[n] || 0);
/* meta diária pela trilha: começa no mínimo do degrau e sobe aos poucos a cada livro terminado,
   chegando perto da meta do próximo degrau quando a pessoa está pronta para subir */
function metaTrilha(n, feitos) {
  const t = TRL(); n = n || t.nivel || 1;
  const D = TR_DEGRAUS[n];
  const prox = n < 6 ? TR_DEGRAUS[n + 1].min : 40;
  const meta = Math.max(1, trPlano(n).length);
  const f = Math.min(meta, feitos === undefined ? trFeitosNoDegrau(n) : feitos);
  return Math.round(D.min + (prox - D.min) * f / (meta + 1));
}
function aplicaMetaTrilha() {
  const t = TRL();
  if (!t.on || !t.nivel || !t.metaAuto) return false;
  // dentro do mesmo degrau a meta nunca desce (nem quando chegam livros novos depois do quiz)
  t.pico = t.pico || {};
  Object.keys(t.pico).forEach(k => { if (Number(k) > t.nivel) delete t.pico[k]; });
  const m = Math.max(metaTrilha(), t.pico[t.nivel] || 0);
  t.pico[t.nivel] = m;
  if (state.settings.goalType === 'minutes' && state.settings.dailyGoal === m) return false;
  const antes = state.settings.goalType === 'minutes' ? state.settings.dailyGoal : 0;
  state.settings.goalType = 'minutes'; state.settings.dailyGoal = m;
  return antes ? m - antes : true;
}
/* acompanha o progresso: a meta diária sobe a cada livro, e quando todos os livros do degrau
   estiverem lidos, chama para o quiz (é ele que libera o próximo degrau) */
function trConfereSubida() {
  const t = TRL(); if (!t.on || !t.nivel) return;
  const n = t.nivel, plano = trPlano(n);
  const pronto = !t.completa && plano.length && plano.every(trFeito);
  const chave = n + ':' + plano.map(b => b.id).join(',');
  let salvar = false;
  if (pronto && t.avisoQuiz !== chave) {
    t.avisoQuiz = chave; salvar = true;
    CEL.fila.push({ tipo: 'trilha', e: '📝', nome: 'Hora do quiz!', desc: `Você leu todos os livros de “${TR_DEGRAUS[n].n}”. Faça o quiz sobre eles na aba Trilha: acertando 60%, você sobe de degrau.` });
    celebra();
  }
  const mudou = aplicaMetaTrilha();
  if (mudou) {
    salvar = true;
    if (typeof mudou === 'number' && mudou > 0) toast(`📈 Sua meta diária subiu para ${state.settings.dailyGoal} minutos. Você está evoluindo!`);
  }
  if (salvar) Store.save(state);
}
function trSobeDegrau() {
  const t = TRL(), n = t.nivel;
  t.tent = t.tent || {}; t.tent[n] = 0;
  t.passou = t.passou || {}; t.passou[n] = Date.now();
  if (n >= 6) {
    t.completa = Date.now();
    CEL.fila.push({ tipo: 'trilha', e: '🏛️', nome: 'Trilha completa!', desc: 'Você passou pelos 6 degraus. Agora você é Leitor mestre: lê qualquer livro que quiser.' });
  } else {
    t.nivel = n + 1;
    const D = TR_DEGRAUS[t.nivel];
    TRS.res = {};
    CEL.fila.push({ tipo: 'trilha', e: D.e, nome: 'Novo degrau: ' + D.n, desc: `Você passou no quiz e agora é ${D.leitor}. Os próximos livros são um pouquinho mais ricos${t.metaAuto ? `, e sua meta diária passa a ser ${metaTrilha(t.nivel, 0)} minutos` : ''}.` });
    aplicaMetaTrilha();
    if (!t.metaAuto && state.settings.goalType === 'minutes' && state.settings.dailyGoal < D.min) t.sugerirMeta = D.min;
  }
  Store.save(state); render(); window.scrollTo(0, 0);
  celebra();
}

/* ---------- quiz da trilha: perguntas simples da IA sobre os livros lidos ---------- */
const QZ = { q: [], i: 0, certas: 0, resp: [], contou: false };
const QZ_MIN = 0.6, QZ_TENT = 3;
function qzAbre(html) {
  let f = document.getElementById('qz');
  if (!f) { document.body.insertAdjacentHTML('beforeend', '<div id="qz" class="av-f qz-f"><div class="av-b qz-b"></div></div>'); f = document.getElementById('qz'); }
  f.querySelector('.qz-b').innerHTML = html;
}
function qzFecha() { const f = document.getElementById('qz'); if (f) f.remove(); render(); }
function qzIntro() {
  const t = TRL(), n = t.nivel, livros = trPlano(n), tent = trTent(n);
  qzAbre(`<div class="qz-top"><span class="qz-tag">Quiz da Trilha · ${esc(TR_DEGRAUS[n].n)}</span><button class="qz-x" data-q="fecha" aria-label="Fechar">✕</button></div>
    <div class="qz-ic">📝</div><h2>Hora de mostrar o que você leu</h2>
    <p class="muted">Perguntas simples de múltipla escolha sobre:</p>
    <ul class="qz-livros">${livros.map(b => `<li><b>${esc(b.t)}</b> <small class="muted">${esc(b.a)}</small></li>`).join('')}</ul>
    <div class="qz-regras"><div><b>60%</b><small>de acertos para passar</small></div><div><b>${QZ_TENT - tent} de ${QZ_TENT}</b><small>tentativas restantes</small></div><div><b>5</b><small>alternativas por pergunta</small></div></div>
    <p class="small muted">Se não passar nas 3 tentativas, você ganha livros novos do mesmo nível e faz um quiz novo sobre eles.</p>
    <div class="av-bts"><button class="btn primary" data-q="gera">Começar o quiz</button></div>`);
}
function qzEmbaralha(a) { for (let i = a.length - 1; i > 0; i--) { const j = Math.floor(Math.random() * (i + 1)); [a[i], a[j]] = [a[j], a[i]]; } return a; }
function qzLe(txt) {
  const a = txt.indexOf('{'), b = txt.lastIndexOf('}');
  if (a < 0 || b < a) throw new Error('sem JSON');
  const j = JSON.parse(txt.slice(a, b + 1));
  const lista = (j.q || j.perguntas || []).map(x => {
    const ops = (x.o || x.opcoes || []).map(o => String(o).trim()).filter(Boolean);
    const c = Number(x.c !== undefined ? x.c : x.correta);
    if (!x.p || ops.length !== 5 || !(c >= 0 && c < 5) || new Set(ops).size !== 5) return null;
    const certa = ops[c];
    const emb = qzEmbaralha(ops.slice());
    return { p: String(x.p).trim(), o: emb, c: emb.indexOf(certa), l: String(x.l || '').trim() };
  }).filter(Boolean);
  if (lista.length < 4) throw new Error('poucas perguntas');
  return lista;
}
/* trechos do texto de cada livro, espalhados do começo ao fim (inclui o desfecho),
   para a IA perguntar só sobre o que está no livro de verdade */
async function qzTrechos(b, limite) {
  const t = TRL(), gid = t.gids[b.id];
  if (!gid || gid === -1) return '';
  const obj = shelfBook(gid) || GCACHE[gid];
  if (!obj) return '';
  let tx = '';
  try { tx = await textoDoLivro(Object.assign({ gid }, obj)); } catch (e) { return ''; }
  tx = String(tx || '').replace(/\r/g, '');
  const ini = tx.search(/\*\*\* ?START OF/i); if (ini >= 0) tx = tx.slice(tx.indexOf('\n', ini) + 1);
  const fim = tx.search(/\*\*\* ?END OF/i); if (fim > 0) tx = tx.slice(0, fim);
  tx = tx.replace(/[ \t]+/g, ' ').replace(/\n{3,}/g, '\n\n').trim();
  if (tx.length <= limite) return tx;
  const partes = 7, tam = Math.floor(limite / partes), out = [];
  for (let i = 0; i < partes; i++) {
    const pos = i === partes - 1 ? tx.length - tam : Math.floor((tx.length - tam) * i / (partes - 1));
    out.push(tx.slice(pos, pos + tam));
  }
  return out.join('\n[…]\n');
}
async function qzGera() {
  const t = TRL(), n = t.nivel, livros = trPlano(n);
  const total = Math.max(5, Math.min(8, livros.length * 2 + 1));
  qzAbre(`<div class="qz-carrega"><div class="qz-spin"></div><b>Preparando suas perguntas…</b><span class="muted small">A IA está relendo trechos dos seus livros.</span></div>`);
  const limite = Math.floor(21000 / Math.max(1, livros.length));
  const textos = await Promise.all(livros.map(b => qzTrechos(b, limite)));
  const lista = livros.map((b, i) => `### ${b.t} — ${b.a}\n` + (textos[i] ? `TRECHOS DO LIVRO:\n${textos[i]}` : '(sem o texto: pergunte só o que é muito conhecido deste livro)')).join('\n\n');
  const corpo = { modo: 'quiz', text: lista, context: total + '|' + (trTent(n) + 1) + '|' + Math.random().toString(36).slice(2, 7), title: 'Quiz da Trilha', author: '' };
  let ultimo = '';
  for (let k = 0; k < 2; k++) {
    try {
      const r = await api('/api/ai', { method: 'POST', body: JSON.stringify(corpo) });
      const q = qzLe(String((await r.json()).text || ''));
      Object.assign(QZ, { q: q.slice(0, total), i: 0, certas: 0, resp: [], contou: false });
      return qzPergunta();
    } catch (e) { ultimo = e.message; }
  }
  qzAbre(`<div class="qz-ic">😕</div><h2>Não consegui montar o quiz agora</h2><p class="muted">A IA não respondeu direito${/sem JSON|poucas/.test(ultimo) ? '' : ' (' + esc(ultimo) + ')'}. Isso não gasta nenhuma tentativa.</p>
    <div class="av-bts"><button class="btn primary" data-q="gera">Tentar de novo</button><button class="btn" data-q="fecha">Fechar</button></div>`);
}
function qzPergunta() {
  const q = QZ.q[QZ.i], tot = QZ.q.length;
  qzAbre(`<div class="qz-top"><span class="qz-tag">Pergunta ${QZ.i + 1} de ${tot}</span><button class="qz-x" data-q="fecha" aria-label="Fechar">✕</button></div>
    <div class="mbar" style="margin:.2rem 0 1rem"><i style="width:${Math.round(QZ.i / tot * 100)}%"></i></div>
    ${q.l ? `<small class="muted">${esc(q.l)}</small>` : ''}<h3 class="qz-p">${esc(q.p)}</h3>
    <div class="qz-ops">${q.o.map((o, k) => `<button class="qz-op" data-q="resp" data-k="${k}"><span>${'ABCDE'[k]}</span>${esc(o)}</button>`).join('')}</div>`);
}
function qzResponde(k) {
  const t = TRL(), n = t.nivel, q = QZ.q[QZ.i];
  if (!QZ.contou) { QZ.contou = true; t.tent = t.tent || {}; t.tent[n] = trTent(n) + 1; Store.save(state); }  // começou a responder: conta a tentativa
  const ok = k === q.c; if (ok) QZ.certas++;
  QZ.resp.push({ ok, k });
  const bts = document.querySelectorAll('#qz .qz-op');
  bts.forEach((b, i) => { b.disabled = true; if (i === q.c) b.classList.add('certa'); else if (i === k) b.classList.add('errada'); });
  setTimeout(() => { QZ.i++; if (QZ.i < QZ.q.length) qzPergunta(); else qzFim(); }, ok ? 700 : 1500);
}
function qzFim() {
  const t = TRL(), n = t.nivel, tot = QZ.q.length, pct = Math.round(QZ.certas / tot * 100), passou = QZ.certas / tot >= QZ_MIN;
  t.quiz = t.quiz || []; t.quiz.push({ n, em: Date.now(), certas: QZ.certas, tot, passou });
  if (t.quiz.length > 40) t.quiz = t.quiz.slice(-40);
  const erros = QZ.q.map((q, i) => ({ q, r: QZ.resp[i] })).filter(x => x.r && !x.r.ok);
  const revisao = erros.length ? `<details class="qz-rev"><summary>Ver as ${erros.length} que você errou</summary>${erros.map(x => `<p><b>${esc(x.q.p)}</b><br>✓ ${esc(x.q.o[x.q.c])}</p>`).join('')}</details>` : '';
  const placar = `<div class="qz-placar ${passou ? 'ok' : ''}"><b>${QZ.certas} de ${tot}</b><span>${pct}% de acertos</span></div>`;
  if (passou) {
    Store.save(state);
    qzAbre(`<div class="qz-ic">🎉</div><h2>Você passou!</h2>${placar}<p class="muted">Leu, entendeu e mostrou. ${n < 6 ? 'O próximo degrau está liberado.' : 'Você chegou ao fim da trilha!'}</p>${revisao}
      <div class="av-bts"><button class="btn primary" data-q="sobe">${n < 6 ? 'Subir de degrau' : 'Concluir a trilha'}</button></div>`);
    return;
  }
  const resta = QZ_TENT - trTent(n);
  if (resta > 0) {
    Store.save(state);
    qzAbre(`<div class="qz-ic">💪</div><h2>Quase lá</h2>${placar}<p class="muted">Você precisa de 60% para passar. ${resta === 1 ? 'Ainda resta 1 tentativa' : `Ainda restam ${resta} tentativas`}, com perguntas novas. Se quiser, releia os trechos que ficaram confusos antes de tentar.</p>${revisao}
      <div class="av-bts"><button class="btn primary" data-q="gera">Tentar de novo</button><button class="btn" data-q="fecha">Depois</button></div>`);
    return;
  }
  const novos = trNovosLivros(n);
  Store.save(state);
  qzAbre(`<div class="qz-ic">📚</div><h2>Não foi dessa vez, e tudo bem</h2>${placar}<p class="muted">Você usou as 3 tentativas. Separei <b>livros novos do mesmo nível</b> para você continuar treinando. Quando ler todos, faça o quiz sobre eles para subir de degrau.</p>
    <ul class="qz-livros">${novos.map(b => `<li><b>${esc(b.t)}</b> <small class="muted">${esc(b.a)}</small></li>`).join('')}</ul>${revisao}
    <div class="av-bts"><button class="btn primary" data-q="fecha">Ver meus livros novos</button></div>`);
}
document.addEventListener('click', e => {
  const el = e.target.closest('#qz [data-q]'); if (!el) return;
  const a = el.dataset.q;
  if (a === 'fecha') {
    if (QZ.contou && QZ.i < QZ.q.length) {
      confirma('Sair do quiz?', 'Esta tentativa já está contando. Se sair agora, ela é perdida.', { ic: '📝', ok: 'Sair', nao: 'Continuar o quiz' }).then(ok => { if (ok) { QZ.i = QZ.q.length; qzFim(); } });
      return;
    }
    qzFecha();
  }
  else if (a === 'gera') qzGera();
  else if (a === 'resp') qzResponde(Number(el.dataset.k));
  else if (a === 'sobe') { qzFecha(); trSobeDegrau(); }
});

/* acha o livro numa biblioteca gratuita (Gutenberg e, se não tiver lá, a Wikisource) */
async function trResolve(b) {
  const t = TRL();
  if (t.gids[b.id] !== undefined && t.gids[b.id] !== 0) { TRS.res[b.id] = t.gids[b.id]; return; }
  if (TRS.res[b.id] !== undefined) return;
  const mt = b.mt.map(norm), last = norm(b.a.split(' ').pop());
  const casa = g => mt.some(m => norm(g.title).includes(m)) && (!last || norm(g.author || '').includes(last) || norm(g.author || '') === '');
  let hit = null, falhou = false;
  try {
    hit = (await fetchList({ search: b.a.split(' ').pop() + ' ' + b.mt[0], languages: b.l })).find(casa);
    if (!hit) hit = (await fetchList({ search: b.mt[0], languages: b.l })).find(casa);
  } catch (e) { falhou = true; }
  if (!hit) {
    try {
      const ws = await buscaWikisource(b.t, [b.l]);
      hit = ws.find(g => mt.some(m => norm(g.title) === m || norm(g.title).startsWith(m))) || ws.find(g => mt.some(m => norm(g.title).includes(m)));
      if (hit && !hit.author) hit.author = b.a;
      falhou = false;
    } catch (e) {}
  }
  if (hit) { TRS.res[b.id] = hit.gid; t.gids[b.id] = hit.gid; Store.save(state); }
  else TRS.res[b.id] = falhou ? -1 : 0;
  const el = document.querySelector('[data-tr="' + b.id + '"] .tract');
  if (el) el.innerHTML = trAct(b);
}
async function trResolveVisiveis(lista) {
  const q = lista.filter(b => TRS.res[b.id] === undefined);
  const worker = async () => { while (q.length) await trResolve(q.shift()); };
  await Promise.all([worker(), worker(), worker()]);
}
function trAct(b) {
  const feito = trFeito(b);
  const marca = feito ? '<span class="trok">✓ Lido</span>' : `<button class="btn sm" data-g="trfeito" data-id="${b.id}">Já li</button><button class="btn sm ghost" data-g="trtroca" data-id="${b.id}" title="Trocar por outro livro do mesmo nível">Trocar</button>`;
  const r = TRS.res[b.id] !== undefined ? TRS.res[b.id] : (TRL().gids[b.id] || undefined);
  if (r === undefined) return `<span class="muted small">Procurando nas bibliotecas…</span>${marca}`;
  if (r && r !== -1 && GCACHE[r]) return tileAct(GCACHE[r]) + marca;
  if (r && r !== -1) {
    const sb = shelfBook(r);
    if (sb) return `<button class="btn sm primary" data-x="read" data-id="${sb.id}">${sb.currentPage > 0 ? 'Continuar' : 'Ler'}</button>${marca}`;
  }
  return `<button class="btn sm" data-x="psearch" data-q="${esc(b.t)}">Procurar</button>${marca}`;
}
function trCard(b, i, atual) {
  const feito = trFeito(b);
  return `<article class="card brc trc ${feito ? 'feito' : ''}" data-tr="${b.id}" style="animation-delay:${Math.min(i, 8) * 45}ms">${cv({ gid: 'tr_' + b.id, title: b.t, author: b.a })}
    <div class="brm"><div class="brth">${esc(b.tam)}${b.l === 'en' ? ' · em inglês' : ''}</div><h3>${esc(b.t)}</h3><div class="by">${esc(b.a)}</div>
    <p>${esc(b.why)}</p><div class="bract tract">${atual ? trAct(b) : ''}</div></div></article>`;
}
function trEscada(nv) {
  return `<div class="trescada">${[1, 2, 3, 4, 5, 6].map(n => {
    const D = TR_DEGRAUS[n];
    return `<div class="trd ${n < nv ? 'ok' : n === nv ? 'on' : ''}" title="${esc(D.n)}"><span>${n < nv ? '✓' : D.e}</span><small>${esc(D.n)}</small></div>`;
  }).join('')}</div>`;
}
function trPerguntas() {
  const t = TRL(), r = t.resp || {};
  const ch = (campo, l) => l.map(([v, tx]) => `<button class="gchip ${r[campo] === v ? 'on' : ''}" data-g="trresp" data-v="${campo}" data-id="${v}">${tx}</button>`).join('');
  return `<section class="card"><h2>🧭 Descubra seu nível de leitor</h2>
    <p class="muted" style="margin-top:0">Duas perguntas rápidas para montar uma trilha de livros no seu ritmo: começa com textos curtos e simples e vai ficando mais rica aos poucos.</p>
    <p style="margin:1rem 0 .4rem"><b>Com que frequência você lê?</b></p>
    <div class="gchips">${ch('freq', [[0, 'Não leio ou quase nunca'], [1, 'Algumas vezes por mês'], [2, 'Algumas vezes por semana'], [3, 'Todo dia']])}</div>
    <p style="margin:1.2rem 0 .4rem"><b>Como você se sente lendo um livro?</b></p>
    <div class="gchips">${ch('conf', [[0, 'Me canso rápido ou acho difícil'], [1, 'Leio tranquilo livros simples'], [2, 'Encaro clássicos e textos longos']])}</div>
    <div class="bookact" style="margin-top:1.2rem"><button class="btn primary" data-g="trcomecar">Montar minha trilha</button></div></section>`;
}
function renderTrilha() {
  const t = TRL();
  if (!t.resp || !t.nivel) return trPerguntas();
  trConfereSubida();
  const nv = t.nivel, D = TR_DEGRAUS[nv], fr = freqReal();
  const lista = trPlano(nv);
  const feitos = lista.filter(trFeito).length, meta = lista.length;
  setTimeout(() => trResolveVisiveis(lista), 0);
  const prox = nv < 6 ? trLivrosDoDegrau(nv + 1).slice(0, TR_DEGRAUS[nv + 1].meta) : [];
  const tent = trTent(nv), lote = (t.lote || {})[nv] || 0, pronto = feitos >= meta && meta > 0;
  const quizCard = t.completa
    ? `<section class="card trquiz ok"><div class="tremoji">🏛️</div><div><b>Trilha completa!</b><p class="muted small" style="margin:.2rem 0 0">Você passou pelos 6 degraus. Continue lendo o que quiser: a biblioteca inteira é sua.</p></div></section>`
    : pronto
      ? `<section class="card trquiz pronto"><div class="tremoji">📝</div><div style="flex:1"><b>Você leu todos os livros! Agora é o quiz</b>
          <p class="muted small" style="margin:.2rem 0 .6rem">Perguntas simples sobre os livros que você leu. Acerte 60% para ${nv < 6 ? 'subir de degrau' : 'concluir a trilha'}. ${tent ? `Tentativas usadas: ${tent} de ${QZ_TENT}.` : 'Você tem 3 tentativas.'}</p>
          <button class="btn primary" data-g="trquiz">${tent ? 'Tentar o quiz de novo' : 'Fazer o quiz'}</button></div></section>`
      : `<section class="card trquiz"><div class="tremoji">🔒</div><div><b>Quiz do degrau</b><p class="muted small" style="margin:.2rem 0 0">Leia ${meta === 1 ? 'o livro' : `os ${meta} livros`} abaixo para liberar o quiz (faltam ${meta - feitos}). Acertando 60% das perguntas, você sobe de degrau.</p></div></section>`;
  const dicas = {
    1: 'Leia um conto por vez, sem pressa. Terminou? Marque como lido e escolha o próximo.',
    2: 'Achou uma palavra estranha? Selecione e toque em ✨ Significado. Isso vai acontecer mais daqui pra frente, e tudo bem.',
    3: 'Romances inteiros! Leia um capítulo por dia e deixe a história te puxar.',
    4: 'Clássicos têm frases longas. Se travar, leia o parágrafo em voz baixa: ajuda muito.',
    5: 'Grife as frases que te marcarem 🖍. Voltar nelas depois é metade do prazer desses livros.',
    6: 'Livros grandes se leem em partes. Uma meta de páginas por dia funciona melhor que tentar devorar.'
  };
  const sug = t.sugerirMeta && state.settings.dailyGoal < t.sugerirMeta;
  return `<section class="card trhead">
    <div class="trtop"><div class="tremoji">${D.e}</div><div><small class="muted">Seu nível de leitor</small><h2 style="margin:.1rem 0">${esc(D.leitor)}</h2>
      <div class="muted small">Degrau ${nv} de 6 · ${esc(D.n)}</div></div></div>
    ${trEscada(nv)}
    <div class="trnums">
      <div><b>${esc(fr.rot)}</b><small>Frequência real · ${fr.dias} ${fr.dias === 1 ? 'dia' : 'dias'} com leitura nos últimos 30</small></div>
      <div><b>${esc(FREQ_DECL[t.resp.freq] || '')}</b><small>Como você lia quando começou</small></div>
      <div><b>${feitos} de ${meta}</b><small>livros lidos para liberar o quiz</small></div>
    </div>
    <div class="mbar"><i style="width:${Math.min(100, Math.round(feitos / Math.max(1, meta) * 100))}%"></i></div>
    ${(() => {
      const mt = metaTrilha(nv, feitos), mprox = feitos < meta ? metaTrilha(nv, feitos + 1) : (nv < 6 ? metaTrilha(nv + 1, 0) : mt);
      if (t.metaAuto) return `<div class="trmeta"><div><small class="muted">Meta diária da trilha</small><b>${state.settings.dailyGoal} min por dia</b>
        <small class="muted">${feitos < meta ? `Sobe para ${mprox} min quando você terminar o próximo livro.` : (nv < 6 ? `Passando no quiz, sobe para ${mprox} min.` : 'Você está no ritmo máximo da trilha. 💪')}</small></div>
        <button class="btn sm" data-g="trmetaoff">Usar meta própria</button></div>`;
      return `<div class="trmeta"><div><small class="muted">Meta diária</small><b>${state.settings.dailyGoal} ${unitLabel()} por dia (sua)</b>
        <small class="muted">Pela trilha seria ${mt} min, subindo aos poucos a cada livro.</small></div>
        <button class="btn sm primary" data-g="trmetaon">Usar meta da trilha</button></div>`;
    })()}
    <p class="small" style="margin:.8rem 0 0">💡 ${dicas[nv]}</p>
    ${sug ? `<div class="trsug">Você subiu de degrau! Que tal aumentar a meta diária para <b>${t.sugerirMeta} minutos</b>? <button class="btn sm primary" data-g="trmeta">Aumentar</button><button class="btn sm" data-g="trmetanao">Agora não</button></div>` : ''}
    ${!t.on ? '<div class="trsug">A trilha está pausada. <button class="btn sm primary" data-g="trligar">Retomar trilha</button></div>' : ''}
  </section>
  ${quizCard}
  <h3 class="sechead">${D.e} ${lote ? 'Seus livros novos' : 'Seus livros deste degrau'} <span class="muted small">${esc(D.d)}</span></h3>
  <div class="brgrid">${lista.map((b, i) => trCard(b, i, true)).join('')}</div>
  ${prox.length ? `<h3 class="sechead">🔒 Próximo degrau: ${esc(TR_DEGRAUS[nv + 1].n)}</h3><p class="muted small" style="margin:-.3rem 0 .7rem">${esc(TR_DEGRAUS[nv + 1].d)} Libera quando você passar no quiz deste degrau.</p>
    <div class="trprox">${prox.map(b => `<div><b>${esc(b.t)}</b><small>${esc(b.a)}</small></div>`).join('')}</div>` : ''}
  <section class="card" style="margin-top:1.2rem"><h2>Ajustar a trilha</h2>
    <p class="muted small" style="margin-top:0">Os livros são escolhidos pelos seus gostos (${esc(((state.profile && state.profile.genres) || []).map(genreLabel).filter(Boolean).join(', ') || 'nenhum escolhido')}) e pelos idiomas que você lê.</p>
    <div class="bookact">
      ${nv > 1 ? '<button class="btn" data-g="trdesce">Está difícil: voltar um degrau</button>' : ''}
      <button class="btn" data-g="trrefaz">Refazer as perguntas</button>
      ${t.on ? '<button class="btn" data-g="trpausa">Pausar trilha</button>' : ''}
    </div></section>`;
}
VIEWS.trilha = renderTrilha;
// card no Hoje
const _vTodayTr = VIEWS.today;
VIEWS.today = function () {
  const t = TRL();
  let c = '';
  if (!t.resp) c = `<section class="card trmini"><div class="tremoji">🧭</div><div><b>Descubra seu nível de leitor</b><p class="muted small" style="margin:.2rem 0 .5rem">Responda 2 perguntas e receba uma trilha de livros que fica mais desafiadora aos poucos.</p><button class="btn sm primary" data-x="go" data-v="trilha">Começar</button></div></section>`;
  else if (t.on && t.nivel) {
    const D = TR_DEGRAUS[t.nivel], lista = trPlano(t.nivel), f = lista.filter(trFeito).length;
    const lendo = lista.find(b => { const g = t.gids[b.id]; const sb = g && shelfBook(g); return sb && sb.status === 'reading'; });
    c = `<section class="card trmini"><div class="tremoji">${D.e}</div><div style="flex:1"><small class="muted">Trilha do Leitor · ${esc(D.leitor)}</small><b style="display:block">${t.completa ? 'Trilha completa 🏛️' : f >= lista.length ? '📝 Livros lidos: hora do quiz!' : lendo ? 'Continue: ' + esc(lendo.t) : esc(D.n) + ` · ${f} de ${lista.length} livros`}</b>
      <div class="mbar" style="margin:.4rem 0 .5rem"><i style="width:${Math.min(100, Math.round(f / Math.max(1, lista.length) * 100))}%"></i></div>
      <button class="btn sm primary" data-x="go" data-v="trilha">${!t.completa && f >= lista.length ? 'Fazer o quiz' : 'Abrir trilha'}</button></div></section>`;
  }
  const h = _vTodayTr();
  return c ? h.replace('</section>', '</section>' + c) : h;
};

document.addEventListener('click', e => {
  const el = e.target.closest('[data-g]'); if (!el) return;
  const g = el.dataset.g, id = el.dataset.id, t = TRL();
  switch (g) {
    case 'trresp': { t.resp = Object.assign({}, t.resp || {}, { [el.dataset.v]: Number(id) }); Store.save(state); render(); break; }
    case 'trcomecar': {
      const r = t.resp || {};
      if (!(r.freq >= 0) || !(r.conf >= 0)) { toast('Responda as duas perguntas.'); break; }
      r.em = todayStr(); t.nivel = nivelInicial(r.freq, r.conf); t.on = true; t.inicio = t.inicio || todayStr();
      if (t.metaAuto === undefined) t.metaAuto = true;
      aplicaMetaTrilha();
      TRS.res = {}; Store.save(state); render(); window.scrollTo(0, 0);
      toast(`Trilha pronta! Você começa como ${TR_DEGRAUS[t.nivel].leitor}, com meta de ${state.settings.dailyGoal} minutos por dia.`);
      break;
    }
    case 'trfeito': { t.feitos[id] = Date.now(); Store.save(state); render(); break; }
    case 'trquiz': if (trTent(t.nivel) >= QZ_TENT) { trNovosLivros(t.nivel); Store.save(state); render(); break; } qzIntro(); break;
    case 'trtroca': {
      const n = t.nivel, ids = (t.plano && t.plano[n]) || [];
      const usados = new Set(((t.usados || {})[n] || []).concat(ids));
      const opc = trLivrosDoDegrau(n).filter(b => !ids.includes(b.id) && !trFeito(b));
      const novo = opc.find(b => !usados.has(b.id)) || opc[0];
      if (!novo) { toast('Não há outro livro deste nível para trocar.'); break; }
      t.usados = t.usados || {}; t.usados[n] = Array.from(new Set((t.usados[n] || []).concat([id])));
      t.plano[n] = ids.map(x => x === id ? novo.id : x);
      Store.save(state); render(); toast(`Trocado por “${novo.t}”.`);
      break;
    }
    case 'trdesce': if (t.nivel > 1) { t.nivel--; TRS.res = {}; aplicaMetaTrilha(); Store.save(state); render(); window.scrollTo(0, 0); } break;
    case 'trrefaz': t.resp = null; t.nivel = 0; Store.save(state); render(); window.scrollTo(0, 0); break;
    case 'trpausa': t.on = false; Store.save(state); render(); break;
    case 'trligar': t.on = true; aplicaMetaTrilha(); Store.save(state); render(); break;
    case 'trmeta': state.settings.dailyGoal = t.sugerirMeta; t.sugerirMeta = 0; commit(); toast('Meta atualizada.'); break;
    case 'trmetanao': t.sugerirMeta = 0; Store.save(state); render(); break;
    case 'trmetaon': t.metaAuto = true; t.sugerirMeta = 0; aplicaMetaTrilha(); commit(); toast(`Meta da trilha ativada: ${state.settings.dailyGoal} minutos por dia.`); break;
    case 'trmetaoff': t.metaAuto = false; commit(); toast('Pronto: a meta agora é sua. Mude quando quiser em Ajustes.'); break;
  }
});
// ao terminar um livro, confere se sobe de degrau
const _finishBookTr = finishBook;
finishBook = function (bid) { const r = _finishBookTr.apply(this, arguments); setTimeout(trConfereSubida, 800); return r; };

/* ---------- leitor sem distração: com o mouse parado por 3 s, as barras de cima e de baixo somem
   (as setas do teclado viram as páginas sem trazê-las de volta); mexeu o mouse, elas voltam ---------- */
(function () {
  const temMouse = matchMedia('(hover: hover) and (pointer: fine)');
  let tm = null;
  const rd = () => document.getElementById('reader');
  function mostra() {
    const r = rd(); if (!r) return;
    r.classList.remove('calmo');
    clearTimeout(tm);
    if (!temMouse.matches || r.hidden) return;
    tm = setTimeout(esconde, 3000);
  }
  function esconde() {
    const r = rd(); if (!r || r.hidden) return;
    // não some com o mouse em cima de uma barra, com texto selecionado ou com algum menu aberto
    if (r.querySelector('.rhead:hover, .rfoot:hover') || document.getElementById('rtool') || document.getElementById('av-f') || document.getElementById('hpanel') ||
        r.querySelector('.rpop:not([hidden]), .rmenu:not([hidden]), [data-aberto]') || String(getSelection()).trim()) { tm = setTimeout(esconde, 1500); return; }
    r.classList.add('calmo');
  }
  // só o mouse de verdade traz as barras de volta (no celular quem faz isso é o toque no meio da página)
  ['pointermove', 'pointerdown', 'wheel'].forEach(ev => document.addEventListener(ev, e => {
    const r = rd(); if (!r || r.hidden) return;
    if (ev !== 'wheel' && e.pointerType && e.pointerType !== 'mouse') return;
    if (ev === 'pointermove' && e.movementX === 0 && e.movementY === 0) return;  // a página mudou embaixo do mouse parado
    mostra();
  }, { passive: true }));
  window.rBarrasMostra = mostra;
  // título centralizado: mede quanto espaço os botões ocupam de cada lado para o nome nunca ficar por cima deles
  function ajustaTitulo() {
    const h = document.querySelector('#reader .rhead'), t = h && h.querySelector('.rtitle');
    if (!h || !t || innerWidth <= 900) return;
    const r = h.getBoundingClientRect();
    let esq = 0, dir = 0;
    [...h.children].forEach(c => {
      if (c === t) return;
      const b = c.getBoundingClientRect();
      if (b.left + b.width / 2 < r.left + r.width / 2) esq = Math.max(esq, b.right - r.left);
      else dir = Math.max(dir, r.right - b.left);
    });
    h.style.setProperty('--rlado', (Math.max(esq, dir) + 16) + 'px');
  }
  new MutationObserver(ajustaTitulo).observe(document.getElementById('reader'), { childList: true });
  addEventListener('resize', ajustaTitulo);
  // quando o leitor abre, começa a contar
  new MutationObserver(() => { const r = rd(); if (r && !r.hidden) mostra(); else { clearTimeout(tm); if (r) r.classList.remove('calmo'); } })
    .observe(document.getElementById('reader'), { attributes: true, attributeFilter: ['hidden'] });
})();

/* ============ Lembrete de leitura que chega com o app fechado ============ */
// guarda um resumo para o lembrete saber (sem abrir o app) se você já leu hoje
function infoLembrete() {
  const hoje = todayStr();
  let feito = state.lembInfo && state.lembInfo.feito || '';
  if (goalMet(hoje) || ((dayMap()[hoje] || {}).minutes > 0)) feito = hoje;
  const lendo = state.books.filter(b => b.status === 'reading' && b.gid).sort((a, b) => (b.lastRead || 0) - (a.lastRead || 0))[0];
  const falta = Math.max(0, (state.settings.dailyGoal || 0) - (goalVal(hoje) || 0));
  return { feito, seq: computeStreak(), livro: lendo ? lendo.title : '', meta: state.settings.dailyGoal || 15, un: state.settings.goalType === 'pages' ? 'páginas' : 'minutos', falta, hora: state.settings.reminder || '' };
}
const _saveLemb = Store.save;
Store.save = function (s) {
  try { if (s === state) { _map = null; s.lembInfo = infoLembrete(); } } catch (e) {}
  return _saveLemb.call(Store, s);
};
async function aplicaLembrete(avisar) {
  const hora = state.settings.reminder || '';
  try {
    if (APP.plat === 'android' && window.PaginasAndroid && PaginasAndroid.agendarLembrete) {
      if (hora && PaginasAndroid.pedirPermissao) PaginasAndroid.pedirPermissao();
      PaginasAndroid.agendarLembrete(JSON.stringify({ on: !!hora, hora }));
    } else if (IS_APP && APP.plat === 'windows') {
      await (await api('/api/lembrete', { method: 'POST', body: JSON.stringify({ on: !!hora, hora }) })).json();
    } else return;
    state.settings.lembAplicado = hora || 'off'; try { localStorage.setItem(KEY, JSON.stringify(state)); } catch (e) {} if (IS_APP) diskSave(state);
    if (avisar) toast(hora ? `Pronto: lembrete de leitura às ${hora}, mesmo com o Páginas fechado.` : 'Lembrete de leitura desligado.');
  } catch (e) { if (avisar) toast('Não consegui agendar o lembrete: ' + e.message); }
}
document.addEventListener('change', e => {
  if (e.target && e.target.dataset && e.target.dataset.set === 'reminder') setTimeout(() => aplicaLembrete(true), 50);
});
setTimeout(function inicioTr() {
  if (!window.__booted) return setTimeout(inicioTr, 300);
  try {
    const t = TRL();
    if (t.on && t.nivel && t.metaAuto === undefined) { t.metaAuto = true; t.sugerirMeta = 0; if (aplicaMetaTrilha()) { Store.save(state); render(); } }
  } catch (e) {}
  try { _map = null; state.lembInfo = infoLembrete(); if (IS_APP) diskSave(state); } catch (e) {}
  // quem já tinha lembrete antes desta versão passa a receber com o app fechado
  if ((state.settings.reminder || 'off') !== (state.settings.lembAplicado || 'off') || state.settings.reminder) aplicaLembrete(false);
}, 900);
</script>
<script>
/* ============ Livros em PDF: importar, moldar ao leitor do Páginas e ver as páginas originais ============ */
const PDFX = { lib: null, docs: {} };
const PDF_VER = 3;   // sobe quando a forma de moldar o PDF melhora (2: ilustrações; 3: páginas visuais)

// o pdf.js vem embutido no app (sem internet) e só é carregado na primeira vez que um PDF é usado
async function pdfLib() {
  if (PDFX.lib) return PDFX.lib;
  const lib = document.getElementById('pdfjs-lib'), wk = document.getElementById('pdfjs-worker');
  if (!lib || !wk) throw new Error('A leitura de PDF não está incluída nesta cópia do Páginas. Baixe a versão mais nova pelo site.');
  await new Promise((ok, nao) => {
    const s = document.createElement('script');
    s.src = URL.createObjectURL(new Blob([lib.textContent], { type: 'text/javascript' }));
    s.onload = ok; s.onerror = () => nao(new Error('Não consegui preparar a leitura de PDF.'));
    document.head.appendChild(s);
  });
  const L = window.pdfjsLib || window['pdfjs-dist/build/pdf'];
  if (!L) throw new Error('Não consegui preparar a leitura de PDF.');
  L.GlobalWorkerOptions.workerSrc = URL.createObjectURL(new Blob([wk.textContent], { type: 'text/javascript' }));
  PDFX.lib = L;
  return L;
}

// abre um PDF; se tiver senha, pergunta (com o aviso do tema do app)
async function pdfAbre(bytes, nome) {
  const L = await pdfLib();
  const task = L.getDocument({ data: bytes, isEvalSupported: false, disableAutoFetch: true });
  let cancelou = false;
  task.onPassword = (responde, motivo) => {
    aviso({ ic: '🔒', t: motivo === 2 ? 'Senha incorreta' : 'Este PDF tem senha', x: (nome ? '“' + nome + '” ' : '') + 'está protegido. Digite a senha para abrir.', ok: 'Abrir', nao: 'Cancelar',
      campos: [{ rot: 'Senha do PDF', valor: '', max: 200, senha: true }] }).then(r => {
      if (r && r[0]) responde(r[0]); else { cancelou = true; task.destroy(); }
    });
  };
  try { return await task.promise; }
  catch (e) {
    if (cancelou || e.name === 'PasswordException') throw new Error('Este PDF é protegido por senha e não foi aberto.');
    if (e.name === 'InvalidPDFException') throw new Error('O arquivo está corrompido ou não é um PDF válido.');
    if (e.name === 'MissingPDFException') throw new Error('Não encontrei o arquivo do PDF.');
    throw new Error('Não consegui abrir o PDF: ' + (e.message || e));
  }
}

/* ---------- extrair o texto e moldar em parágrafos, diálogos, ênfases e capítulos ---------- */
const PDF_ITAL = /italic|oblique|[-,]it$|[-,]ital|kursiv/i, PDF_NEG = /bold|black|heavy|semibold|demi|[-,]bd$/i;
function pdfEstilo(page, nome) {
  try {
    if (!page.commonObjs.has(nome)) return 0;
    const f = page.commonObjs.get(nome) || {};
    const n = String(f.name || f.loadedName || '');
    return (f.italic || PDF_ITAL.test(n) ? 1 : 0) | (f.bold || f.black || PDF_NEG.test(n) ? 2 : 0);
  } catch (e) { return 0; }
}
// junta os pedaços de texto de uma página em linhas, com itálico _assim_ e negrito **assim**
/* onde estão as ilustrações da página (pela lista de desenho do PDF), em frações da página: [x0, topo, x1, base] */
function pdfFiguras(ops, page) {
  const O = PDFX.lib.OPS, figs = [];
  const mul = (m, n) => [m[0] * n[0] + m[2] * n[1], m[1] * n[0] + m[3] * n[1], m[0] * n[2] + m[2] * n[3], m[1] * n[2] + m[3] * n[3], m[0] * n[4] + m[2] * n[5] + m[4], m[1] * n[4] + m[3] * n[5] + m[5]];
  let ctm = [1, 0, 0, 1, 0, 0]; const pilha = [];
  let desenhos = 0;
  const pintura = new Set([O.fill, O.eoFill, O.stroke, O.fillStroke, O.eoFillStroke, O.closeFillStroke, O.closeEOFillStroke, O.closeStroke, O.shadingFill].filter(x => x !== undefined));
  const [vx0, vy0, vx1, vy1] = page.view, W = vx1 - vx0, H = vy1 - vy0;
  const img = new Set([O.paintImageXObject, O.paintInlineImageXObject, O.paintImageXObjectRepeat, O.paintJpegXObject].filter(x => x !== undefined));
  for (let i = 0; i < ops.fnArray.length; i++) {
    const f = ops.fnArray[i], a = ops.argsArray[i];
    if (pintura.has(f)) { desenhos++; continue; }
    if (f === O.save) pilha.push(ctm);
    else if (f === O.restore) ctm = pilha.pop() || [1, 0, 0, 1, 0, 0];
    else if (f === O.transform) ctm = mul(ctm, a);
    else if (f === O.paintFormXObjectBegin) { pilha.push(ctm); if (a && Array.isArray(a[0])) ctm = mul(ctm, a[0]); }
    else if (f === O.paintFormXObjectEnd) ctm = pilha.pop() || [1, 0, 0, 1, 0, 0];
    else if (img.has(f)) {
      const pts = [[0, 0], [1, 0], [0, 1], [1, 1]].map(([x, y]) => [ctm[0] * x + ctm[2] * y + ctm[4], ctm[1] * x + ctm[3] * y + ctm[5]]);
      const xs = pts.map(p => p[0]), ys = pts.map(p => p[1]);
      const x0 = Math.max(0, (Math.min(...xs) - vx0) / W), x1 = Math.min(1, (Math.max(...xs) - vx0) / W);
      const t0 = Math.max(0, (vy1 - Math.max(...ys)) / H), t1 = Math.min(1, (vy1 - Math.min(...ys)) / H);
      if (x1 - x0 < 0.12 || t1 - t0 < 0.06 || (x1 - x0) * (t1 - t0) < 0.03) continue;   // ícones, enfeites e fios
      figs.push({ b: [x0, t0, x1, t1], topoY: vy1 - t0 * H });
    }
  }
  const vistos = new Set();
  const lista = figs.filter(g => { const k = g.b.map(v => v.toFixed(3)).join(); if (vistos.has(k)) return false; vistos.add(k); return true; }).slice(0, 6);
  lista.desenhos = desenhos;
  return lista;
}
async function pdfLinhas(page, comEstilo) {
  const tc = await page.getTextContent();
  let figs = [];
  if (comEstilo) { try { figs = pdfFiguras(await page.getOperatorList(), page); } catch (e) { comEstilo = false; } }
  const its = tc.items.filter(i => i.str !== undefined && (i.str.trim() || i.hasEOL)).map(i => ({
    s: i.str, x: i.transform[4], y: i.transform[5], w: i.width || 0, t: Math.abs(i.transform[3]) || Math.hypot(i.transform[2], i.transform[3]) || i.height || 10,
    e: comEstilo && i.str.trim() ? pdfEstilo(page, i.fontName) : 0
  })).filter(i => i.s.trim());
  its.sort((a, b) => (b.y - a.y) || (a.x - b.x));
  const linhas = [];
  for (const it of its) {
    const L = linhas[linhas.length - 1];
    if (L && Math.abs(L.y - it.y) <= Math.max(2, Math.min(L.t, it.t) * 0.45)) L.its.push(it);
    else linhas.push({ y: it.y, t: it.t, its: [it] });
  }
  const linhasFeitas = linhas.map(L => {
    L.its.sort((a, b) => a.x - b.x);
    let txt = '', est = 0, x1 = L.its[0].x, tam = 0;
    const abre = e => (e & 2 ? '**' : '') + (e & 1 ? '_' : ''), fecha = e => (e & 1 ? '_' : '') + (e & 2 ? '**' : '');
    for (const it of L.its) {
      const gap = it.x - x1;
      let peca = it.s;
      if (txt && gap > it.t * 0.22 && !/\s$/.test(txt) && !/^\s/.test(peca)) peca = ' ' + peca;
      if (it.e !== est) { txt = txt.replace(/(\s*)$/, fecha(est) + '$1'); const sp = peca.match(/^\s*/)[0]; peca = sp + abre(it.e) + peca.slice(sp.length); est = it.e; }
      txt += peca; x1 = it.x + it.w; tam = Math.max(tam, it.t);
    }
    txt = txt.replace(/(\s*)$/, fecha(est) + '$1').replace(/\s+/g, ' ').trim()
      .replace(/\*\*\s*\*\*/g, '').replace(/(^|[^\w])_\s*_(?=[^\w]|$)/g, '$1');
    return { txt, y: L.y, x0: L.its[0].x, x1, t: tam };
  }).filter(l => l.txt);
  const res = linhasFeitas;
  res.figs = figs; res.desenhos = figs.desenhos || 0;
  return res;
}
const pdfNorm = s => String(s || '').toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, '').replace(/[*_]/g, '').replace(/\d+/g, '#').replace(/\s+/g, ' ').trim();
const pdfModa = arr => { const c = {}; let m = null, n = 0; arr.forEach(v => { c[v] = (c[v] || 0) + 1; if (c[v] > n) { n = c[v]; m = v; } }); return m; };
const PDF_CAP = /^(cap[ií]tulo|chapter|parte|livro|pr[óo]logo|ep[íi]logo|introdu[çc][ãa]o|pref[áa]cio|apresenta[çc][ãa]o|ato|cena)\b/i;

async function pdfExtrai(doc, progresso) {
  const N = doc.numPages, comEstilo = N <= 900;
  const paginas = [];
  for (let p = 1; p <= N; p++) {
    const page = await doc.getPage(p);
    try { paginas.push(await pdfLinhas(page, comEstilo)); } catch (e) { paginas.push([]); }
    page.cleanup();
    if (progresso && (p % 3 === 0 || p === N)) progresso(p, N);
  }
  // cabeçalhos e rodapés que se repetem (título do livro, nome do autor, número de página)
  const conta = {};
  paginas.forEach(ls => {
    const pontas = new Set(ls.slice(0, 2).concat(ls.slice(-2)).map(l => pdfNorm(l.txt)));
    pontas.forEach(k => { conta[k] = (conta[k] || 0) + 1; });
  });
  const lim = Math.max(3, Math.ceil(N * 0.25));
  const ruido = l => /^[\s#ivxlcdm.\-–—|/]*$/i.test(pdfNorm(l.txt)) || /^(p[áa]g(ina)?|page)\s*#/i.test(pdfNorm(l.txt));
  paginas.forEach((ls, i) => {
    const corta = (l, j) => (j < 2 || j >= ls.length - 2) && (N >= 4 && conta[pdfNorm(l.txt)] >= lim || ruido(l));
    const figs = ls.figs || [], desenhos = ls.desenhos || 0;
    paginas[i] = ls.filter((l, j) => !corta(l, j));
    paginas[i].desenhos = desenhos;
    // uma imagem do tamanho da página inteira atrás do texto é fundo, não ilustração
    const letras = paginas[i].reduce((a, l) => a + l.txt.length, 0);
    paginas[i].figs = figs.filter(g => !((g.b[2] - g.b[0]) * (g.b[3] - g.b[1]) > 0.8 && letras > 400));
    // página visual: pouco texto e muito desenho (capa, título desenhado, mapa, ilustração vetorial) entra inteira
    paginas[i].visual = letras < 350 && (desenhos >= 25 || (paginas[i].figs.length && letras < 120));
  });
  // medidas do corpo do texto
  const todas = paginas.flat();
  const corpo = Number(pdfModa(todas.map(l => Math.round(l.t))) || 10);
  const margem = Number(pdfModa(todas.filter(l => Math.round(l.t) === corpo).map(l => Math.round(l.x0 / 2) * 2)) || 0);
  const larguras = todas.filter(l => Math.round(l.t) === corpo).map(l => l.x1 - l.x0).sort((a, b) => a - b);
  const largura = larguras[Math.floor(larguras.length * 0.9)] || 400;
  const vaos = [];
  paginas.forEach(ls => { for (let j = 1; j < ls.length; j++) { const g = ls[j - 1].y - ls[j].y; if (g > 0 && g < corpo * 4) vaos.push(Math.round(g)); } });
  const entre = Number(pdfModa(vaos) || corpo * 1.3);
  // capítulos pelo sumário do PDF
  const caps = {};
  try {
    const sum = await doc.getOutline();
    const vai = async (lista, nivel) => {
      for (const o of lista || []) {
        try {
          let d = o.dest; if (typeof d === 'string') d = await doc.getDestination(d);
          if (Array.isArray(d) && d[0]) { const pi = typeof d[0] === 'number' ? d[0] : await doc.getPageIndex(d[0]); (caps[pi] = caps[pi] || []).push(String(o.title || '').trim()); }
        } catch (e) {}
        if (nivel < 1 && o.items && o.items.length) await vai(o.items, nivel + 1);
      }
    };
    await vai(sum, 0);
  } catch (e) {}
  // monta o texto: parágrafos separados por linha em branco; "## " marca um título de capítulo
  let out = '', par = '', ant = null;
  const mapa = [];
  const fechaPar = () => { if (par.trim()) out += par.trim() + '\n\n'; par = ''; };
  paginas.forEach((ls, pi) => {
    mapa.push(out.length + par.length);
    const titulos = (caps[pi] || []).filter(Boolean);
    let pulaTitulo = new Set();
    if (titulos.length || ls.visual) fechaPar();
    if (ls.visual) {
      titulos.forEach(t => { out += '## ' + t.replace(/\s+/g, ' ') + '\n\n'; });
      out += `[[fig:${pi + 1}:0,0,1,1]]\n\n`;
      ant = null;
      return;
    }
    titulos.forEach(t => {
      const nt = pdfNorm(t), j = ls.findIndex((l, k) => k < 4 && (pdfNorm(l.txt) === nt || nt.startsWith(pdfNorm(l.txt)) && pdfNorm(l.txt).length > 3));
      if (j >= 0) pulaTitulo.add(j);
      out += '## ' + t.replace(/\s+/g, ' ') + '\n\n';
    });
    ant = null;
    // ilustrações entram no texto na altura em que aparecem na página
    const figs = (ls.figs || []).slice().sort((a, b) => b.topoY - a.topoY);
    const poeFig = () => { const g = figs.shift(); fechaPar(); out += `[[fig:${pi + 1}:${g.b.map(v => v.toFixed(4)).join(',')}]]\n\n`; ant = null; };
    ls.forEach((l, j) => {
      while (figs.length && figs[0].topoY > l.y + l.t * 0.5) poeFig();
      if (pulaTitulo.has(j)) return;
      const txt = l.txt;
      const grande = l.t >= corpo * 1.25 && txt.length >= 3 && txt.length < 90 && /[A-Za-zÀ-ÿ]{2}/.test(txt);
      const titulo = (grande || (PDF_CAP.test(txt) && txt.length < 70 && !/[.,;]$/.test(txt))) && !titulos.length;
      if (titulo) { fechaPar(); out += '## ' + txt.replace(/\*\*|_/g, '') + '\n\n'; ant = null; return; }
      if (ant) {
        const vao = ant.y - l.y;
        const recuo = l.x0 > margem + corpo * 0.9 && l.x0 - margem < largura * 0.3;
        const curta = ant.x1 - ant.x0 < largura * 0.82;
        const fimFrase = /[.!?:…"»”)\]]\**_?$/.test(ant.txt);
        const dialogo = /^[_*]*[—–-]\s?\S/.test(txt);
        if (vao > entre * 1.6 || (recuo && (fimFrase || curta)) || (curta && fimFrase) || (dialogo && fimFrase)) fechaPar();
      } else if (par && /[.!?…"»”]\**_?$/.test(par.trim()) && /^[_*]*[—–-]?\s?[A-ZÀ-Ý"“«]/.test(txt)) {
        // virou a página: só começa parágrafo novo se o anterior terminou e o novo começa como frase
        const recuo = l.x0 > margem + corpo * 0.9;
        if (recuo || /^[_*]*[—–-]/.test(txt)) fechaPar();
      }
      if (par && /[A-Za-zÀ-ÿ]-$/.test(par) && /^[a-zà-ÿ]/.test(txt)) par = par.slice(0, -1) + txt;   // pala- vra → palavra
      else par += (par ? ' ' : '') + txt;
      ant = l;
    });
    while (figs.length) poeFig();
  });
  fechaPar();
  const letras = out.replace(/\[\[fig:[^\]]*\]\]/g, '').replace(/[#*_\s]/g, '').length;
  return { texto: out.trim(), mapa, total: out.length, soImagem: letras < Math.max(200, N * 60) };
}

async function pdfCapa(doc) {
  try {
    const page = await doc.getPage(1);
    const v1 = page.getViewport({ scale: 1 });
    const v = page.getViewport({ scale: 360 / v1.width });
    const c = document.createElement('canvas'); c.width = Math.round(v.width); c.height = Math.round(v.height);
    const cx = c.getContext('2d'); cx.fillStyle = '#fff'; cx.fillRect(0, 0, c.width, c.height);
    await page.render({ canvasContext: cx, viewport: v }).promise;
    page.cleanup();
    return c.toDataURL('image/jpeg', 0.72);
  } catch (e) { return ''; }
}

/* ---------- tela de progresso da importação ---------- */
function pdfTela(html) {
  let f = document.getElementById('pdfimp');
  if (!f) { document.body.insertAdjacentHTML('beforeend', '<div id="pdfimp" class="av-f"><div class="av-b"></div></div>'); f = document.getElementById('pdfimp'); }
  f.querySelector('.av-b').innerHTML = html;
}
const pdfFechaTela = () => { const f = document.getElementById('pdfimp'); if (f) f.remove(); };
function pdfProgresso(t, x, pct) {
  pdfTela(`<div class="av-top"><div class="av-ic">📄</div><div class="av-tx"><b>${esc(t)}</b><span>${esc(x || '')}</span></div></div>
    <div class="mbar" style="margin-top:14px"><i style="width:${Math.max(3, Math.min(100, pct || 0))}%"></i></div>`);
}

// envia o PDF para o aparelho em partes (o servidor do celular aceita até ~30 MB por vez)
async function pdfGuarda(nome, bytes) {
  const PARTE = 8 * 1024 * 1024;
  for (let i = 0, n = 0; i < bytes.length || n === 0; i += PARTE, n++) {
    await (await api('/api/arquivo?id=' + nome + '&parte=' + n, { method: 'POST', headers: { 'Content-Type': 'application/octet-stream' }, body: bytes.subarray(i, i + PARTE), tempo: 120000 })).json();
  }
}

async function importarPdf(file) {
  if (!file) return;
  if (!IS_APP) { toast('Importar PDF só funciona dentro do aplicativo Páginas.'); return; }
  if (!/\.pdf$/i.test(file.name) && file.type !== 'application/pdf') { aviso({ ic: '📄', t: 'Esse arquivo não é um PDF', x: 'Escolha um arquivo terminado em .pdf.', nao: null }); return; }
  if (file.size > 400 * 1024 * 1024) { aviso({ ic: '📄', t: 'PDF grande demais', x: 'O limite é 400 MB.', nao: null }); return; }
  const nomeArq = file.name.replace(/\.pdf$/i, '');
  try {
    pdfProgresso('Abrindo o PDF…', nomeArq, 2);
    const bytes = new Uint8Array(await file.arrayBuffer());
    const cab = new TextDecoder('latin1').decode(bytes.subarray(0, 1024));
    if (!cab.includes('%PDF')) throw new Error('O arquivo está corrompido ou não é um PDF válido.');
    const doc = await pdfAbre(bytes.slice(), nomeArq);
    let titulo = '', autor = '';
    try { const m = await doc.getMetadata(); titulo = String((m.info && m.info.Title) || '').trim(); autor = String((m.info && m.info.Author) || '').trim(); } catch (e) {}
    if (/^(anonymous|unknown|desconhecido|an[ôo]nimo|user|usu[áa]rio|admin(istrador)?|owner|author|autor)$/i.test(autor)) autor = '';
    if (!titulo || /^(untitled|sem t[ií]tulo|microsoft word|documento?\d*)/i.test(titulo) || /\.(docx?|pdf|indd|qxd)$/i.test(titulo)) titulo = nomeArq.replace(/[_]+/g, ' ').trim();
    const N = doc.numPages;
    const ex = await pdfExtrai(doc, (p, n) => pdfProgresso('Moldando o livro ao Páginas…', `Lendo a página ${p} de ${n}`, 5 + p / n * 80));
    pdfProgresso('Guardando no aparelho…', 'Capa, texto e arquivo original', 88);
    const capa = await pdfCapa(doc);
    const pid = 'p' + Date.now().toString(36) + Math.random().toString(36).slice(2, 6);
    await pdfGuarda(pid + '.pdf', bytes);
    if (!ex.soImagem) await (await api('/api/book?gid=' + encodeURIComponent('pdf:' + pid), { method: 'POST', headers: { 'Content-Type': 'text/plain; charset=utf-8' }, body: ex.texto, tempo: 120000 })).json();
    doc.destroy();
    pdfFechaTela();
    // confere título e autor antes de entrar na estante
    const r = await aviso({ ic: '📚', t: 'Livro importado!', x: ex.soImagem
        ? `${N} páginas. Este PDF é escaneado (só imagem), então ele abre mostrando as páginas originais.`
        : `${N} páginas moldadas ao leitor do Páginas. Confira o título e o autor:`,
      ok: 'Pôr na estante', nao: null, campos: [{ rot: 'Título', valor: titulo, max: 160 }, { rot: 'Autor', valor: autor, max: 120 }] });
    const b = { id: 'f' + pid, gid: 'pdf:' + pid, title: (r && r[0].trim()) || titulo, author: (r && r[1].trim()) || autor, totalPages: 0, currentPage: 0, rp: 0,
      status: 'want', addedAt: new Date().toISOString(), finishedAt: null, rating: 0, note: '', lang: '', fonte: 'pdf', pdf: pid + '.pdf',
      pdfPags: N, pdfMapa: ex.mapa, pdfLen: ex.total, pdfVer: PDF_VER, soImagem: ex.soImagem || undefined };
    state.books.push(b);
    if (capa) { CV[b.gid] = capa; cvSave(); }
    shelfFilter = 'all'; view = 'shelf';
    commit();
    toast('“' + b.title + '” está na sua estante.');
  } catch (e) {
    pdfFechaTela();
    aviso({ ic: '⚠️', t: 'Não consegui importar o PDF', x: e.message, nao: null });
  }
}
function escolherPdf() {
  const i = document.createElement('input');
  i.type = 'file'; i.accept = 'application/pdf,.pdf';
  i.onchange = () => importarPdf(i.files && i.files[0]);
  i.click();
}
// arrastar e soltar um PDF em qualquer lugar da janela (computador)
(function () {
  let n = 0;
  const temPdf = e => e.dataTransfer && Array.from(e.dataTransfer.items || []).some(it => it.kind === 'file');
  addEventListener('dragenter', e => { if (!temPdf(e) || !$('#reader').hidden) return; n++; document.body.classList.add('soltar-pdf'); });
  addEventListener('dragleave', () => { if (--n <= 0) { n = 0; document.body.classList.remove('soltar-pdf'); } });
  addEventListener('dragover', e => { if (temPdf(e)) e.preventDefault(); });
  addEventListener('drop', e => {
    if (!temPdf(e)) return;
    e.preventDefault(); n = 0; document.body.classList.remove('soltar-pdf');
    const f = Array.from(e.dataTransfer.files || []).find(x => /\.pdf$/i.test(x.name) || x.type === 'application/pdf');
    if (f) importarPdf(f); else aviso({ ic: '📄', t: 'Solte um arquivo PDF', x: 'Só arquivos .pdf podem virar livro no Páginas.', nao: null });
  });
})();

/* ---------- estante: importar, editar título/autor e remover ---------- */
const _renderShelfPdf = renderShelf;
VIEWS.shelf = renderShelf = function () {
  const h = _renderShelfPdf();
  return h.replace('<button class="btn primary spacer" data-a="goAdd">+ Novo livro</button>',
    '<button class="btn spacer" data-g="pdfimporta" title="Adicionar um livro seu em PDF">📄 Importar PDF</button><button class="btn primary" data-a="goAdd">+ Novo livro</button>');
};
const _bookCardPdf = bookCard;
bookCard = function (b) {
  const h = _bookCardPdf(b);
  if (b.fonte !== 'pdf') return h;
  return h.replace(/<button class="btn sm danger" data-a="delbook"/, `<button class="btn sm" data-g="pdfedita" data-id="${b.id}">Editar</button><button class="btn sm danger" data-a="delbook"`)
    .replace('</h3>', ' <span class="tag fonte">PDF</span></h3>');
};
const _deleteBookPdf = deleteBook;
deleteBook = async function (id) {
  const b = state.books.find(x => x.id === id);
  const antes = state.books.length;
  await _deleteBookPdf(id);
  if (b && b.fonte === 'pdf' && state.books.length < antes) { try { await api('/api/arquivo?id=' + b.pdf + '&apagar=1', { method: 'POST' }); } catch (e) {} }
};

/* ---------- leitor: texto do PDF, páginas escaneadas e a visualização fiel ---------- */
const _textoDoLivroPdf = textoDoLivro;
textoDoLivro = async function (b, avisoFn) {
  if (b.fonte !== 'pdf') return _textoDoLivroPdf(b, avisoFn);
  // PDFs importados antes das imagens no texto são moldados de novo (uma vez) para ganhar as ilustrações
  const ja = (b.pdfVer || 1) >= PDF_VER ? await livroCache(b.gid) : '';
  if (ja) return ja;
  // o texto sumiu mas o PDF está aqui: molda de novo
  let bytes;
  try { bytes = new Uint8Array(await (await api('/api/arquivo?id=' + b.pdf, { tempo: 120000 })).arrayBuffer()); }
  catch (e) { throw new Error('Este PDF não está neste aparelho. PDFs não são sincronizados: importe o arquivo aqui também.'); }
  const doc = await pdfAbre(bytes, b.title);
  const ex = await pdfExtrai(doc, (p, n) => avisoFn && avisoFn(`Moldando o PDF ao Páginas… página ${p} de ${n}`));
  doc.destroy();
  b.pdfMapa = ex.mapa; b.pdfLen = ex.total; b.pdfVer = PDF_VER;
  if (ex.soImagem) { b.soImagem = true; return ''; }
  try { await api('/api/book?gid=' + encodeURIComponent(b.gid), { method: 'POST', headers: { 'Content-Type': 'text/plain; charset=utf-8' }, body: ex.texto }); } catch (e) {}
  return ex.texto;
};
async function pdfDoc(b) {
  if (PDFX.docs[b.pdf]) return PDFX.docs[b.pdf];
  const p = (async () => {
    const r = await api('/api/arquivo?id=' + b.pdf, { tempo: 120000 });
    return pdfAbre(new Uint8Array(await r.arrayBuffer()), b.title);
  })();
  PDFX.docs[b.pdf] = p;
  p.catch(() => { delete PDFX.docs[b.pdf]; });
  return p;
}
const _openReaderPdf = openReader;
openReader = async function (id) {
  const b = state.books.find(x => x.id === id);
  if (!b || b.fonte !== 'pdf' || !b.soImagem) return _openReaderPdf(id);
  // PDF escaneado: cada página do leitor é uma página original do PDF
  R = null;
  readerMsg(b, '<p>Abrindo o PDF…</p>');
  try {
    const doc = await pdfDoc(b);
    const pages = Array.from({ length: doc.numPages }, (_, i) => [{ t: '', h: false, pdf: i + 1 }]);
    b.totalPages = pages.length;
    const idx = Math.max(0, Math.min(pages.length - 1, b.rp != null ? b.rp : (b.currentPage || 0)));
    if (b.status === 'want') b.status = 'reading';
    b.rp = idx; b.currentPage = Math.min(b.status === 'finished' ? b.totalPages : idx, b.totalPages);
    b.lastRead = Date.now();
    R = { b, pages, idx, pagesAcc: 0, secs: 0, lastAct: Date.now(), lastFlush: Date.now(), wasMet: goalMet(todayStr()) };
    Store.save(state);
    renderPage();
  } catch (e) {
    readerMsg(b, `<p>${esc(e.message)}</p><p><button class="btn primary" data-x="rretry" data-id="${esc(id)}">Tentar de novo</button> <button class="btn" data-x="rclose">Voltar</button></p>`);
  }
};
const _pageBodyPdf = pageBody;
pageBody = function () {
  if (R && R.pages[R.idx] && R.pages[R.idx][0] && R.pages[R.idx][0].pdf) {
    const n = R.pages[R.idx][0].pdf;
    return `<div class="pdfpg" data-pg="${n}"><canvas></canvas></div>`;
  }
  return _pageBodyPdf().replace(/\*\*([^*<>\n]{1,300}?)\*\*/g, '<strong>$1</strong>')
    .replace(/<p>\s*\[\[fig:(\d+):([\d.,]+)\]\]\s*<\/p>/g, (m, n, box) => `<figure class="pdffig${box === '0,0,1,1' ? ' inteira' : ''}" data-pg="${n}" data-box="${box}"><canvas></canvas><figcaption>${box === '0,0,1,1' ? 'Página' : 'Ilustração · página'} ${n} do original</figcaption></figure>`);
};
// recorta a ilustração da página original do PDF, nítida
async function pdfDesenhaFig(el, b) {
  const n = Number(el.dataset.pg), [x0, t0, x1, t1] = el.dataset.box.split(',').map(Number);
  const doc = await pdfDoc(b), page = await doc.getPage(n);
  const v1 = page.getViewport({ scale: 1 });
  const bw = (x1 - x0) * v1.width, bh = (t1 - t0) * v1.height;
  const larg = Math.min(el.clientWidth || 600, Math.max(220, bw * 1.5));
  const dpr = Math.min(2, window.devicePixelRatio || 1);
  let esc1 = larg / bw * dpr;
  esc1 = Math.min(esc1, 4096 / v1.width, 4096 / v1.height);
  const v = page.getViewport({ scale: esc1 });
  const tmp = document.createElement('canvas'); tmp.width = Math.ceil(v.width); tmp.height = Math.ceil(v.height);
  const tx = tmp.getContext('2d'); tx.fillStyle = '#fff'; tx.fillRect(0, 0, tmp.width, tmp.height);
  await page.render({ canvasContext: tx, viewport: v }).promise;
  const c = el.querySelector('canvas'); if (!c) return;
  let sx = x0 * tmp.width, sy = t0 * tmp.height, sw = (x1 - x0) * tmp.width, sh = (t1 - t0) * tmp.height;
  if (x0 === 0 && t0 === 0 && x1 === 1 && t1 === 1) {
    // página inteira: corta as margens brancas para o desenho ocupar o espaço
    const d = tx.getImageData(0, 0, tmp.width, tmp.height).data, Wp = tmp.width, Hp = tmp.height, passo = 3;
    let a = Wp, b = Hp, c2 = -1, e2 = -1;
    for (let y = 0; y < Hp; y += passo) for (let x = 0; x < Wp; x += passo) {
      const k = (y * Wp + x) * 4;
      if (d[k] < 235 || d[k + 1] < 235 || d[k + 2] < 235) { if (x < a) a = x; if (x > c2) c2 = x; if (y < b) b = y; if (y > e2) e2 = y; }
    }
    if (c2 > a && e2 > b) {
      const m = Math.round(Math.min(Wp, Hp) * 0.02);
      sx = Math.max(0, a - m); sy = Math.max(0, b - m); sw = Math.min(Wp, c2 + m) - sx; sh = Math.min(Hp, e2 + m) - sy;
    }
  }
  c.width = Math.max(1, Math.round(sw)); c.height = Math.max(1, Math.round(sh));
  c.style.width = Math.round(sw / dpr) + 'px';
  c.getContext('2d').drawImage(tmp, sx, sy, sw, sh, 0, 0, c.width, c.height);
}
// desenha a página do PDF no tamanho da tela (nítida em telas de alta resolução)
async function pdfDesenha(cont, b, n) {
  const doc = await pdfDoc(b);
  const page = await doc.getPage(n);
  const larg = Math.max(200, cont.clientWidth || 600);
  const v1 = page.getViewport({ scale: 1 });
  const esc1 = larg / v1.width, dpr = Math.min(2, window.devicePixelRatio || 1);
  const v = page.getViewport({ scale: esc1 * dpr });
  const c = cont.querySelector('canvas');
  if (!c) return;
  if (c._task) { try { c._task.cancel(); } catch (e) {} }
  c.width = Math.round(v.width); c.height = Math.round(v.height);
  c.style.width = Math.round(v.width / dpr) + 'px'; c.style.height = Math.round(v.height / dpr) + 'px';
  const cx = c.getContext('2d'); cx.fillStyle = '#fff'; cx.fillRect(0, 0, c.width, c.height);
  c._task = page.render({ canvasContext: cx, viewport: v });
  try { await c._task.promise; } catch (e) {}
  c._task = null;
}
function pdfPinta() {
  if (!R || R.b.fonte !== 'pdf') return;
  document.querySelectorAll('#rbody .pdfpg').forEach(el => pdfDesenha(el, R.b, Number(el.dataset.pg)).catch(e => { el.innerHTML = `<p class="muted">${esc(e.message)}</p>`; }));
  document.querySelectorAll('#rbody .pdffig').forEach(el => pdfDesenhaFig(el, R.b).catch(() => el.remove()));
  pdfBotao();
}
// botão "Original" no topo do leitor para PDFs com texto
function pdfBotao() {
  if (!R || R.b.fonte !== 'pdf' || R.b.soImagem) return;
  const cab = document.querySelector('#reader .rhead');
  if (!cab || cab.querySelector('[data-g=pdforig]')) return;
  const bt = document.createElement('button');
  bt.className = 'btn sm'; bt.dataset.g = 'pdforig'; bt.title = 'Ver as páginas originais do PDF (mapas, ilustrações, tabelas)'; bt.textContent = '📄 Original';
  const ref = cab.querySelector('[data-x=hllist]');
  ref ? cab.insertBefore(bt, ref) : cab.appendChild(bt);
}
const _renderPagePdf = renderPage;
renderPage = function () { _renderPagePdf(); pdfPinta(); capsBotao(); };

/* capítulos: lista os títulos do livro (do sumário do PDF ou detectados no texto) e pula para eles */
function capsDoLivro() {
  if (!R) return [];
  if (R._caps && R._capsN === R.pages.length) return R._caps;
  const out = [];
  R.pages.forEach((pg, i) => pg.forEach(x => { if (x.h && x.t.trim() && out.length < 400) out.push({ t: x.t.replace(/\*\*|_/g, '').trim(), i }); }));
  R._caps = out; R._capsN = R.pages.length;
  return out;
}
function capsBotao() {
  const cab = document.querySelector('#reader .rhead');
  if (!cab || cab.querySelector('[data-g=rcaps]') || capsDoLivro().length < 2) return;
  const bt = document.createElement('button');
  bt.className = 'btn sm'; bt.dataset.g = 'rcaps'; bt.title = 'Capítulos'; bt.textContent = '☰';
  const ref = cab.querySelector('[data-x=rfont]');
  ref ? cab.insertBefore(bt, ref) : cab.appendChild(bt);
}
function capsAbre() {
  const caps = capsDoLivro(); if (!caps.length) return;
  let atual = 0; caps.forEach((c, k) => { if (c.i <= R.idx) atual = k; });
  document.body.insertAdjacentHTML('beforeend', `<div id="rcapsf" class="av-f"><div class="av-b caps-b"><div class="qz-top"><span class="qz-tag">Capítulos</span><button class="qz-x" data-g="rcapsx" aria-label="Fechar">✕</button></div>
    <div class="caps-l">${caps.map((c, k) => `<button class="caps-i ${k === atual ? 'on' : ''}" data-g="rcapvai" data-v="${c.i}"><span>${esc(c.t)}</span><small>pág. ${c.i + 1}</small></button>`).join('')}</div></div></div>`);
  const on = document.querySelector('#rcapsf .caps-i.on'); if (on) on.scrollIntoView({ block: 'center' });
  document.getElementById('rcapsf').addEventListener('click', e => { if (e.target.id === 'rcapsf') e.target.remove(); });
}
const _repaintPagePdf = repaintPage;
repaintPage = function () { _repaintPagePdf(); pdfPinta(); };
let pdfRedim = 0;
addEventListener('resize', () => { clearTimeout(pdfRedim); pdfRedim = setTimeout(() => { if (R && R.b.fonte === 'pdf') { pdfPinta(); if (PDFV.aberto) pdfvDesenha(); } }, 250); });

/* visualização fiel: as páginas do PDF como no original, na mesma posição do texto */
const PDFV = { aberto: false, pg: 1 };
function pdfTextoParaPagina() {
  const b = R.b, T = b.pdfLen || 1, mapa = b.pdfMapa || [];
  let ac = 0, tot = 0;
  R.pages.forEach((pg, i) => { const n = pg.reduce((a, x) => a + x.t.length + 2, 0); tot += n; if (i < R.idx) ac += n; });
  const alvo = tot ? ac / tot * T : 0;
  let p = 1;
  for (let i = 0; i < mapa.length; i++) if (mapa[i] <= alvo + 1) p = i + 1;
  return p;
}
function pdfPaginaParaTexto(p) {
  const b = R.b, T = b.pdfLen || 1, mapa = b.pdfMapa || [];
  const alvo = (mapa[p - 1] || 0) / T;
  let ac = 0, tot = 0; const cum = [];
  R.pages.forEach(pg => { cum.push(tot); tot += pg.reduce((a, x) => a + x.t.length + 2, 0); });
  let idx = 0;
  for (let i = 0; i < cum.length; i++) if (cum[i] / (tot || 1) <= alvo + 1e-9) idx = i;
  return idx;
}
function pdfvAbre() {
  if (!R) return;
  PDFV.aberto = true; PDFV.pg = Math.min(R.b.pdfPags || 1, pdfTextoParaPagina());
  document.querySelector('#reader').insertAdjacentHTML('beforeend', `<div id="pdfv" class="pdfv">
    <div class="pdfv-top"><button class="btn sm" data-g="pdfvfecha">← Voltar ao texto</button><span class="pdfv-n"></span>
      <span><button class="btn sm" data-g="pdfvant">←</button> <button class="btn sm" data-g="pdfvprox">→</button></span></div>
    <div class="pdfv-corpo"><div class="pdfpg"><canvas></canvas></div></div></div>`);
  pdfvDesenha();
}
function pdfvDesenha() {
  const v = document.getElementById('pdfv'); if (!v || !R) return;
  v.querySelector('.pdfv-n').textContent = `Página ${PDFV.pg} de ${R.b.pdfPags}`;
  v.querySelector('.pdfv-corpo').scrollTop = 0;
  pdfDesenha(v.querySelector('.pdfpg'), R.b, PDFV.pg).catch(e => { v.querySelector('.pdfpg').innerHTML = `<p class="muted">${esc(e.message)}</p>`; });
}
function pdfvVai(d) { PDFV.pg = Math.max(1, Math.min(R.b.pdfPags || 1, PDFV.pg + d)); pdfvDesenha(); if (R) R.lastAct = Date.now(); }
function pdfvFecha() {
  const v = document.getElementById('pdfv'); if (v) v.remove();
  if (!PDFV.aberto) return;
  PDFV.aberto = false;
  if (R) goPage(pdfPaginaParaTexto(PDFV.pg));
}
// no modo original, as setas do teclado viram as páginas do PDF
document.addEventListener('keydown', e => {
  if (!PDFV.aberto || !document.getElementById('pdfv')) return;
  if (e.key === 'ArrowRight' || e.key === 'PageDown') { e.preventDefault(); e.stopImmediatePropagation(); pdfvVai(1); }
  else if (e.key === 'ArrowLeft' || e.key === 'PageUp') { e.preventDefault(); e.stopImmediatePropagation(); pdfvVai(-1); }
  else if (e.key === 'Escape') { e.preventDefault(); e.stopImmediatePropagation(); pdfvFecha(); }
}, true);
const _closeReaderPdf = closeReader;
closeReader = function () { const v = document.getElementById('pdfv'); if (v) v.remove(); const cf = document.getElementById('rcapsf'); if (cf) cf.remove(); PDFV.aberto = false; return _closeReaderPdf.apply(this, arguments); };

document.addEventListener('click', e => {
  const el = e.target.closest('[data-g]'); if (!el) return;
  const g = el.dataset.g, id = el.dataset.id;
  if (g === 'pdfimporta') escolherPdf();
  else if (g === 'rcaps') capsAbre();
  else if (g === 'rcapsx') { const f = document.getElementById('rcapsf'); if (f) f.remove(); }
  else if (g === 'rcapvai') { const f = document.getElementById('rcapsf'); if (f) f.remove(); goPage(Number(el.dataset.v)); }
  else if (g === 'pdforig') pdfvAbre();
  else if (g === 'pdfvfecha') pdfvFecha();
  else if (g === 'pdfvant') pdfvVai(-1);
  else if (g === 'pdfvprox') pdfvVai(1);
  else if (g === 'pdfedita') {
    const b = state.books.find(x => x.id === id); if (!b) return;
    aviso({ ic: '✏️', t: 'Editar livro', ok: 'Salvar', campos: [{ rot: 'Título', valor: b.title, max: 160 }, { rot: 'Autor', valor: b.author || '', max: 120 }] }).then(r => {
      if (!r) return;
      b.title = r[0].trim() || b.title; b.author = r[1].trim();
      commit(); toast('Livro atualizado.');
    });
  }
});
</script>
<script>
/* ============ Leitura: tela cheia, virar página, Aa, tempo restante, marcadores, busca e vocabulário ============ */

/* ---------- preferências de leitura (painel Aa) ---------- */
const RFONTES = { lora: ['Lora', "'Lora',Georgia,serif"], georgia: ['Georgia', "Georgia,'Times New Roman',serif"], nunito: ['Nunito', "'Nunito',system-ui,sans-serif"], atkinson: ['Atkinson', "'Atkinson Hyperlegible','Segoe UI',system-ui,sans-serif"] };
const RTEMAS = [['light', 'Claro', '#ffffff', '#222'], ['sepia', 'Sépia', '#f4ecd8', '#3b3226'], ['dark', 'Escuro', '#121212', '#d6d0c4'], ['noite', 'Noite', '#1c1610', '#c8b597']];
const rp2 = () => Object.assign({ fonte: 'lora', lh: 1.8, marg: 1, alin: 'left', larg: 680, anim: matchMedia('(prefers-reduced-motion: reduce)').matches ? 'nenhuma' : 'virar' }, rprefs());
function rAplicaPrefs() {
  const p = rp2(), st = document.documentElement.style;
  st.setProperty('--r-fonte', (RFONTES[p.fonte] || RFONTES.lora)[1]);
  st.setProperty('--r-lh', p.lh);
  st.setProperty('--r-marg', [0.6, 1, 2.2, 3.6][p.marg] + 'rem');
  st.setProperty('--r-alin', p.alin);
  st.setProperty('--r-larg', p.larg + 'px');
  document.documentElement.dataset.virada = p.anim;
}
function rMuda(k, v) {
  state.prefs = Object.assign({}, state.prefs, { [k]: v });
  Store.save(state); rAplicaPrefs();
  if (k === 'size' || k === 'theme') { if (R) renderPage(); }
  if (document.getElementById('raa')) aaAbre(true);
}
function aaAbre(manter) {
  const ja = document.getElementById('raa');
  if (ja && !manter) { ja.remove(); return; }
  const p = rp2();
  const seg = (k, ops) => `<div class="aa-seg">${ops.map(([v, t, extra]) => `<button class="${String(p[k]) === String(v) ? 'on' : ''}" data-g="aamuda" data-k="${k}" data-v="${v}" ${extra || ''}>${t}</button>`).join('')}</div>`;
  const html = `<div class="aa-l"><span>Tema</span><div class="aa-temas">${RTEMAS.map(([v, t, bg, fg]) => `<button class="${p.theme === v ? 'on' : ''}" data-g="aamuda" data-k="theme" data-v="${v}" style="background:${bg};color:${fg}">${t}</button>`).join('')}</div></div>
    <div class="aa-l"><span>Tamanho</span><div class="aa-tam"><button data-g="aatam" data-v="-1" aria-label="Diminuir letra">A−</button><b>${p.size}</b><button data-g="aatam" data-v="1" aria-label="Aumentar letra">A+</button></div></div>
    <div class="aa-l"><span>Fonte</span>${seg('fonte', Object.entries(RFONTES).map(([k, [n, f]]) => [k, n, `style="font-family:${f.replace(/"/g, "'")}"`]))}</div>
    <div class="aa-l"><span>Espaço entre linhas</span>${seg('lh', [[1.5, 'Junto'], [1.8, 'Normal'], [2.15, 'Solto']])}</div>
    <div class="aa-l"><span>Margens</span>${seg('marg', [[0, 'Mínimas'], [1, 'Normais'], [2, 'Largas'], [3, 'Extra']])}</div>
    <div class="aa-l"><span>Largura da coluna</span>${seg('larg', [[560, 'Estreita'], [680, 'Média'], [860, 'Larga']])}</div>
    <div class="aa-l"><span>Alinhamento</span>${seg('alin', [['left', 'À esquerda'], ['justify', 'Justificado']])}</div>
    <div class="aa-l"><span>Virar a página</span>${seg('anim', [['virar', '📖 Folhear'], ['deslizar', 'Deslizar'], ['nenhuma', 'Sem animação']])}</div>`;
  if (ja) { ja.querySelector('.aa-c').innerHTML = html; return; }
  document.body.insertAdjacentHTML('beforeend', `<div id="raa" class="rpainel"><div class="qz-top"><span class="qz-tag">Aa · Aparência da leitura</span><button class="qz-x" data-g="aafecha" aria-label="Fechar">✕</button></div><div class="aa-c">${html}</div></div>`);
}

/* ---------- tela cheia real (janela inteira no computador, modo imersivo no celular) ---------- */
const TC = { on: false };
const tcAndroid = () => APP.plat === 'android' && window.PaginasAndroid && typeof PaginasAndroid.telaCheia === 'function';
async function telaCheia(liga) {
  if (liga === undefined) liga = !TC.on;
  if (tcAndroid()) { PaginasAndroid.telaCheia(!!liga); TC.on = !!liga; tcAplica(); return; }
  try {
    if (liga && !document.fullscreenElement) await document.documentElement.requestFullscreen({ navigationUI: 'hide' });
    else if (!liga && document.fullscreenElement) await document.exitFullscreen();
  } catch (e) { toast('A tela cheia não está disponível aqui.'); }
}
function tcAplica() {
  document.documentElement.classList.toggle('tela-cheia', TC.on);
  const b = document.querySelector('[data-g=rtela]');
  if (b) { b.textContent = TC.on ? '🗗' : '⛶'; b.title = TC.on ? 'Sair da tela cheia (F11 ou Esc)' : 'Tela cheia (F11)'; }
  // na tela cheia, a leitura começa limpa: só o texto (um toque no meio ou mexer o mouse mostra os controles)
  const r = document.getElementById('reader');
  if (TC.on && r && !r.hidden) setTimeout(() => { if (TC.on && !document.getElementById('raa')) r.classList.add('calmo'); }, 900);
}
document.addEventListener('fullscreenchange', () => { TC.on = !!document.fullscreenElement; tcAplica(); });
document.addEventListener('keydown', e => {
  if (e.key === 'F11') { e.preventDefault(); telaCheia(); }
});
const _voltarTC = window.paginasVoltar;
window.paginasVoltar = function () {
  for (const id of ['raa', 'rsom', 'rbuscaf', 'rcapsf']) { const f = document.getElementById(id); if (f) { f.remove(); return true; } }
  if (_voltarTC && _voltarTC()) return true;
  if (TC.on && tcAndroid() && (!R || $('#reader').hidden)) { telaCheia(false); return true; }
  return false;
};

/* ---------- toques no celular: bordas viram a página, o meio mostra ou esconde os controles ---------- */
let rToqueIni = null;
document.addEventListener('pointerdown', e => { if (e.pointerType !== 'mouse') rToqueIni = { x: e.clientX, y: e.clientY, t: Date.now() }; }, true);
document.addEventListener('click', e => {
  if (!R || $('#reader').hidden || !rToqueIni) return;
  const ini = rToqueIni; rToqueIni = null;
  const rb = e.target.closest && e.target.closest('#rbody');
  if (!rb || e.target.closest('a,button,input,textarea,.hl,figure,canvas,mark.rbusca,#pdfv')) return;
  if (Math.hypot(e.clientX - ini.x, e.clientY - ini.y) > 12 || Date.now() - ini.t > 600) return;   // arrastou ou segurou
  if (String(getSelection()).trim() || document.getElementById('rtool')) return;                      // está selecionando texto
  const x = e.clientX / innerWidth, r = document.getElementById('reader');
  if (x < 0.22) { if (R.idx > 0) goPage(R.idx - 1); }
  else if (x > 0.78) { if (R.idx < R.pages.length - 1) goPage(R.idx + 1); }
  else r.classList.toggle('calmo');
});

/* ---------- animação de virar a página ---------- */
const _goPageVira = goPage;
goPage = function (n) {
  if (!R) return;
  const de = R.idx, rb = document.getElementById('rbody'), art = rb && rb.querySelector('article');
  const foto = art ? art.outerHTML : '', top = rb ? rb.scrollTop : 0;
  _goPageVira(n);
  if (!R || R.idx === de || !foto) return;
  rMarcaCont(de, R.idx);
  const modo = rp2().anim;
  if (modo === 'virar') virar(foto, R.idx > de, top);
};
function virar(foto, frente, top) {
  const rb = document.getElementById('rbody'), r = document.getElementById('reader');
  if (!rb || !r) return;
  r.querySelectorAll('.virada').forEach(v => v.remove());
  const d = document.createElement('div');
  d.className = 'virada ' + (frente ? 'frente' : 'tras');
  d.style.top = rb.offsetTop + 'px'; d.style.height = rb.clientHeight + 'px';
  // indo para a frente, a folha atual vira para a esquerda; voltando, a anterior volta por cima
  d.innerHTML = `<div class="folha"><div class="rbody" style="overflow:hidden"><div style="transform:translateY(${-(frente ? top : 0)}px)">${frente ? foto : rb.querySelector('article').outerHTML}</div></div><i class="sombra"></i></div>`;
  r.appendChild(d);
  d.addEventListener('animationend', () => d.remove(), { once: true });
  setTimeout(() => d.remove(), 1200);
}

/* ---------- velocidade de leitura e tempo restante ---------- */
const VEL = () => (state.vel = state.vel || { c: 0, s: 0 });
let rPagIni = { i: -1, t: 0 };
function rMarcaCont(de, para) {
  // conta a página que a pessoa leu de verdade (nem rápido demais, nem parada demais)
  if (para === de + 1 && rPagIni.i === de) {
    const s = (Date.now() - rPagIni.t) / 1000;
    const c = (R.pages[de] || []).reduce((a, x) => a + x.t.length, 0);
    if (s > 4 && s < 900 && c > 200 && c / s < 80) { const v = VEL(); v.c += c; v.s += s; if (v.s > 36000) { v.c *= 0.5; v.s *= 0.5; } }
  }
  rPagIni = { i: para, t: Date.now() };
}
function charsPorMin() { const v = VEL(); return v.s > 120 ? Math.max(300, Math.min(4000, v.c / v.s * 60)) : 1000; }
function fmtTempo(min) {
  min = Math.max(1, Math.round(min));
  if (min < 60) return min + ' min';
  const h = Math.floor(min / 60), m = min % 60;
  return h + ' h' + (m ? ' ' + m + ' min' : '');
}
function rTempos() {
  if (!R || !R.pages.length || R.pages[0][0] && R.pages[0][0].pdf) return '';
  const tam = pg => pg.reduce((a, x) => a + x.t.length, 0);
  let livro = 0, cap = 0, achouCap = false;
  for (let i = R.idx; i < R.pages.length; i++) {
    const n = tam(R.pages[i]); livro += n;
    if (!achouCap) { if (i > R.idx && R.pages[i].some(x => x.h)) achouCap = true; else cap += n; }
  }
  const cpm = charsPorMin();
  const caps = typeof capsDoLivro === 'function' ? capsDoLivro() : [];
  return (caps.length >= 2 && achouCap ? `⏱ ${fmtTempo(cap / cpm)} no capítulo · ` : '⏱ ') + `${fmtTempo(livro / cpm)} no livro`;
}

/* ---------- marcadores ---------- */
const marcas = () => (R.b.marcas = R.b.marcas || []);
function marcaAlterna() {
  const m = marcas(), i = m.indexOf(R.idx);
  if (i >= 0) m.splice(i, 1); else { m.push(R.idx); m.sort((a, b) => a - b); }
  Store.save(state); rCabecalho();
  toast(i >= 0 ? 'Marcador removido.' : '🔖 Página marcada.');
}

/* ---------- painel ☰: capítulos, marcadores e vocabulário ---------- */
let rPainelAba = 'caps';
function rPainel(aba) {
  if (aba) rPainelAba = aba;
  document.querySelectorAll('#rcapsf').forEach(f => f.remove());
  const caps = typeof capsDoLivro === 'function' ? capsDoLivro() : [];
  const m = marcas(), voc = (state.vocab || []).filter(v => v.livro === R.b.id);
  if (rPainelAba === 'caps' && !caps.length) rPainelAba = m.length ? 'marcas' : 'voc';
  let atual = 0; caps.forEach((c, k) => { if (c.i <= R.idx) atual = k; });
  const prim = i => { const pg = R.pages[i] || []; const x = pg.find(p => p.t && !p.h && !/^\[\[fig:/.test(p.t)) || pg[0]; return x ? x.t.replace(/[*_]/g, '').slice(0, 90) : ''; };
  const corpo = rPainelAba === 'caps'
    ? caps.map((c, k) => `<button class="caps-i ${k === atual ? 'on' : ''}" data-g="rcapvai" data-v="${c.i}"><span>${esc(c.t)}</span><small>pág. ${c.i + 1}</small></button>`).join('')
    : rPainelAba === 'marcas'
      ? (m.length ? m.map(i => `<button class="caps-i ${i === R.idx ? 'on' : ''}" data-g="rcapvai" data-v="${i}"><span>🔖 ${esc(prim(i))}…</span><small>pág. ${i + 1}</small></button>`).join('') : '<p class="muted small" style="padding:.6rem">Nenhum marcador ainda. Toque em 🔖 no topo para marcar a página.</p>')
      : vocLista(voc, true);
  document.body.insertAdjacentHTML('beforeend', `<div id="rcapsf" class="av-f"><div class="av-b caps-b"><div class="qz-top"><span class="qz-tag">${esc(R.b.title)}</span><button class="qz-x" data-g="rcapsx" aria-label="Fechar">✕</button></div>
    <div class="caps-abas">${caps.length ? `<button class="${rPainelAba === 'caps' ? 'on' : ''}" data-g="rpaba" data-v="caps">Capítulos</button>` : ''}<button class="${rPainelAba === 'marcas' ? 'on' : ''}" data-g="rpaba" data-v="marcas">Marcadores (${m.length})</button><button class="${rPainelAba === 'voc' ? 'on' : ''}" data-g="rpaba" data-v="voc">Vocabulário (${voc.length})</button></div>
    <div class="caps-l">${corpo}</div></div></div>`);
  const on = document.querySelector('#rcapsf .caps-i.on'); if (on) on.scrollIntoView({ block: 'center' });
  document.getElementById('rcapsf').addEventListener('click', e => { if (e.target.id === 'rcapsf') e.target.remove(); });
}
capsAbre = () => rPainel('caps');

/* ---------- busca dentro do livro ---------- */
const semAcento = s => String(s).toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, '');
function buscaAbre() {
  document.querySelectorAll('#rbuscaf').forEach(f => f.remove());
  document.body.insertAdjacentHTML('beforeend', `<div id="rbuscaf" class="av-f"><div class="av-b caps-b"><div class="qz-top"><span class="qz-tag">Buscar no livro</span><button class="qz-x" data-g="rbuscax" aria-label="Fechar">✕</button></div>
    <input id="rbuscai" class="rbusca-in" placeholder="Palavra ou trecho…" value="${esc(R.busca || '')}" autocomplete="off"><div class="caps-l" id="rbuscar"></div></div></div>`);
  const i = document.getElementById('rbuscai'); i.focus(); i.select();
  let t = 0; i.addEventListener('input', () => { clearTimeout(t); t = setTimeout(() => buscaFaz(i.value), 250); });
  i.addEventListener('keydown', e => { if (e.key === 'Enter') { const b = document.querySelector('#rbuscar .caps-i'); if (b) b.click(); } e.stopPropagation(); });
  document.getElementById('rbuscaf').addEventListener('click', e => { if (e.target.id === 'rbuscaf') e.target.remove(); });
  if (R.busca) buscaFaz(R.busca);
}
function buscaFaz(q) {
  R.busca = q;
  const out = document.getElementById('rbuscar'); if (!out) return;
  const nq = semAcento(q.trim());
  if (nq.length < 2) { out.innerHTML = '<p class="muted small" style="padding:.6rem">Digite pelo menos 2 letras.</p>'; return; }
  const res = [];
  for (let i = 0; i < R.pages.length && res.length < 300; i++) for (const x of R.pages[i]) {
    if (!x.t || /^\[\[fig:/.test(x.t)) continue;
    const limpo = x.t.replace(/\*\*|_/g, ''), n = semAcento(limpo);
    let k = n.indexOf(nq);
    while (k >= 0 && res.length < 300) {
      const a = Math.max(0, k - 45), b = Math.min(limpo.length, k + nq.length + 60);
      res.push({ i, html: (a ? '…' : '') + esc(limpo.slice(a, k)) + '<mark>' + esc(limpo.slice(k, k + nq.length)) + '</mark>' + esc(limpo.slice(k + nq.length, b)) + (b < limpo.length ? '…' : '') });
      k = n.indexOf(nq, k + nq.length);
    }
  }
  out.innerHTML = res.length ? `<p class="muted small" style="padding:.2rem .6rem">${res.length >= 300 ? 'Mais de 300' : res.length} resultado${res.length === 1 ? '' : 's'}</p>` +
    res.map(r => `<button class="caps-i" data-g="rbuscavai" data-v="${r.i}"><span>${r.html}</span><small>pág. ${r.i + 1}</small></button>`).join('')
    : '<p class="muted small" style="padding:.6rem">Nada encontrado neste livro.</p>';
}
// destaca o termo buscado na página
function buscaDestaca() {
  if (!R || !R.busca || !R.buscaAtiva) return;
  const art = document.querySelector('#rbody article'); if (!art) return;
  const nq = semAcento(R.busca.trim()); if (nq.length < 2) return;
  const w = document.createTreeWalker(art, NodeFilter.SHOW_TEXT), nos = [];
  while (w.nextNode()) nos.push(w.currentNode);
  let primeiro = null;
  nos.forEach(no => {
    const t = no.nodeValue, n = semAcento(t); let k = n.indexOf(nq);
    if (k < 0) return;
    const fr = document.createDocumentFragment(); let ult = 0;
    while (k >= 0) {
      fr.appendChild(document.createTextNode(t.slice(ult, k)));
      const mk = document.createElement('mark'); mk.className = 'rbusca'; mk.textContent = t.slice(k, k + nq.length); fr.appendChild(mk);
      if (!primeiro) primeiro = mk;
      ult = k + nq.length; k = n.indexOf(nq, ult);
    }
    fr.appendChild(document.createTextNode(t.slice(ult)));
    no.parentNode.replaceChild(fr, no);
  });
  if (primeiro) primeiro.scrollIntoView({ block: 'center' });
}

/* ---------- vocabulário (as palavras que você procurou no Significado) ---------- */
function vocLista(lista, doLivro) {
  if (!lista.length) return `<p class="muted small" style="padding:.6rem">${doLivro ? 'Quando você usar ✨ Significado em uma palavra deste livro, ela entra aqui para revisar depois.' : 'Nada ainda.'}</p>`;
  return `<div class="voc-rev"><button class="btn sm primary" data-g="vocrev"${doLivro ? ` data-v="${R.b.id}"` : ''}>🧠 Revisar ${lista.length > 1 ? 'estas ' + lista.length + ' palavras' : 'esta palavra'}</button></div>` +
    lista.slice().reverse().map(v => `<div class="voc-i"><b>${esc(v.palavra)}</b>${v.ok >= 2 ? ' <span class="tag">aprendida</span>' : ''}<p>${esc(v.sig)}</p>${v.ctx ? `<small class="muted">“${esc(v.ctx)}”</small>` : ''}</div>`).join('');
}
const _explainVoc = explain;
explain = async function (o) {
  await _explainVoc(o);
  try {
    const p = HS.panel;
    if (!p || p.status !== 'done' || !R) return;
    const palavra = String(o.text || '').replace(/[“”"«».,;:!?()]/g, '').trim();
    if (!palavra || palavra.split(/\s+/).length > 3 || palavra.length > 40) return;
    if (ehNome(palavra) && (palavra.includes(' ') || new RegExp('[\\p{Ll},;] ' + palavra.replace(/[.*+?^${}()|[\]\\]/g, '\\$&') + '\\b', 'u').test(String(o.ctx || '')))) return;   // nome de personagem não é vocabulário
    state.vocab = state.vocab || [];
    const ja = state.vocab.find(v => v.livro === R.b.id && semAcento(v.palavra) === semAcento(palavra));
    const frase = String(o.ctx || '').split(/(?<=[.!?…])\s+/).find(f => semAcento(f).includes(semAcento(palavra))) || '';
    const sig = String(p.ans).replace(/\*\*/g, '').replace(/\s+/g, ' ').trim().slice(0, 320);
    if (ja) { ja.sig = sig; } else state.vocab.push({ id: uid(), palavra, sig, ctx: frase.slice(0, 220), livro: R.b.id, titulo: R.b.title, em: Date.now(), ok: 0 });
    if (state.vocab.length > 2000) state.vocab = state.vocab.slice(-2000);
    Store.save(state);
  } catch (e) {}
};
// revisão em cartões: mostra a palavra e a frase do livro; toque para ver o significado
const VR = { fila: [], i: 0, certas: 0 };
function vocRevisa(livro) {
  const todas = (state.vocab || []).filter(v => !livro || v.livro === livro);
  if (!todas.length) return;
  const fila = todas.filter(v => (v.ok || 0) < 2).concat(todas.filter(v => (v.ok || 0) >= 2));
  VR.fila = qzEmbaralha(fila.slice(0, 20)); VR.i = 0; VR.certas = 0;
  document.querySelectorAll('#rcapsf').forEach(f => f.remove());
  vocCartao(false);
}
function vocCartao(virado) {
  const v = VR.fila[VR.i];
  qzAbre(v ? `<div class="qz-top"><span class="qz-tag">Vocabulário · ${VR.i + 1} de ${VR.fila.length}</span><button class="qz-x" data-q="fecha" aria-label="Fechar">✕</button></div>
    <div class="voc-card ${virado ? 'virado' : ''}" data-g="vocvira"><b>${esc(v.palavra)}</b>${v.ctx ? `<small class="muted">“${esc(v.ctx)}”</small>` : ''}<small class="muted">${esc(v.titulo || '')}</small>
      ${virado ? `<p>${esc(v.sig)}</p>` : '<span class="voc-toca">Toque para ver o significado</span>'}</div>
    ${virado ? '<div class="av-bts"><button class="btn" data-g="vocnao">Ainda não sei</button><button class="btn primary" data-g="vocsei">Eu sabia!</button></div>' : ''}`
    : `<div class="qz-ic">🧠</div><h2>Revisão concluída</h2><div class="qz-placar ok"><b>${VR.certas} de ${VR.fila.length}</b><span>palavras que você já sabia</span></div><div class="av-bts"><button class="btn primary" data-q="fecha">Fechar</button></div>`);
}

/* ---------- topo do leitor no estilo Kindle ---------- */
function rCabecalho() {
  if (!R) return;
  const cab = document.querySelector('#reader .rhead'); if (!cab) return;
  cab.querySelectorAll('[data-x=rfont],[data-x=rtheme]').forEach(b => b.remove());
  const add = (g, txt, tit, antes) => {
    let b = cab.querySelector(`[data-g=${g}]`);
    if (!b) { b = document.createElement('button'); b.className = 'btn sm'; b.dataset.g = g; const ref = antes && cab.querySelector(antes); ref ? cab.insertBefore(b, ref) : cab.appendChild(b); }
    b.textContent = txt; b.title = tit; return b;
  };
  const caps = cab.querySelector('[data-g=rcaps]'); if (caps) caps.title = 'Capítulos, marcadores e vocabulário';
  else add('rcaps', '☰', 'Capítulos, marcadores e vocabulário', '[data-x=hllist]');
  const ehImg = R.pages[0] && R.pages[0][0] && R.pages[0][0].pdf;
  if (!ehImg) add('rbusca', '🔍', 'Buscar no livro', '[data-x=hllist]');
  const mk = add('rmarca', marcas().includes(R.idx) ? '🔖' : '🏷️', marcas().includes(R.idx) ? 'Remover marcador desta página' : 'Marcar esta página', '[data-x=hllist]');
  mk.classList.toggle('on', marcas().includes(R.idx));
  add('raa', 'Aa', 'Aparência da leitura: tema, fonte, espaçamento, margens', '[data-x=hllist]');
  add('rtela', TC.on ? '🗗' : '⛶', TC.on ? 'Sair da tela cheia (F11 ou Esc)' : 'Tela cheia (F11)');
  // marca de página (fitinha no canto) e tempo restante
  const art = document.querySelector('#rbody article'); if (art) art.classList.toggle('marcada', marcas().includes(R.idx));
  const info = document.querySelector('#reader .rinfo');
  if (info && !info.querySelector('.rtempo')) { const t = rTempos(); if (t) info.insertAdjacentHTML('beforeend', `<span class="rtempo">${t}</span>`); }
}
const _renderPageK = renderPage;
renderPage = function () {
  _renderPageK(); rCabecalho(); buscaDestaca();
  if (R && rPagIni.i !== R.idx) rPagIni = { i: R.idx, t: Date.now() };
};

document.addEventListener('click', e => {
  const el = e.target.closest('[data-g]'); if (!el) return;
  const g = el.dataset.g;
  if (g === 'raa') aaAbre();
  else if (g === 'aafecha') { const f = document.getElementById('raa'); if (f) f.remove(); }
  else if (g === 'aamuda') { const k = el.dataset.k, v = el.dataset.v; rMuda(k, /^(lh|marg|larg)$/.test(k) ? Number(v) : v); }
  else if (g === 'aatam') { const pr = rprefs(); rMuda('size', Math.max(14, Math.min(34, pr.size + Number(el.dataset.v) * 2))); }
  else if (g === 'rtela') telaCheia();
  else if (g === 'rmarca') marcaAlterna();
  else if (g === 'rbusca') buscaAbre();
  else if (g === 'rbuscax') { const f = document.getElementById('rbuscaf'); if (f) f.remove(); R.buscaAtiva = false; repaintPage(); }
  else if (g === 'rbuscavai') { const f = document.getElementById('rbuscaf'); if (f) f.remove(); R.buscaAtiva = true; const n = Number(el.dataset.v); if (n === R.idx) { repaintPage(); buscaDestaca(); } else goPage(n); }
  else if (g === 'rpaba') rPainel(el.dataset.v);
  else if (g === 'vocrev') vocRevisa(el.dataset.v || '');
  else if (g === 'vocvira') vocCartao(true);
  else if (g === 'vocsei' || g === 'vocnao') {
    const v = VR.fila[VR.i];
    if (v) { const real = (state.vocab || []).find(x => x.id === v.id); if (real) real.ok = g === 'vocsei' ? (real.ok || 0) + 1 : 0; if (g === 'vocsei') VR.certas++; Store.save(state); }
    VR.i++; vocCartao(false);
  }
});
// clicar fora do painel Aa fecha
document.addEventListener('pointerdown', e => { const f = document.getElementById('raa'); if (f && !f.contains(e.target) && !e.target.closest('[data-g=raa]')) f.remove(); });
const _closeReaderK = closeReader;
closeReader = function () { ['raa', 'rbuscaf'].forEach(id => { const f = document.getElementById(id); if (f) f.remove(); }); if (R) R.buscaAtiva = false; return _closeReaderK.apply(this, arguments); };
const _repaintPageK = repaintPage;
repaintPage = function () { _repaintPageK(); buscaDestaca(); const art = document.querySelector('#rbody article'); if (art && R) art.classList.toggle('marcada', marcas().includes(R.idx)); };
rAplicaPrefs();
</script>
<script>
/* ============ Sons para ler: ambientes e música relaxante gerados no próprio app (sem internet) ============ */
const SOM_AMB = [['chuva', '🌧️', 'Chuva'], ['mar', '🌊', 'Mar'], ['lareira', '🔥', 'Lareira'], ['floresta', '🌲', 'Floresta'], ['marrom', '🟤', 'Ruído marrom']];
const SOM_MUS = [['piano', '🎹', 'Piano calmo'], ['atmosfera', '🌌', 'Atmosfera'], ['arquivo', '📁', 'Sua música']];
const SOM = { ctx: null, master: null, camadas: { amb: null, mus: null }, buffers: {}, tocando: false, timer: 0, fimTimer: 0, carregando: '' };
const somPrefs = () => (state.prefs.som = Object.assign({ amb: 'chuva', mus: '', vAmb: 0.7, vMus: 0.5, vol: 0.8, arq: null }, state.prefs.som || {}));
const SR = 32000;

/* ---- matéria-prima: ruídos ---- */
function ruido(oc, tipo, seg) {
  const n = Math.floor(seg * oc.sampleRate), b = oc.createBuffer(2, n, oc.sampleRate);
  for (let ch = 0; ch < 2; ch++) {
    const d = b.getChannelData(ch);
    let b0 = 0, b1 = 0, b2 = 0, b3 = 0, b4 = 0, b5 = 0, b6 = 0, ult = 0;
    for (let i = 0; i < n; i++) {
      const w = Math.random() * 2 - 1;
      if (tipo === 'branco') d[i] = w * 0.5;
      else if (tipo === 'rosa') {   // filtro de Paul Kellet
        b0 = 0.99886 * b0 + w * 0.0555179; b1 = 0.99332 * b1 + w * 0.0750759; b2 = 0.969 * b2 + w * 0.153852;
        b3 = 0.8665 * b3 + w * 0.3104856; b4 = 0.55 * b4 + w * 0.5329522; b5 = -0.7616 * b5 - w * 0.016898;
        d[i] = (b0 + b1 + b2 + b3 + b4 + b5 + b6 + w * 0.5362) * 0.11; b6 = w * 0.115926;
      } else { ult = (ult + 0.02 * w) / 1.02; d[i] = ult * 3.5; }   // marrom
    }
  }
  return b;
}
function fonte(oc, buf, destino, ganho, inicio) {
  const s = oc.createBufferSource(); s.buffer = buf;
  const g = oc.createGain(); g.gain.value = ganho == null ? 1 : ganho;
  s.connect(g); g.connect(destino); s.start(inicio || 0);
  return { s, g };
}
function filtro(oc, tipo, freq, q) { const f = oc.createBiquadFilter(); f.type = tipo; f.frequency.value = freq; if (q) f.Q.value = q; return f; }
// eco de sala leve (rede de atrasos com realimentação): soa como reverb e é muito mais rápido de calcular que convolução
function reverb(oc, seg) {
  const ent = oc.createGain(), sai = oc.createGain(), fb = Math.min(0.86, 0.55 + seg * 0.09);
  [0.0297, 0.0371, 0.0411, 0.0437, 0.0533, 0.0617].forEach((t, i) => {
    const d = oc.createDelay(0.2), g = oc.createGain(), lp = filtro(oc, 'lowpass', 3800 - i * 300), p = oc.createStereoPanner();
    d.delayTime.value = t; g.gain.value = fb; p.pan.value = i % 2 ? 0.6 : -0.6;
    ent.connect(d); d.connect(lp); lp.connect(g); g.connect(d); lp.connect(p); p.connect(sai);
  });
  sai.gain.value = 0.22;
  return { connect: x => sai.connect(x), entrada: ent, sai };
}
const ligaReverb = (de, rv) => de.connect(rv.entrada);
const rnd = (a, b) => a + Math.random() * (b - a);

/* ---- cada ambiente é composto uma vez e depois toca em loop, sem emenda ---- */
const COMPOSICOES = {
  chuva(oc, T) {
    const saida = oc.destination;
    const chiado = filtro(oc, 'highpass', 600); const corte = filtro(oc, 'lowpass', 7500);
    chiado.connect(corte); corte.connect(saida);
    fonte(oc, ruido(oc, 'rosa', T), chiado, 0.55);
    const fundo = filtro(oc, 'lowpass', 350); fundo.connect(saida);
    fonte(oc, ruido(oc, 'marrom', T), fundo, 0.5);
    // gotas batendo: cada uma é um "plic" curtinho (tom que cai rápido), escrito direto no som
    const sr = oc.sampleRate, n = Math.floor(T * sr), gotas = oc.createBuffer(2, n, sr), L = gotas.getChannelData(0), Rr = gotas.getChannelData(1);
    for (let t = 0; t < T; t += rnd(0.008, 0.05)) {
      const i0 = Math.floor(t * sr), f = rnd(1800, 6000), dur = Math.floor(rnd(0.006, 0.022) * sr), v = rnd(0.04, 0.2), pan = rnd(-0.9, 0.9);
      const gl = v * (1 - pan) / 2, gr = v * (1 + pan) / 2, w = 2 * Math.PI * f / sr;
      for (let k = 0; k < dur && i0 + k < n; k++) {
        const env = Math.exp(-6 * k / dur), x = (Math.sin(w * k * (1 - 0.3 * k / dur)) * 0.7 + (Math.random() * 2 - 1) * 0.3) * env;
        L[i0 + k] += x * gl; Rr[i0 + k] += x * gr;
      }
    }
    const fg = filtro(oc, 'highpass', 1200); fg.connect(saida); fonte(oc, gotas, fg, 1);
  },
  mar(oc, T) {
    const saida = oc.destination, marrom = ruido(oc, 'marrom', T), rosa = ruido(oc, 'rosa', T);
    [-0.5, 0.5].forEach((pan, k) => {
      const lp = filtro(oc, 'lowpass', 300), g = oc.createGain(), p = oc.createStereoPanner();
      p.pan.value = pan; lp.connect(g); g.connect(p); p.connect(saida);
      fonte(oc, marrom, lp, 0.9);
      const espuma = filtro(oc, 'highpass', 1500), ge = oc.createGain(); espuma.connect(ge); ge.connect(p);
      fonte(oc, rosa, espuma, 0.35);
      // ondas: sobem, quebram e recuam
      let t = k * rnd(1.5, 3);
      g.gain.setValueAtTime(0.15, 0); ge.gain.setValueAtTime(0, 0); lp.frequency.setValueAtTime(300, 0);
      while (t < T) {
        const sobe = rnd(2.5, 4), desce = rnd(4, 6.5);
        g.gain.setTargetAtTime(rnd(0.7, 1), t, sobe / 3); lp.frequency.setTargetAtTime(rnd(1100, 1800), t, sobe / 3);
        ge.gain.setTargetAtTime(rnd(0.25, 0.5), t + sobe * 0.8, 0.3);
        g.gain.setTargetAtTime(0.14, t + sobe, desce / 3); lp.frequency.setTargetAtTime(280, t + sobe, desce / 3); ge.gain.setTargetAtTime(0, t + sobe + 0.4, desce / 4);
        t += sobe + desce + rnd(0, 1.5);
      }
    });
  },
  lareira(oc, T) {
    const saida = oc.destination;
    const ronco = filtro(oc, 'lowpass', 220); ronco.connect(saida); fonte(oc, ruido(oc, 'marrom', T), ronco, 0.6);
    const chama = filtro(oc, 'bandpass', 900, 0.6), gc = oc.createGain(); chama.connect(gc); gc.connect(saida); fonte(oc, ruido(oc, 'rosa', T), chama, 0.12);
    for (let t = 0; t < T; t += 1.5) gc.gain.setTargetAtTime(rnd(0.5, 1.2), t, 0.6);
    const estalo = ruido(oc, 'branco', 0.05);
    for (let t = 0; t < T; t += rnd(0.03, 0.4)) {   // estalos da madeira
      const forte = Math.random() < 0.08;
      const f = filtro(oc, 'highpass', forte ? rnd(600, 1200) : rnd(1800, 4500)), p = oc.createStereoPanner(), g = oc.createGain();
      p.pan.value = rnd(-0.6, 0.6); f.connect(p); p.connect(g); g.connect(saida);
      const v = forte ? rnd(0.35, 0.6) : rnd(0.04, 0.2), dur = forte ? rnd(0.02, 0.05) : rnd(0.004, 0.015);
      g.gain.setValueAtTime(0, t); g.gain.linearRampToValueAtTime(v, t + 0.001); g.gain.exponentialRampToValueAtTime(0.001, t + dur);
      const s = oc.createBufferSource(); s.buffer = estalo; s.connect(f); s.start(t);
    }
  },
  floresta(oc, T) {
    const saida = oc.destination;
    const vento = filtro(oc, 'bandpass', 450, 0.7), gv = oc.createGain(); vento.connect(gv); gv.connect(saida); fonte(oc, ruido(oc, 'marrom', T), vento, 1.2);
    for (let t = 0; t < T; t += rnd(3, 6)) { gv.gain.setTargetAtTime(rnd(0.15, 0.55), t, 1.5); vento.frequency.setTargetAtTime(rnd(300, 700), t, 2); }
    const folhas = filtro(oc, 'highpass', 2500), gf = oc.createGain(); folhas.connect(gf); gf.connect(saida); fonte(oc, ruido(oc, 'rosa', T), folhas, 0.05);
    for (let t = 0; t < T; t += rnd(2, 4)) gf.gain.setTargetAtTime(rnd(0.3, 1.2), t, 0.8);
    const eco = reverb(oc, 1.8), ge = oc.createGain(); ge.gain.value = 0.6; eco.connect(ge); ge.connect(saida);
    const cantos = [
      [[2800, 3900], [3900, 3000]], [[4200, 4600], [4600, 4100], [4100, 4700]], [[2200, 2600]], [[3500, 2600], [3300, 2500]]
    ];
    for (let t = rnd(0.5, 2); t < T - 2; t += rnd(1.5, 5)) {   // passarinhos
      const canto = cantos[Math.floor(Math.random() * cantos.length)], reps = 1 + Math.floor(Math.random() * 4), pan = rnd(-0.8, 0.8), vol = rnd(0.03, 0.09);
      let u = t;
      for (let r = 0; r < reps; r++) for (const [a, b] of canto) {
        const o = oc.createOscillator(), g = oc.createGain(), p = oc.createStereoPanner(), d = rnd(0.06, 0.14);
        o.type = 'sine'; o.frequency.setValueAtTime(a, u); o.frequency.exponentialRampToValueAtTime(b, u + d);
        g.gain.setValueAtTime(0, u); g.gain.linearRampToValueAtTime(vol, u + 0.01); g.gain.exponentialRampToValueAtTime(0.0005, u + d);
        p.pan.value = pan; o.connect(g); g.connect(p); p.connect(saida); ligaReverb(p, eco);
        o.start(u); o.stop(u + d + 0.02); u += d + rnd(0.02, 0.08);
      }
    }
  },
  marrom(oc, T) { const f = filtro(oc, 'lowpass', 700); f.connect(oc.destination); fonte(oc, ruido(oc, 'marrom', T), f, 0.75); },
  piano(oc, T) {
    const saida = oc.destination, sala = reverb(oc, 3.2), molhado = oc.createGain(), seco = oc.createGain(), suave = filtro(oc, 'lowpass', 3200);
    molhado.gain.value = 1; seco.gain.value = 0.7;
    suave.connect(seco); ligaReverb(suave, sala); sala.connect(molhado); seco.connect(saida); molhado.connect(saida);
    const timbre = oc.createPeriodicWave(new Float32Array([0, 1, 0.45, 0.22, 0.12, 0.05, 0.03]), new Float32Array(7));
    const escala = [0, 2, 4, 7, 9];   // pentatônica: nada desafina, tudo combina
    const nota = (grau, oit) => 261.63 * Math.pow(2, oit - 4 + (escala[((grau % 5) + 5) % 5] + 12 * Math.floor(grau / 5)) / 12);
    const toca = (f, t, v, dur) => {
      [1, 1.0015].forEach((det, k) => {
        const o = oc.createOscillator(), g = oc.createGain(), p = oc.createStereoPanner();
        o.setPeriodicWave(timbre); o.frequency.value = f * det; p.pan.value = Math.max(-0.7, Math.min(0.7, (Math.log2(f / 261) * 0.5) + (k ? 0.1 : -0.1)));
        g.gain.setValueAtTime(0, t); g.gain.linearRampToValueAtTime(v * 0.5, t + 0.008); g.gain.exponentialRampToValueAtTime(v * 0.18, t + 0.6); g.gain.exponentialRampToValueAtTime(0.0003, t + dur);
        o.connect(g); g.connect(p); p.connect(suave); o.start(t); o.stop(t + dur + 0.05);
      });
    };
    const graves = [0, 5, 3, 4];   // baixo andando devagar
    for (let t = 0, i = 0; t < T; t += 8, i++) toca(nota(graves[i % graves.length], 3) / 2, t + 0.05, 0.18, 7.5);
    let g = 7;
    for (let t = rnd(0.5, 1.5); t < T - 4; t += rnd(0.8, 2.6)) {
      g = Math.max(3, Math.min(14, g + Math.round(rnd(-2.4, 2.4))));
      toca(nota(g, 4), t, rnd(0.11, 0.2), rnd(3, 5.5));
      if (Math.random() < 0.25) toca(nota(g - 2, 4), t + rnd(0.02, 0.12), rnd(0.07, 0.12), 4.5);
    }
  },
  atmosfera(oc, T) {
    const saida = oc.destination, sala = reverb(oc, 4), molhado = oc.createGain(); molhado.gain.value = 1.2; sala.connect(molhado); molhado.connect(saida);
    const lp = filtro(oc, 'lowpass', 900, 0.4); lp.connect(saida); ligaReverb(lp, sala);
    for (let t = 0; t < T; t += 4) lp.frequency.setTargetAtTime(rnd(600, 1300), t, 2);
    const acordes = [[57, 60, 64, 67], [53, 57, 60, 64], [48, 55, 60, 64], [55, 59, 62, 67]];   // Am7, Fmaj7, C, G
    const hz = m => 440 * Math.pow(2, (m - 69) / 12);
    const dur = T / 4;
    acordes.forEach((ac, i) => {
      const t0 = i * dur;
      ac.forEach(m => [-6, 6].forEach(cents => {
        const o = oc.createOscillator(), g = oc.createGain();
        o.type = 'sawtooth'; o.frequency.value = hz(m); o.detune.value = cents;
        g.gain.setValueAtTime(0, Math.max(0, t0 - 2)); g.gain.linearRampToValueAtTime(0.022, t0 + 2.5); g.gain.setValueAtTime(0.022, t0 + dur - 1); g.gain.linearRampToValueAtTime(0, t0 + dur + 2.5);
        o.connect(g); g.connect(lp); o.start(Math.max(0, t0 - 2)); o.stop(Math.min(T + 3, t0 + dur + 3));
      }));
    });
    // o primeiro acorde volta no fim, para o loop emendar
    acordes[0].forEach(m => { const o = oc.createOscillator(), g = oc.createGain(); o.type = 'sawtooth'; o.frequency.value = hz(m); g.gain.setValueAtTime(0, T - 2); g.gain.linearRampToValueAtTime(0.022, T + 2.5); o.connect(g); g.connect(lp); o.start(T - 2); o.stop(T + 3); });
  }
};
const DURACAO = { chuva: 20, mar: 36, lareira: 24, floresta: 40, marrom: 12, piano: 72, atmosfera: 40 };
async function somCompoe(tipo) {
  if (SOM.buffers[tipo]) return SOM.buffers[tipo];
  const T = DURACAO[tipo], F = 2.5;   // F segundos a mais para o loop sem emenda
  const oc = new OfflineAudioContext(2, Math.ceil((T + F) * SR), SR);
  COMPOSICOES[tipo](oc, T + F);
  const r = await oc.startRendering();
  const n = Math.floor(T * SR), nf = Math.floor(F * SR);
  const out = new AudioBuffer({ length: n, numberOfChannels: 2, sampleRate: SR });
  let pico = 0;
  for (let ch = 0; ch < 2; ch++) {
    const src = r.getChannelData(ch), d = out.getChannelData(ch);
    d.set(src.subarray(0, n));
    for (let i = 0; i < nf; i++) { const a = i / nf; d[i] = src[i] * a + src[n + i] * (1 - a); }   // o fim se mistura no começo
  }
  // volume parecido entre todos os sons (pela energia média), sem passar do limite
  let soma = 0, cont = 0;
  for (let ch = 0; ch < 2; ch++) { const d = out.getChannelData(ch); for (let i = 0; i < n; i += 5) { soma += d[i] * d[i]; cont++; pico = Math.max(pico, Math.abs(d[i])); } }
  const rms = Math.sqrt(soma / Math.max(1, cont)), alvo = ['piano', 'atmosfera'].includes(tipo) ? 0.06 : 0.1;
  const k = Math.min(rms ? alvo / rms : 1, pico ? 0.92 / pico : 1);
  for (let ch = 0; ch < 2; ch++) { const d = out.getChannelData(ch); for (let i = 0; i < n; i++) d[i] *= k; }
  // guarda só o que está em uso (economiza memória no celular)
  const usados = new Set([somPrefs().amb, somPrefs().mus, tipo]);
  Object.keys(SOM.buffers).forEach(k => { if (!usados.has(k)) delete SOM.buffers[k]; });
  SOM.buffers[tipo] = out;
  return out;
}

/* ---- tocar, misturar e trocar com transição suave ---- */
function somCtx() {
  if (!SOM.ctx) {
    SOM.ctx = new (window.AudioContext || window.webkitAudioContext)();
    SOM.master = SOM.ctx.createGain(); SOM.master.gain.value = 0;
    const comp = SOM.ctx.createDynamicsCompressor(); comp.threshold.value = -12; comp.ratio.value = 3;
    SOM.master.connect(comp); comp.connect(SOM.ctx.destination);
  }
  return SOM.ctx;
}
function somVolMaster(rapido) { if (SOM.master) SOM.master.gain.setTargetAtTime(SOM.tocando ? somPrefs().vol : 0, SOM.ctx.currentTime, rapido ? 0.05 : 0.6); }
function somPara(c, seg) {
  if (!c) return;
  const t = SOM.ctx.currentTime;
  c.g.gain.cancelScheduledValues(t); c.g.gain.setValueAtTime(c.g.gain.value, t); c.g.gain.linearRampToValueAtTime(0, t + seg);
  setTimeout(() => { try { c.s && c.s.stop(); } catch (e) {} try { c.el && c.el.pause(); } catch (e) {} try { c.g.disconnect(); } catch (e) {} }, seg * 1000 + 100);
}
async function somCamada(qual) {
  const p = somPrefs(), tipo = qual === 'amb' ? p.amb : p.mus, vol = qual === 'amb' ? p.vAmb : p.vMus;
  const velha = SOM.camadas[qual]; SOM.camadas[qual] = null;
  somPara(velha, 2);
  if (!tipo || !SOM.tocando) { somMini(); return; }
  const ctx = somCtx(), g = ctx.createGain(); g.gain.value = 0; g.connect(SOM.master);
  const c = { tipo, g };
  SOM.camadas[qual] = c;
  try {
    if (tipo === 'arquivo') {
      if (!p.arq) throw new Error('Escolha um arquivo de música primeiro.');
      SOM.carregando = 'Abrindo sua música…'; somPainel(true);
      if (!SOM.urlArq || SOM.urlArqId !== p.arq.id) {
        const r = await api('/api/arquivo?id=' + p.arq.id, { tempo: 120000 });
        if (SOM.urlArq) URL.revokeObjectURL(SOM.urlArq);
        SOM.urlArq = URL.createObjectURL(await r.blob()); SOM.urlArqId = p.arq.id;
      }
      const el = new Audio(SOM.urlArq); el.loop = true;
      ctx.createMediaElementSource(el).connect(g);
      c.el = el; await el.play();
    } else {
      SOM.carregando = 'Preparando ' + ([...SOM_AMB, ...SOM_MUS].find(x => x[0] === tipo) || ['', '', 'o som'])[2].toLowerCase() + '…'; somPainel(true);
      const buf = await somCompoe(tipo);
      if (SOM.camadas[qual] !== c) return;   // trocou enquanto preparava
      const s = ctx.createBufferSource(); s.buffer = buf; s.loop = true; s.connect(g); s.start(); c.s = s;
    }
    g.gain.linearRampToValueAtTime(vol, ctx.currentTime + 2.5);
  } catch (e) {
    SOM.camadas[qual] = null; toast(e.message || 'Não consegui tocar esse som.');
  }
  SOM.carregando = ''; somPainel(true); somMini();
}
async function somToca() {
  const ctx = somCtx();
  if (ctx.state === 'suspended') await ctx.resume();
  SOM.tocando = true; somVolMaster();
  await Promise.all([somCamada('amb'), somCamada('mus')]);
}
function somPausa() {
  SOM.tocando = false; somVolMaster();
  clearTimeout(SOM.timer); SOM.fimTimer = 0;
  ['amb', 'mus'].forEach(q => { somPara(SOM.camadas[q], 1.2); SOM.camadas[q] = null; });
  setTimeout(() => { if (!SOM.tocando && SOM.ctx) SOM.ctx.suspend(); }, 1500);
  somPainel(true); somMini();
}
// desligar sozinho depois de um tempo (abaixando o volume devagar no último minuto)
function somTimer(min) {
  clearTimeout(SOM.timer); SOM.fimTimer = 0;
  somPrefs().timer = min; Store.save(state);
  if (min && SOM.tocando) {
    SOM.fimTimer = Date.now() + min * 60000;
    SOM.timer = setTimeout(() => {
      if (!SOM.tocando) return;
      SOM.master.gain.setTargetAtTime(0, SOM.ctx.currentTime, 15);
      SOM.timer = setTimeout(somPausa, 55000);
    }, Math.max(0, min * 60000 - 60000));
  }
  somPainel(true);
}
async function somArquivo(file) {
  if (!file) return;
  if (!/^audio\//.test(file.type) && !/\.(mp3|ogg|oga|m4a|aac|wav|opus|flac|webm)$/i.test(file.name)) { toast('Escolha um arquivo de áudio (mp3, m4a, ogg, wav…).'); return; }
  if (file.size > 300 * 1024 * 1024) { toast('Arquivo grande demais (máximo 300 MB).'); return; }
  const ext = (file.name.match(/\.(mp3|ogg|oga|m4a|aac|wav|opus|flac|webm)$/i) || [, 'mp3'])[1].toLowerCase();
  const p = somPrefs(), id = 'som_' + Date.now().toString(36) + '.' + ext;
  try {
    SOM.carregando = 'Guardando sua música…'; somPainel(true);
    await pdfGuarda(id, new Uint8Array(await file.arrayBuffer()));
    if (p.arq) api('/api/arquivo?id=' + p.arq.id + '&apagar=1', { method: 'POST' }).catch(() => {});
    p.arq = { id, nome: file.name.replace(/\.[^.]+$/, '') }; p.mus = 'arquivo'; Store.save(state);
    SOM.carregando = '';
    if (SOM.tocando) somCamada('mus'); else somToca();
  } catch (e) { SOM.carregando = ''; somPainel(true); toast('Não consegui guardar a música: ' + e.message); }
}

/* ---- player discreto ---- */
function somPainel(soAtualiza) {
  let f = document.getElementById('rsom');
  if (soAtualiza && !f) return;
  if (!soAtualiza && f) { f.remove(); return; }
  const p = somPrefs();
  const chips = (lista, campo) => `<div class="som-chips">${lista.map(([k, ic, n]) => `<button class="${p[campo] === k ? 'on' : ''}" data-g="somesc" data-k="${campo}" data-v="${k}"><span>${ic}</span>${n}</button>`).join('')}<button class="${!p[campo] ? 'on' : ''}" data-g="somesc" data-k="${campo}" data-v=""><span>🔇</span>Nenhum</button></div>`;
  const resta = SOM.fimTimer ? Math.max(0, Math.ceil((SOM.fimTimer - Date.now()) / 60000)) : 0;
  const html = `<div class="qz-top"><span class="qz-tag">🎧 Sons para ler</span><span><button class="qz-x" data-g="somfecha" title="Minimizar" aria-label="Minimizar">—</button></span></div>
    <div class="som-play"><button class="som-bt ${SOM.tocando ? 'on' : ''}" data-g="somplay" aria-label="${SOM.tocando ? 'Pausar' : 'Tocar'}">${SOM.tocando ? '❚❚' : '▶'}</button>
      <div><b>${SOM.tocando ? [p.amb && (SOM_AMB.find(x => x[0] === p.amb) || [])[2], p.mus && (p.mus === 'arquivo' ? (p.arq ? p.arq.nome : 'Sua música') : (SOM_MUS.find(x => x[0] === p.mus) || [])[2])].filter(Boolean).join(' + ') || 'Silêncio' : 'Pausado'}</b>
      <small class="muted">${SOM.carregando ? '<span class="qz-spin pequeno"></span> ' + esc(SOM.carregando) : 'Continua tocando enquanto você vira as páginas.'}</small></div></div>
    <label class="som-vol">🔊 Volume<input type="range" min="0" max="1" step="0.01" value="${p.vol}" data-som="vol" aria-label="Volume geral"></label>
    <div class="aa-l"><span>Ambiente</span>${chips(SOM_AMB, 'amb')}<label class="som-vol">Mais baixo<input type="range" min="0" max="1" step="0.01" value="${p.vAmb}" data-som="vAmb" aria-label="Volume do ambiente">Mais alto</label></div>
    <div class="aa-l"><span>Música</span>${chips(SOM_MUS, 'mus')}<label class="som-vol">Mais baixo<input type="range" min="0" max="1" step="0.01" value="${p.vMus}" data-som="vMus" aria-label="Volume da música">Mais alto</label>
      <button class="btn sm" data-g="somarq">📁 ${p.arq ? 'Trocar: ' + esc(p.arq.nome) : 'Escolher uma música sua'}</button></div>
    <div class="aa-l"><span>Desligar sozinho ${resta ? `<b class="som-resta">· faltam ${resta} min</b>` : ''}</span><div class="aa-seg">${[[0, 'Não'], [15, '15 min'], [30, '30 min'], [45, '45 min'], [60, '1 h']].map(([m, t]) => `<button class="${(p.timer || 0) === m ? 'on' : ''}" data-g="somtimer" data-v="${m}">${t}</button>`).join('')}</div></div>`;
  if (f) { f.innerHTML = html; return; }
  document.body.insertAdjacentHTML('beforeend', `<div id="rsom" class="rpainel som-p">${html}</div>`);
}
// mini player: aparece em qualquer tela enquanto o som toca
function somMini() {
  let m = document.getElementById('sommini');
  if (!SOM.tocando) { if (m) m.remove(); return; }
  if (!m) { document.body.insertAdjacentHTML('beforeend', '<div id="sommini" class="som-mini"></div>'); m = document.getElementById('sommini'); }
  const p = somPrefs();
  const ic = [p.amb && (SOM_AMB.find(x => x[0] === p.amb) || [])[1], p.mus && (SOM_MUS.find(x => x[0] === p.mus) || [])[1]].filter(Boolean).join('');
  m.innerHTML = `<button data-g="sompainel" title="Sons para ler">${ic || '🎧'} <span class="som-ondas"><i></i><i></i><i></i></span></button><button data-g="somplay" title="Pausar">❚❚</button>`;
}
setInterval(() => { if (SOM.fimTimer && document.getElementById('rsom')) somPainel(true); }, 30000);

document.addEventListener('click', e => {
  const el = e.target.closest('[data-g]'); if (!el) return;
  const g = el.dataset.g;
  if (g === 'sompainel' || g === 'rsom') somPainel();
  else if (g === 'somfecha') { const f = document.getElementById('rsom'); if (f) f.remove(); }
  else if (g === 'somplay') { SOM.tocando ? somPausa() : somToca().then(() => { if (somPrefs().timer) somTimer(somPrefs().timer); }); somPainel(true); }
  else if (g === 'somesc') {
    const k = el.dataset.k, v = el.dataset.v, p = somPrefs();
    if (v === 'arquivo' && !p.arq) { somEscolheArq(); return; }
    p[k] = v; Store.save(state);
    if (SOM.tocando) somCamada(k === 'amb' ? 'amb' : 'mus'); else somToca();
    somPainel(true);
  }
  else if (g === 'somarq') somEscolheArq();
  else if (g === 'somtimer') somTimer(Number(el.dataset.v));
});
function somEscolheArq() {
  const i = document.createElement('input'); i.type = 'file'; i.accept = 'audio/*,.mp3,.m4a,.ogg,.wav,.opus,.flac';
  i.onchange = () => somArquivo(i.files && i.files[0]); i.click();
}
document.addEventListener('input', e => {
  const k = e.target.dataset && e.target.dataset.som; if (!k) return;
  const p = somPrefs(), v = Number(e.target.value); p[k] = v;
  if (SOM.ctx) {
    if (k === 'vol') somVolMaster(true);
    const c = SOM.camadas[k === 'vAmb' ? 'amb' : k === 'vMus' ? 'mus' : ''];
    if (c) c.g.gain.setTargetAtTime(v, SOM.ctx.currentTime, 0.05);
  }
  clearTimeout(SOM.salva); SOM.salva = setTimeout(() => Store.save(state), 600);
});
// fechar o painel clicando fora (o som continua)
document.addEventListener('pointerdown', e => { const f = document.getElementById('rsom'); if (f && !f.contains(e.target) && !e.target.closest('[data-g=rsom],[data-g=sompainel]')) f.remove(); });
// botão 🎧 no topo do leitor
const _renderPageSom = renderPage;
renderPage = function () {
  _renderPageSom();
  const cab = document.querySelector('#reader .rhead');
  if (cab && !cab.querySelector('[data-g=rsom]')) {
    const b = document.createElement('button'); b.className = 'btn sm'; b.dataset.g = 'rsom'; b.title = 'Sons para ler: chuva, mar, lareira, piano…'; b.textContent = '🎧';
    const ref = cab.querySelector('[data-g=raa]'); ref ? cab.insertBefore(b, ref) : cab.appendChild(b);
  }
  const b = cab && cab.querySelector('[data-g=rsom]'); if (b) b.classList.toggle('on', SOM.tocando);
};
</script>
<!--PDFJS-->
<script type="application/json" id="reflexoes">[{"t": "Pense numa opinião forte que você tem. Em que fatos ela se apoia, e quais desses fatos você já conferiu de verdade?", "a": ""}, {"t": "Qual foi a última vez que você mudou de ideia sobre algo importante? O que te convenceu?", "a": ""}, {"t": "Lembre de um personagem de quem você não gosta. Que motivos ele teria para agir como age, do ponto de vista dele?", "a": ""}, {"t": "Se alguém defendesse o oposto do que você pensa sobre um assunto, qual seria o melhor argumento dessa pessoa?", "a": ""}, {"t": "Uma notícia que te deixou indignado(a) esta semana: você leu a fonte original ou só o título?", "a": ""}, {"t": "O que você sabe hoje que, há cinco anos, acharia impossível de entender?", "a": ""}, {"t": "Qual pergunta você evita fazer a si mesmo(a)? Por quê?", "a": ""}, {"t": "Que livro mudou a forma como você vê alguma coisa? O que exatamente mudou?", "a": ""}, {"t": "Diferencie: o que você acredita porque pensou, e o que acredita porque sempre ouviu dizer?", "a": ""}, {"t": "Se você pudesse fazer uma única pergunta a um autor que já morreu, quem seria e o que perguntaria?", "a": ""}, {"t": "Que hábito pequeno, repetido por um ano, mudaria mais a sua vida?", "a": ""}, {"t": "Quando foi a última vez que você disse “não sei” sem medo? Saber que não sabe também é saber.", "a": ""}, {"t": "Uma história é contada de um ponto de vista. Como seria a última coisa que você leu contada por outro personagem?", "a": ""}, {"t": "O que torna um argumento convincente para você: a lógica, a emoção ou quem está falando?", "a": ""}, {"t": "Qual é a diferença entre ter informação e ter conhecimento?", "a": ""}, {"t": "Que ideia você já defendeu e hoje acha errada? O que isso ensina sobre as ideias que você defende agora?", "a": ""}, {"t": "Ler é conversar com alguém que não está aqui. Com quem você conversou hoje?", "a": ""}, {"t": "O que você faria diferente se ninguém nunca soubesse o que você fez?", "a": ""}, {"t": "Pense numa decisão recente. Você escolheu, ou só seguiu o que era mais fácil?", "a": ""}, {"t": "Que palavra você usa sempre sem saber exatamente o que ela significa? Que tal descobrir hoje?", "a": ""}, {"t": "Um bom leitor desconfia até do livro de que gosta. Qual trecho do seu livro atual você questionaria?", "a": ""}, {"t": "Se o mundo inteiro lesse um único livro, qual você escolheria? E qual seria o risco disso?", "a": ""}, {"t": "O que é mais difícil: aprender algo novo ou desaprender algo antigo?", "a": ""}, {"t": "Quando você discorda de alguém, você tenta entender ou tenta vencer?", "a": ""}, {"t": "Que assunto você acha chato? Será que é o assunto, ou o jeito como te apresentaram?", "a": ""}, {"t": "Escreva mentalmente uma frase sobre o seu dia que mereceria estar num livro.", "a": ""}, {"t": "Qual é a sua maior certeza? O que precisaria acontecer para você duvidar dela?", "a": ""}, {"t": "Liberdade é poder fazer qualquer coisa, ou poder escolher o que vale a pena fazer?", "a": ""}, {"t": "Uma pessoa pode ser boa e fazer algo errado? Pense num exemplo de um livro.", "a": ""}, {"t": "O que a sua leitura de hoje tem a ver com a sua vida? Toda história fala de alguém, mesmo que não pareça.", "a": ""}, {"t": "Se você explicasse o que está lendo para uma criança de dez anos, o que diria?", "a": ""}, {"t": "O que é justiça para você? E para o personagem do livro que está lendo?", "a": ""}, {"t": "Que voz falta na história que você está lendo? Quem não tem chance de falar?", "a": ""}, {"t": "Você lê para fugir do mundo ou para entendê-lo melhor? Os dois valem.", "a": ""}, {"t": "Que pergunta este dia deixou sem resposta?", "a": ""}, {"t": "Ser curioso é admitir que existe muito que não se sabe. O que você quer descobrir esta semana?", "a": ""}, {"t": "A primeira impressão sobre alguém costuma estar certa? Lembre de um personagem que te enganou.", "a": ""}, {"t": "Se você pudesse viver dentro de um livro por um dia, qual seria e o que faria?", "a": ""}, {"t": "Qual é a diferença entre uma opinião e um fato? Encontre um exemplo no que você leu hoje.", "a": ""}, {"t": "Por que algumas histórias de séculos atrás ainda falam com a gente hoje?", "a": ""}, {"t": "Conhece-te a ti mesmo.", "a": "Inscrição do templo de Apolo em Delfos"}, {"t": "Uma vida sem reflexão não vale a pena ser vivida.", "a": "Sócrates, segundo Platão"}, {"t": "Ninguém se banha duas vezes no mesmo rio.", "a": "Heráclito"}, {"t": "Penso, logo existo.", "a": "René Descartes"}, {"t": "O coração tem razões que a própria razão desconhece.", "a": "Blaise Pascal"}, {"t": "Não são as coisas que perturbam os homens, mas as opiniões que eles têm sobre elas.", "a": "Epicteto"}, {"t": "Não é porque as coisas são difíceis que não ousamos; é porque não ousamos que elas são difíceis.", "a": "Sêneca"}, {"t": "Enquanto adiamos, a vida passa.", "a": "Sêneca"}, {"t": "Ousa saber!", "a": "Horácio (lema adotado por Kant)"}, {"t": "Há mais coisas entre o céu e a terra, Horácio, do que sonha a tua filosofia.", "a": "William Shakespeare, Hamlet"}, {"t": "Não existe nada bom ou mau, mas o pensamento o faz assim.", "a": "William Shakespeare, Hamlet"}, {"t": "Quem tem um porquê para viver suporta quase qualquer como.", "a": "Friedrich Nietzsche"}, {"t": "Ao vencido, ódio ou compaixão; ao vencedor, as batatas.", "a": "Machado de Assis, Quincas Borba"}, {"t": "Mudam-se os tempos, mudam-se as vontades.", "a": "Luís de Camões"}, {"t": "Tudo vale a pena se a alma não é pequena.", "a": "Fernando Pessoa, Mensagem"}, {"t": "Ler é sonhar pela mão de outrem.", "a": "Fernando Pessoa, Livro do Desassossego"}, {"t": "Um país se faz com homens e livros.", "a": "Monteiro Lobato"}, {"t": "Todas as famílias felizes se parecem; cada família infeliz é infeliz à sua maneira.", "a": "Liev Tolstói, Anna Kariênina"}, {"t": "O essencial é invisível aos olhos.", "a": "Antoine de Saint-Exupéry, O Pequeno Príncipe"}, {"t": "Navegar é preciso; viver não é preciso.", "a": "Frase dos navegantes antigos, retomada por Fernando Pessoa"}]</script>
<style>
/* ---- parte 7: jogo, tutorial, comunidade ---- */
@media(max-width:760px){.bar{flex-wrap:nowrap;gap:.5rem}nav{flex-wrap:nowrap;overflow-x:auto;scrollbar-width:none;-webkit-overflow-scrolling:touch;min-width:0}nav::-webkit-scrollbar{display:none}.tab{flex:none;padding:.45rem .75rem}.brand{font-size:1.3rem}}
.post,.card.jogo{content-visibility:auto;contain-intrinsic-size:auto 260px}
.jogo{background:linear-gradient(135deg,color-mix(in srgb,var(--accent) 12%,var(--card)),var(--card) 60%)}
.jtop{display:flex;align-items:center;gap:.8rem}
.jlvl{width:54px;height:54px;flex:none;border-radius:16px;background:linear-gradient(135deg,var(--accent),var(--warn));display:grid;place-items:center;color:#fff;font:800 1.5rem Georgia,serif;box-shadow:0 6px 16px -6px var(--accent)}
.xpbar,.mbar{height:8px;border-radius:9px;background:var(--track);overflow:hidden;margin:.3rem 0 .15rem}
.xpbar i,.mbar i{display:block;height:100%;border-radius:9px;background:linear-gradient(90deg,var(--accent),var(--warn));transition:width .6s var(--ease,ease)}
.mbar{height:5px;margin:.25rem 0 0}
.jstreak{border:1px solid var(--line);background:var(--card);border-radius:14px;padding:.35rem .6rem;font-size:1.2rem;cursor:pointer;color:var(--ink)}
.jstreak b{font-size:1.1rem;margin-left:.15rem}
.jmiss{margin-top:.9rem;border-top:1px dashed var(--line);padding-top:.7rem}
.jmh{display:flex;justify-content:space-between;align-items:baseline;gap:.5rem;flex-wrap:wrap;margin-bottom:.3rem}
.jm{display:flex;align-items:center;gap:.6rem;padding:.4rem 0;font-size:.93rem}
.jm.ok{opacity:.65}.jm.ok>div>div:first-child{text-decoration:line-through}
.jme{width:1.6rem;text-align:center;font-size:1.15rem}
.jxp{color:var(--accent);font-weight:700}
.jfoot{display:flex;gap:.5rem;flex-wrap:wrap;margin-top:.6rem}
.refl p{font:italic 1.08rem/1.5 Georgia,serif;margin:.35rem 0}
.cqgrid{display:grid;grid-template-columns:repeat(auto-fill,minmax(150px,1fr));gap:.6rem}
.cq{border:1px solid var(--line);border-radius:14px;padding:.7rem;display:flex;flex-direction:column;gap:.15rem;opacity:.7}
.cq.ok{opacity:1;background:color-mix(in srgb,var(--accent) 8%,var(--card));border-color:color-mix(in srgb,var(--accent) 35%,var(--line))}
.cqe{font-size:1.8rem}.cq b{font-size:.92rem}.cq small{font-size:.75rem;color:var(--muted)}.cqd{color:var(--accent)!important}
.cel{position:fixed;inset:0;z-index:100;background:rgba(0,0,0,.55);display:grid;place-items:center;padding:1rem;animation:fadein .25s}
.celbox{background:var(--card);border-radius:22px;padding:1.6rem 1.4rem;text-align:center;max-width:340px;width:100%;box-shadow:0 30px 60px -20px rgba(0,0,0,.6);animation:pop .45s cubic-bezier(.2,1.4,.4,1)}
.celbox small{text-transform:uppercase;letter-spacing:.08em;color:var(--muted);font-size:.72rem}
.cele{font-size:4.2rem;line-height:1.2;margin:.4rem 0;animation:bounce 1.2s .3s ease-in-out}
.celxp{display:inline-block;margin:.2rem 0 .9rem;padding:.25rem .8rem;border-radius:999px;background:linear-gradient(90deg,var(--accent),var(--warn));color:#fff}
.celconf{position:absolute;inset:0;overflow:hidden;pointer-events:none}
.celconf i{position:absolute;top:-12px;width:9px;height:14px;border-radius:2px;animation:conf 1.8s ease-in forwards;transform:rotate(var(--r))}
@keyframes conf{to{transform:translateY(105vh) rotate(calc(var(--r) + 540deg));opacity:.3}}
@keyframes pop{from{transform:scale(.6);opacity:0}to{transform:none;opacity:1}}
@keyframes bounce{0%,100%{transform:none}30%{transform:translateY(-14px) scale(1.1)}60%{transform:translateY(2px)}}
@keyframes fadein{from{opacity:0}}
#tut{position:fixed;inset:0;z-index:90}
.tutspot{position:fixed;border-radius:14px;box-shadow:0 0 0 9999px rgba(0,0,0,.62);transition:all .3s var(--ease,ease);pointer-events:none}
.tutspot.meio{left:50%;top:50%;width:0;height:0}
.tutbox{position:fixed;background:var(--card);color:var(--ink);border-radius:18px;padding:1rem 1.1rem;max-width:340px;width:calc(100% - 16px);box-shadow:0 20px 50px -15px rgba(0,0,0,.6);animation:pop .3s}
.tutbox.meio{left:50%;top:50%;transform:translate(-50%,-50%);animation:none}
.tutbox h3{margin:.2rem 0 .3rem}.tutbox p{margin:0 0 .8rem}
.stabs,.rsel{display:flex;gap:.4rem;overflow-x:auto;scrollbar-width:none;padding:.1rem 0 .7rem}
.rsel{padding:.3rem 0 0;flex-wrap:wrap}
.stabs .chip,.rsel .chip{flex:none}
.chip.on{background:var(--accent);color:var(--accent-ink);border-color:var(--accent)}
.av{width:38px;height:38px;border-radius:50%;object-fit:cover;flex:none;display:inline-grid;place-items:center;font-weight:700;color:#fff;background:hsl(var(--h,20) 45% 48%)}
.av.sm{width:28px;height:28px;font-size:.8rem}.av.lg{width:76px;height:76px;font-size:1.8rem}
.spost .sph{display:flex;gap:.6rem;align-items:center;padding:.8rem .9rem 0}
.spn,.spc,.lnk{background:none;border:0;padding:0;font:inherit;color:var(--ink);font-weight:700;cursor:pointer}
.spc,.lnk{font-weight:600;color:var(--accent)}.lnk{font-size:.85rem}
.lv{font-size:.7rem;background:var(--track);border-radius:6px;padding:.05rem .35rem;color:var(--muted)}
.spm{background:none;border:0;font-size:1.3rem;color:var(--muted);cursor:pointer;padding:.2rem .4rem}
.spt{white-space:pre-wrap;margin:.2rem 0}
.spq{margin:.3rem 0;padding:.2rem 0 .2rem .9rem;border-left:3px solid var(--accent);font:italic 1.05rem/1.55 Georgia,serif;white-space:pre-wrap}
.splv{display:inline-block;margin-top:.5rem;border:1px solid var(--line);background:var(--bg);border-radius:10px;padding:.3rem .6rem;font:inherit;font-size:.85rem;color:var(--ink);cursor:pointer}
.spst{color:var(--warn);letter-spacing:.1em}
.spa{display:flex;gap:.3rem;padding:0 .6rem .6rem}
.spa button{background:none;border:0;border-radius:10px;padding:.35rem .6rem;font:inherit;color:var(--muted);cursor:pointer}
.spa button:hover,.spa button.on{background:var(--track);color:var(--ink)}
.spcm{border-top:1px solid var(--line);padding:.6rem .9rem .8rem;display:flex;flex-direction:column;gap:.5rem}
.cmi{display:flex;gap:.5rem;font-size:.92rem}
.cmf{display:flex;gap:.4rem}.cmf input{flex:1;min-width:0}
.scomp{display:flex;align-items:center;gap:.7rem;width:100%;text-align:left;cursor:pointer;font:inherit;color:inherit}
.smodal{position:fixed;inset:0;z-index:80;background:rgba(0,0,0,.5);display:flex;align-items:flex-end;justify-content:center;animation:fadein .2s}
.smbox{background:var(--card);width:100%;max-width:560px;border-radius:20px 20px 0 0;padding:1rem;display:flex;flex-direction:column;gap:.6rem;max-height:92vh;overflow:auto}
@media(min-width:700px){.smodal{align-items:center}.smbox{border-radius:20px}}
.smbox textarea,.smbox select,.ncomu input,.ncomu textarea{width:100%}
.ctipos{display:flex;gap:.35rem;flex-wrap:wrap}
.rk{display:flex;align-items:center;gap:.6rem;width:100%;border:0;background:none;padding:.5rem .3rem;border-bottom:1px solid var(--line);font:inherit;color:inherit;cursor:pointer;text-align:left}
.rk.eu{background:color-mix(in srgb,var(--accent) 12%,transparent);border-radius:10px}
.rkp{width:2rem;text-align:center;font-weight:700}.rkn{flex:1;min-width:0;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.rksep{text-align:center;color:var(--muted)}
.pess{display:flex;align-items:center;gap:.6rem;padding:.5rem 0;border-bottom:1px solid var(--line)}
.pessn{flex:1;min-width:0;background:none;border:0;text-align:left;font:inherit;color:inherit;cursor:pointer;display:flex;flex-direction:column}
.comuc{display:flex;gap:.7rem;align-items:flex-start;width:100%;text-align:left;border:1px solid var(--line);background:var(--bg);border-radius:14px;padding:.7rem;margin:.4rem 0;font:inherit;color:inherit;cursor:pointer}
.comuc small{display:block}
.comue{font-size:1.8rem;width:2.4rem;text-align:center}.comue.big{font-size:2.6rem}
.comut{display:flex;align-items:center;gap:.7rem;margin-top:.5rem}
.perf{display:flex;gap:1rem;align-items:flex-start}
.pstats{display:flex;gap:1rem;flex-wrap:wrap;margin:.6rem 0}
.pstats span,.pstats button{display:flex;flex-direction:column;font-size:.75rem;color:var(--muted);background:none;border:0;padding:0;font-family:inherit;cursor:default;text-align:left}
.pstats button{cursor:pointer}.pstats b{font-size:1.05rem;color:var(--ink)}
.socin{padding:2rem 1.2rem}
.tgl{display:flex;align-items:center;gap:.5rem;font-weight:600}
.tag.fonte{background:color-mix(in srgb,var(--accent) 14%,transparent);color:var(--accent)}
.fonteh{margin:1.4rem .2rem .5rem;font-size:1.05rem}
.reader .btn.on,.reader .rhead .btn.sm.on{background:var(--accent);color:var(--accent-ink,#fff);border-color:var(--accent)}
.atu-b{position:fixed;left:50%;transform:translateX(-50%);bottom:18px;z-index:95;display:flex;align-items:center;gap:14px;width:max-content;max-width:min(720px,94vw);padding:14px 16px;border:1px solid var(--accent);border-radius:18px;background:var(--card);color:var(--ink);box-shadow:0 20px 50px -10px rgba(0,0,0,.45);animation:atuSobe .45s cubic-bezier(.2,1.2,.4,1)}
.atu-ic{font-size:1.6rem}.atu-tx{flex:1;min-width:0}.atu-tx span{display:block;font-size:.85rem;color:var(--muted);margin-top:2px}
.atu-bts{display:flex;gap:8px;flex:none}
@keyframes atuSobe{from{transform:translate(-50%,40px);opacity:0}}
.av-f{position:fixed;inset:0;z-index:120;display:grid;place-items:center;padding:16px;background:rgba(0,0,0,.45);backdrop-filter:blur(3px);animation:avF .2s ease}
.av-f.saindo{opacity:0;transition:opacity .16s}
.av-b{width:min(440px,100%);padding:18px;border:1px solid var(--accent);border-radius:20px;background:var(--card);color:var(--ink);box-shadow:0 24px 60px -12px rgba(0,0,0,.55);animation:atuSobe2 .35s cubic-bezier(.2,1.2,.4,1)}
.av-top{display:flex;gap:12px;align-items:flex-start}
.av-ic{font-size:1.7rem;line-height:1;flex:none;width:2.6rem;height:2.6rem;display:grid;place-items:center;border-radius:14px;background:color-mix(in srgb,var(--accent) 15%,transparent)}
.av-tx{flex:1;min-width:0}.av-tx b{display:block;font-size:1.05rem;line-height:1.3}.av-tx span{display:block;font-size:.9rem;color:var(--muted);margin-top:5px;line-height:1.45;white-space:pre-line}
.av-cs{display:flex;flex-direction:column;gap:10px;margin-top:14px}
.av-c{display:flex;flex-direction:column;gap:5px;font-size:.85rem;color:var(--muted)}
.av-c input,.av-c textarea{font:inherit;font-size:1rem;color:var(--ink);background:var(--bg);border:1px solid color-mix(in srgb,var(--ink) 20%,transparent);border-radius:12px;padding:.65rem .75rem;resize:vertical}
.av-bts{display:flex;gap:8px;margin-top:16px;justify-content:flex-end}
.av-bts .btn{padding:.7rem 1.1rem}
.btn.perigo{background:#c0392b;color:#fff;border-color:#c0392b}
@keyframes avF{from{opacity:0}}
@keyframes atuSobe2{from{transform:translateY(30px) scale(.97);opacity:0}}
@media(max-width:560px){.av-f{place-items:end center;padding:10px}.av-bts .btn{flex:1;padding:.8rem}}

@media(max-width:760px){.atu-b{flex-wrap:wrap;width:calc(100vw - 20px);bottom:10px;padding:16px}.atu-tx b{font-size:1.02rem}.atu-bts{width:100%}.atu-bts .btn{flex:1;padding:.75rem}.atu-bts .btn:last-child{flex:0 0 auto}}
</style>
</body>
</html>
