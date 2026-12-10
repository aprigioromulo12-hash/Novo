    bg = re.sub(r'versionName\s*=\s*"[^"]+"', f'versionName = "{vn}"', bg, 1)
    open(bg_p, "w", encoding="utf-8").write(bg)
    changed.add(bg_rel)

    subprocess.run(["git", "-C", root, "add"] + sorted(changed), check=True)
    if subprocess.run(["git", "-C", root, "diff", "--cached", "--quiet"]).returncode != 0:
        subprocess.run(["git", "-C", root, "commit", "-m", f"Velocidade + limite mensagem + {vn}"], check=True)
        subprocess.run(["git", "-C", root, "push"], check=True)
    sha = subprocess.check_output(["git", "-C", root, "rev-parse", "HEAD"], text=True).strip()[:7]

    class H(urllib.request.HTTPRedirectHandler):
        def redirect_request(self, req, fp, code, msg, headers, newurl):
            n = super().redirect_request(req, fp, code, msg, headers, newurl)
            if n and "api.github.com" not in newurl: n.remove_header("Authorization")
            return n
    op = urllib.request.build_opener(H())
    def g(u, raw=False):
        d = op.open(urllib.request.Request(u, headers={"Authorization": f"token {TOKEN}"})).read()
        return d if raw else json.loads(d.decode("utf-8", "ignore"))

    run = None
    for _ in range(45):
        for x in g(f"https://api.github.com/repos/{slug}/actions/runs?per_page=5")["workflow_runs"]:
            if x["head_sha"].startswith(sha): run = x; break
        if run and run["status"] == "completed": break
        print("Compilando", out_apk, run["status"] if run else "na fila")
        time.sleep(8)
    if not run or run["conclusion"] != "success":
        print(out_apk, "FALHOU:", run["conclusion"] if run else "timeout")
        if run:
            zf_l = zipfile.ZipFile(io.BytesIO(g(f"https://api.github.com/repos/{slug}/actions/runs/{run['id']}/logs", True)))
            for n in zf_l.namelist():
                errs = [l for l in zf_l.read(n).decode("utf-8", "ignore").splitlines() if "e: " in l or "FAILURE:" in l]
                if errs: print(n, "\n".join(errs[:6]))
        return
    arts = g(run["artifacts_url"])["artifacts"]
    zf = zipfile.ZipFile(io.BytesIO(g(arts[0]["archive_download_url"], True)))
    apks = [n for n in zf.namelist() if n.endswith(".apk")]
    p = f"/sdcard/00_APKS/{out_apk}"
    open(p, "wb").write(zf.read(apks[0]))
    op_f = f"/sdcard/00_APKS/{old_apk}"
    if os.path.exists(op_f) and os.path.getsize(p) > 1000000: os.remove(op_f)
    print("OK:", p, round(os.path.getsize(p)/1048576, 2), "MB")

os.makedirs("/sdcard/00_APKS", exist_ok=True)
build_apk(j_root, "aprigioromulo12-hash/javis_completo", j_ch, 111, "11.1", "JAVIS_V11_1.apk", "JAVIS_V11_0.apk", ("MARK 11.0", "MARK 11.1"))
build_apk(a_root, "aprigioromulo12-hash/luna_android-00_48", a_ch, 12, "2.7", "AlababaIA_2.7.apk", "AlababaIA_2.6.apk")
EOF

n
python3 -m http.server 8776 -d /sdcard/00_APKS
git -C ~/javis_completo log -n 3 --stat && grep -nE "ARQUITETURA REAL|maxOutputTokens|versionCode|versionName" ~/javis_completo/app/src/main/java/com/faixa/javisfull/JavisBrain.kt ~/javis_completo/app/build.gradle.kts && grep -nE "https://|models/|gemini|releases|contents|actions" ~/javis_completo/app/src/main/java/com/faixa/javisfull/SelfUpdater.kt
grep -nE "https://|models/|gemini|releases|contents|actions|PUT|POST" ~/javis_completo/app/src/main/java/com/faixa/javisfull/SelfUpdater.kt
nl -ba ~/javis_completo/app/src/main/java/com/faixa/javisfull/SelfUpdater.kt | sed -n '125,154p' ; grep -nE "FAST_MODELS|STRONG_MODELS|gemini-" ~/javis_completo/app/src/main/java/com/faixa/javisfull/JavisBrain.kt ; python3 - << 'PY'
import subprocess, urllib.request, urllib.error, json

p = subprocess.run(["git", "credential", "fill"], input="protocol=https\nhost=github.com\n\n", text=True, capture_output=True)
tok = dict(l.split("=", 1) for l in p.stdout.splitlines() if "=" in l).get("password", "")
for name, url in [
    ("contents", "https://api.github.com/repos/aprigioromulo12-hash/javis_completo/contents/app/src/main/java/com/faixa/javisfull/JavisBrain.kt"),
    ("tag_latest", "https://api.github.com/repos/aprigioromulo12-hash/javis_completo/releases/tags/latest"),
    ("releases_all", "https://api.github.com/repos/aprigioromulo12-hash/javis_completo/releases?per_page=3"),
]:
    req = urllib.request.Request(url, headers={"Authorization": f"Bearer {tok}", "User-Agent": "termux-diag"})
    try:
        with urllib.request.urlopen(req, timeout=10) as r:
            body = r.read().decode("utf-8", "ignore")
            extra = f"count={len(json.loads(body))}" if name == "releases_all" else "ok"
            print(name, r.status, extra)
    except urllib.error.HTTPError as e:
        print(name, "HTTP", e.code)
PY

python3 - << 'PY'
import json, os, re, subprocess, time, urllib.error, urllib.request, glob

repo = os.path.expanduser("~/javis_completo")
su_path = os.path.join(repo, "app/src/main/java/com/faixa/javisfull/SelfUpdater.kt")
gr_path = os.path.join(repo, "app/build.gradle.kts")

with open(su_path, "r", encoding="utf-8") as f:
    src = f.read()

start_tag = "object SelfUpdater {"
end_tag = "@Composable"
assert start_tag in src and end_tag in src, "Marcadores nao encontrados no SelfUpdater.kt"

prefix = src.split(start_tag, 1)[0]
suffix = end_tag + src.split(end_tag, 1)[1]

new_object = r'''object SelfUpdater {
    private const val PREFS = "self_updater_prefs"

    fun getGhToken(ctx: Context): String =
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString("gh_token", "") ?: ""

    fun saveGhToken(ctx: Context, token: String) {
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
            .putString("gh_token", token.trim()).apply()
    }

    private fun openUrlFollow(
        rawUrl: String,
        ghToken: String = "",
        accept: String = ""
    ): HttpURLConnection {
        var url = rawUrl
        for (hop in 0..5) {
            val isApi = url.contains("api.github.com")
            val conn = (URL(url).openConnection() as HttpURLConnection).apply {
                instanceFollowRedirects = false
                connectTimeout = 15000
                readTimeout = 45000
                setRequestProperty("User-Agent", "AndroidApp-SelfUpdater")
                if (isApi && ghToken.isNotBlank()) {
                    setRequestProperty("Authorization", "Bearer ${ghToken.trim()}")
                }
                if (isApi && accept.isNotBlank()) {
                    setRequestProperty("Accept", accept)
                }
            }
            val code = conn.responseCode
            if (code in 301..308) {
                val loc = conn.getHeaderField("Location") ?: break
                conn.disconnect()
                url = loc
            } else {
                return conn
            }
        }
        return (URL(url).openConnection() as HttpURLConnection).apply {
            connectTimeout = 15000
            readTimeout = 45000
            setRequestProperty("User-Agent", "AndroidApp-SelfUpdater")
        }
    }

    private fun discoverModels(cleanGem: String): List<String> {
        val list = mutableListOf<String>()
        runCatching {
            val u = URL("https://generativelanguage.googleapis.com/v1beta/models?key=$cleanGem")
            val c = (u.openConnection() as HttpURLConnection).apply {
                connectTimeout = 8000; readTimeout = 10000
            }
            if (c.responseCode in 200..299) {
                val arr = JSONObject(c.inputStream.bufferedReader().use { it.readText() }).optJSONArray("models")
                if (arr != null) {
                    for (i in 0 until arr.length()) {
                        val m = arr.getJSONObject(i)
                        val name = m.optString("name").removePrefix("models/")
                        val methods = m.optJSONArray("supportedGenerationMethods")?.toString() ?: ""
                        if (methods.contains("generateContent") && name.startsWith("gemini-")
                            && !name.contains("embedding") && !name.contains("imagen")
                            && !name.contains("tts") && !name.contains("vision")
                        ) {
                            list.add(name)
                        }
                    }
                }
            }
            c.disconnect()
        }
        val pref = listOf("gemini-2.5-flash", "gemini-3.8-flash", "gemini-4-hydrogen", "gemini-2.5-flash-lite", "gemini-3.1-flash-lite")
        return (pref.filter { it in list } + list.filter { it !in pref } + pref).distinct()
    }

    suspend fun fetchSourceCode(repoSlug: String, srcPath: String, ghToken: String): Result<String> = withContext(Dispatchers.IO) {
        runCatching {
            val tok = ghToken.trim()
            val conn = openUrlFollow("https://api.github.com/repos/$repoSlug/contents/$srcPath", tok)
            val code = conn.responseCode
            val stream = if (code in 200..299) conn.inputStream else conn.errorStream
            val body = stream?.bufferedReader()?.use { it.readText() } ?: ""
            conn.disconnect()
            if (code == 404) error("GitHub HTTP 404 (verifique Token GitHub com permissao repo)")
            if (code !in 200..299) error("GitHub HTTP $code")
            val obj = JSONObject(body)
            val b64 = obj.getString("content").replace("\n", "")
            String(Base64.decode(b64, Base64.DEFAULT), Charsets.UTF_8)
        }
    }

    suspend fun downloadAndInstallApk(
        context: Context,
        repoSlug: String,
        apkAsset: String
    ): String = withContext(Dispatchers.IO) {
        if (!context.packageManager.canRequestPackageInstalls()) {
            withContext(Dispatchers.Main) {
                val intent = Intent(
                    Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                    Uri.parse("package:${context.packageName}")
                ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                context.startActivity(intent)
            }
            return@withContext "Ative 'Permitir desta fonte' na tela que abriu e toque em Atualizar de novo."
        }
        val ghTok = getGhToken(context).trim()
        var conn: HttpURLConnection? = null
        if (ghTok.isNotBlank()) {
            for (relEndpoint in listOf(
                "https://api.github.com/repos/$repoSlug/releases/tags/latest",
                "https://api.github.com/repos/$repoSlug/releases/latest"
            )) {
                val relConn = openUrlFollow(relEndpoint, ghTok)
                val rCode = relConn.responseCode
                if (rCode in 200..299) {
                    val assets = JSONObject(relConn.inputStream.bufferedReader().use { it.readText() }).optJSONArray("assets")
                    relConn.disconnect()
                    if (assets != null && assets.length() > 0) {
                        var chosenUrl = ""
                        for (i in 0 until assets.length()) {
                            val a = assets.getJSONObject(i)
                            val n = a.optString("name")
                            if (n == apkAsset || (chosenUrl.isBlank() && n.endsWith(".apk"))) {
                                chosenUrl = a.getString("url")
                                if (n == apkAsset) break
                            }
                        }
                        if (chosenUrl.isNotBlank()) {
                            conn = openUrlFollow(chosenUrl, ghTok, "application/octet-stream")
                            break
                        }
                    }
                } else {
                    relConn.disconnect()
                }
            }
        }
        if (conn == null) {
            conn = openUrlFollow("https://github.com/$repoSlug/releases/download/latest/$apkAsset", ghTok)
        }
        val code = conn.responseCode
        if (code !in 200..299) {
            conn.disconnect()
            if (code == 404 && ghTok.isBlank()) {
                return@withContext "Repositorio privado (404): cole seu Token GitHub (ghp_...) na ponte primeiro."
            }
            return@withContext "Falha ao baixar release ($code). Aguarde o GitHub concluir a build."
        }
        val dir = File(context.cacheDir, "updates").apply { mkdirs() }
        val outFile = File(dir, apkAsset)
        conn.inputStream.use { input ->
            FileOutputStream(outFile).use { output -> input.copyTo(output) }
        }
        conn.disconnect()
        if (!outFile.exists() || outFile.length() < 500_000L) {
            return@withContext "Download incompleto (${outFile.length()} bytes)."
        }
        val uri = FileProvider.getUriForFile(context, "${context.packageName}.fileprovider", outFile)
        withContext(Dispatchers.Main) {
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "application/vnd.android.package-archive")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            context.startActivity(intent)
        }
        "Instalador aberto (${outFile.length() / 1048576} MB). Toque em Atualizar!"
    }

    suspend fun aiEditAndPush(
        repoSlug: String,
        srcPath: String,
        ghToken: String,
        geminiKey: String,
        userRequest: String
    ): String = withContext(Dispatchers.IO) {
        val cleanGh = ghToken.trim()
        val cleanGem = geminiKey.replace(Regex("\\s+"), "")
        if (cleanGh.isBlank()) return@withContext "Cole seu Token GitHub (ghp_...) abaixo para autorizar o commit."
        if (cleanGem.isBlank()) return@withContext "Configure sua chave Gemini primeiro."
        if (userRequest.isBlank()) return@withContext "Escreva o que quer atualizar no codigo."

        val getConn = openUrlFollow("https://api.github.com/repos/$repoSlug/contents/$srcPath", cleanGh)
        val gCode = getConn.responseCode
        if (gCode !in 200..299) {
            getConn.disconnect()
            if (gCode == 404) return@withContext "Erro ao ler GitHub (404): verifique se o Token tem permissao 'repo'."
            return@withContext "Erro ao ler GitHub ($gCode)."
        }
        val fileJson = JSONObject(getConn.inputStream.bufferedReader().use { it.readText() })
        getConn.disconnect()
        val sha = fileJson.getString("sha")
        val oldCode = String(Base64.decode(fileJson.getString("content").replace("\n", ""), Base64.DEFAULT), Charsets.UTF_8)

        val prompt = """
            Voce e engenheiro Kotlin Android. Aplique apenas a mudanca pedida no arquivo $srcPath.
            Responda SOMENTE JSON valido sem markdown: {"search":"trecho exato antigo","replace":"novo trecho","summary":"resumo curto"}
            Pedido: $userRequest

            Codigo atual:
            ${oldCode.take(60000)}
        """.trimIndent()

        val models = discoverModels(cleanGem)
        var rawOut = ""
        var lastErrCode = 0
        for (model in models) {
            val gUrl = "https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent?key=$cleanGem"
            val gConn = (URL(gUrl).openConnection() as HttpURLConnection).apply {
                requestMethod = "POST"
                connectTimeout = 15000
                readTimeout = 45000
                doOutput = true
                setRequestProperty("Content-Type", "application/json; charset=UTF-8")
            }
            val body = JSONObject().put("contents", JSONArray().put(JSONObject().put("parts", JSONArray().put(JSONObject().put("text", prompt)))))
                .put("generationConfig", JSONObject().put("temperature", 0.1).put("responseMimeType", "application/json"))
            gConn.outputStream.bufferedWriter().use { it.write(body.toString()) }
            val rc = gConn.responseCode
            if (rc in 200..299) {
                val gResp = JSONObject(gConn.inputStream.bufferedReader().use { it.readText() })
                gConn.disconnect()
                rawOut = gResp.getJSONArray("candidates").getJSONObject(0)
                    .getJSONObject("content").getJSONArray("parts").getJSONObject(0)
                    .getString("text").trim()
                if (rawOut.isNotBlank()) break
            } else {
                lastErrCode = rc
                gConn.disconnect()
            }
        }
        if (rawOut.isBlank()) return@withContext "Erro Gemini ($lastErrCode)."

        val patch = runCatching {
            JSONObject(rawOut.removePrefix("```json").removePrefix("```").removeSuffix("```").trim())
        }.getOrElse {
            return@withContext "IA retornou JSON invalido."
        }
        val search = patch.optString("search", "")
        val replace = patch.optString("replace", "")
        val summary = patch.optString("summary", "Auto-update via app")
        if (search.isBlank() || !oldCode.contains(search)) {
            return@withContext "IA nao encontrou trecho exato seguro para editar."
        }
        val newCode = oldCode.replaceFirst(search, replace)
        if (newCode.lines().size < 20 || newCode.length < (oldCode.length * 0.55).toInt()) {
            return@withContext "Bloqueado por seguranca: alteracao reduziria demais o arquivo."
        }
        val newB64 = Base64.encodeToString(newCode.toByteArray(Charsets.UTF_8), Base64.NO_WRAP)

        val putConn = (URL("https://api.github.com/repos/$repoSlug/contents/$srcPath").openConnection() as HttpURLConnection).apply {
            requestMethod = "PUT"
            connectTimeout = 15000
            readTimeout = 30000
            doOutput = true
            setRequestProperty("User-Agent", "AndroidApp-SelfUpdater")
            setRequestProperty("Authorization", "Bearer $cleanGh")
            setRequestProperty("Content-Type", "application/json; charset=UTF-8")
        }
        val putBody = JSONObject()
            .put("message", "AutoUpdate: $summary")
            .put("content", newB64)
            .put("sha", sha)
        putConn.outputStream.bufferedWriter().use { it.write(putBody.toString()) }
        val pCode = putConn.responseCode
        putConn.disconnect()
        if (pCode !in 200..299) return@withContext "Falha no push GitHub ($pCode) — confira permissao 'repo' do Token."
        "Push enviado ($summary)! Aguarde ~2 min pro GitHub compilar e toque em Baixar e Instalar."
    }
}

'''

with open(su_path, "w", encoding="utf-8") as f:
    f.write(prefix + new_object + suffix)

with open(gr_path, "r", encoding="utf-8") as f:
    gr = f.read()
gr = re.sub(r"versionCode\s*=\s*\d+", "versionCode = 112", gr, count=1)
gr = re.sub(r'versionName\s*=\s*"[^"]+"', 'versionName = "11.2"', gr, count=1)
with open(gr_path, "w", encoding="utf-8") as f:
    f.write(gr)

subprocess.run(["git", "-C", repo, "add", "app/src/main/java/com/faixa/javisfull/SelfUpdater.kt", "app/build.gradle.kts"], check=True)
subprocess.run(["git", "-C", repo, "commit", "-m", "V11.2 SelfUpdater anti-404 + trava de seguranca"], check=True)
subprocess.run(["git", "-C", repo, "push", "origin", "main"], check=True)
sha = subprocess.check_output(["git", "-C", repo, "rev-parse", "HEAD"], text=True).strip()

tok = os.environ.get("GITHUB_TOKEN", "")
if not tok:
    p = subprocess.run(["git", "credential", "fill"], input="protocol=https\nhost=github.com\n\n", text=True, capture_output=True)
    tok = dict(l.split("=", 1) for l in p.stdout.splitlines() if "=" in l).get("password", "")

def gh_json(url):
    req = urllib.request.Request(url, headers={"Authorization": f"Bearer {tok}", "User-Agent": "termux-build"})
    with urllib.request.urlopen(req, timeout=20) as r:
        return json.loads(r.read().decode("utf-8"))

for _ in range(45):
    runs = gh_json(f"https://api.github.com/repos/aprigioromulo12-hash/javis_completo/actions/runs?head_sha={sha}&per_page=5").get("workflow_runs", [])
    if runs:
        st, conc = runs[0].get("status"), runs[0].get("conclusion")
        print("Compilando V11.2:", st, conc or "")
        if st == "completed":
            assert conc == "success", f"Build falhou: {conc}"
            break
    time.sleep(10)

rel = gh_json("https://api.github.com/repos/aprigioromulo12-hash/javis_completo/releases/tags/latest")
asset = next(a for a in rel["assets"] if a["name"] == "javis_latest.apk")

class NoAuthRedir(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        r = super().redirect_request(req, fp, code, msg, headers, newurl)
        if r and "api.github.com" not in newurl:
            r.headers.pop("Authorization", None)
            r.headers.pop("Accept", None)
        return r

opener = urllib.request.build_opener(NoAuthRedir())
req = urllib.request.Request(asset["url"], headers={"Authorization": f"Bearer {tok}", "Accept": "application/octet-stream", "User-Agent": "termux-build"})
os.makedirs("/sdcard/00_APKS", exist_ok=True)
out = "/sdcard/00_APKS/JAVIS_V11_2.apk"
with opener.open(req, timeout=60) as resp, open(out, "wb") as f:
    f.write(resp.read())

assert os.path.getsize(out) > 500000, "APK invalido"
for p in glob.glob("/sdcard/00_APKS/JAVIS*.apk"):
    if p != out:
        os.remove(p)
for p in glob.glob("/sdcard/Download/*.apk"):
    if "javis" in os.path.basename(p).lower():
        os.remove(p)

print("OK:", out, round(os.path.getsize(out) / 1048576, 2), "MB")
PY

python3 -m http.server 8776 -d /sdcard/00_APKS
du -sh $PREFIX/lib/node_modules/* /sdcard/Download/APKS_NOVOS/* 2>/dev/null | sort -hr
rm -rf "$PREFIX/lib/node_modules/@deepseek-ai"
rm -rf "$PREFIX/lib/node_modules/openclaw"
rm -rf "$PREFIX/lib/node_modules/cline"
rm -rf "$PREFIX/lib/node_modules/@qwen-code"
rm -rf "$PREFIX/lib/node_modules/@earendil-works"
rm -f "/sdcard/Download/Luna-00_48-Android15-debug (5)" "/sdcard/Download/Luna-00_48-Android15-debug (4) (1)" "/sdcard/Download/Luna-00_48-Android15-debug (4)" "/sdcard/Download/Luna-00_48-Android15-debug (3) (2)" "/sdcard/Download/Luna-00_48-Android15-debug (3) (1)" "/sdcard/Download/Luna-00_48-Android15-debug (3)" "/sdcard/Download/AlababaIA_2.8.apk" "/sdcard/Download/AlababaIA_2.8 (3).apk" "/sdcard/Download/APKS_NOVOS/AlababaIA_2.3.apk" "/sdcard/Download/APKS_NOVOS/AlababaIA_2.2_RealWeb.apk" "/sdcard/Download/APKS_NOVOS/JAVIS_V10_5.apk" "/sdcard/Download/APKS_NOVOS/JAVIS_V10_4.apk"
rm -rf ~/.ollama && pkg uninstall -y ollama
npm cache clean --force 2>/dev/null; pkg autoclean && apt clean
df -h /data /sdcard
rm -rf "/sdcard/Download/Luna-00_48-Android15-debug (5)" "/sdcard/Download/Luna-00_48-Android15-debug (4) (1)" "/sdcard/Download/Luna-00_48-Android15-debug (4)" "/sdcard/Download/Luna-00_48-Android15-debug (3) (2)" "/sdcard/Download/Luna-00_48-Android15-debug (3) (1)" "/sdcard/Download/Luna-00_48-Android15-debug (3)" && df -h /data /sdcard
ls
ls -lh
python3 - << 'PY'
import glob, json, os, re, subprocess, time, urllib.request

repo = os.path.expanduser("~/javis_completo")
jb_path = os.path.join(repo, "app/src/main/java/com/faixa/javisfull/JavisBrain.kt")
ma_path = os.path.join(repo, "app/src/main/java/com/faixa/javisfull/MainActivity.kt")
gr_path = os.path.join(repo, "app/build.gradle.kts")

with open(jb_path, "r", encoding="utf-8") as f:
    jb = f.read()

old_nw = "val noWeb = tools.isEmpty() && imageFramesBase64.isEmpty() && !hasLocalWeb"
new_nw = "val noWeb = allowSearchNow && tools.isEmpty() && imageFramesBase64.isEmpty() && !hasLocalWeb"
assert old_nw in jb, "Linha noWeb nao encontrada"
jb = jb.replace(old_nw, new_nw, 1)

old_tag = 'else -> "${sr.modelUsed} [SEM BUSCA REAL]"'
new_tag = 'else -> if (allowSearchNow) "${sr.modelUsed} [SEM BUSCA REAL]" else sr.modelUsed'
if old_tag in jb:
    jb = jb.replace(old_tag, new_tag, 1)

with open(jb_path, "w", encoding="utf-8") as f:
    f.write(jb)

with open(ma_path, "r", encoding="utf-8") as f:
    ma = f.read()
ma = re.sub(r"MARK 11\.\d+", "MARK 11.6", ma)
with open(ma_path, "w", encoding="utf-8") as f:
    f.write(ma)

with open(gr_path, "r", encoding="utf-8") as f:
    gr = f.read()
gr = re.sub(r"versionCode\s*=\s*\d+", "versionCode = 116", gr, count=1)
gr = re.sub(r'versionName\s*=\s*"[^"]+"', 'versionName = "11.6"', gr, count=1)
with open(gr_path, "w", encoding="utf-8") as f:
    f.write(gr)

subprocess.run(["git", "-C", repo, "add", "app/src/main/java/com/faixa/javisfull/JavisBrain.kt", "app/src/main/java/com/faixa/javisfull/MainActivity.kt", "app/build.gradle.kts"], check=True)
subprocess.run(["git", "-C", repo, "commit", "-m", "V11.6 corrige falso aviso sem conexao em conversa normal"], check=True)
subprocess.run(["git", "-C", repo, "push", "origin", "main"]git -C ~/luna-android-00_48 --no-pager log -n 2 --oneline
git -C ~/javis_completo --no-pager log -n 2 --oneline
grep -rnE "versionCode|versionName" ~/luna-android-00_48/app/build.gradle* ~/javis_completo/app/build.gradle* 2>/dev/null
find ~/luna-android-00_48/app/src ~/javis_completo/app/src -type f \( -name "*Brain*.kt" -o -name "*Updater*.kt" -o -name "*Api*.kt" -o -name "*Gemini*.kt" \) -exec grep -nH -E "gemini|3\.8|2\.5|503|404|releases|models" {} +
python3 -c '
for path, a, b in [
  ("/data/data/com.termux/files/home/luna-android-00_48/app/src/main/java/com/faixa/luna0048/HybridBrain.kt", 40, 66),
  ("/data/data/com.termux/files/home/luna-android-00_48/app/src/main/java/com/faixa/luna0048/HybridBrain.kt", 180, 328),
  ("/data/data/com.termux/files/home/luna-android-00_48/app/src/main/java/com/faixa/luna0048/SelfUpdater.kt", 155, 215),
  ("/data/data/com.termux/files/home/javis_completo/app/src/main/java/com/faixa/javisfull/SelfUpdater.kt", 225, 280),
]:
  print("=== " + path.split("/")[-2] + "/" + path.split("/")[-1] + f" ({a}-{b}) ===")
  lines = open(path).read().splitlines()
  for i in range(a, min(b, len(lines))+1):
    print(f"{i}: {lines[i-1]}")
'
git -C ~/luna-android-00_48 --no-pager log -n 2 --oneline && grep -nE "versionCode|versionName" ~/luna-android-00_48/app/build.gradle.kts && ls -lh /sdcard/00_APKS/
ls -d ~/javis* ~/luna* 2>/dev/null && git -C ~/javis_completo pull 2>/dev/null; grep -rnE "versionCode|versionName|gemini-|releases|apk|latest" ~/javis_completo/app/build.gradle.kts ~/javis_completo/app/src ~/javis_completo/.github 2>/dev/null | head -n 45
mensagem pronta, use o URL https://wa.me/?text=urlencodedtext
