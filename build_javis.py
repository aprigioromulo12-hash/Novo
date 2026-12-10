import io, json, re, subprocess, time, urllib.error, urllib.request, zipfile
from pathlib import Path

repo_dir = Path.home() / "javis_completo"
remote = subprocess.check_output(["git", "-C", str(repo_dir), "remote", "get-url", "origin"], text=True).strip()
sha = subprocess.check_output(["git", "-C", str(repo_dir), "rev-parse", "HEAD"], text=True).strip()

m = re.search(r"github\.com[:/]([^/]+)/([^/.]+)", remote)
owner, repo = m.group(1), m.group(2)

token = ""
tm = re.search(r"https://([^:@]+:)?([^@]+)@github\.com", remote)
if tm:
    token = tm.group(2)
else:
    cred = subprocess.run(
        ["git", "credential", "fill"],
        input="protocol=https\nhost=github.com\n\n",
        text=True, capture_output=True
    ).stdout
    for line in cred.splitlines():
        if line.startswith("password="):
            token = line.split("=", 1)[1].strip()

if not token:
    raise SystemExit("Token do GitHub nao encontrado.")

class NoRedir(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None

def api_get(url):
    req = urllib.request.Request(url, headers={
        "Authorization": f"Bearer {token}",
        "Accept": "application/vnd.github+json",
        "User-Agent": "JavisBuilder/4.0"
    })
    with urllib.request.urlopen(req, timeout=25) as r:
        return json.loads(r.read().decode("utf-8"))

def download_bin(url):
    opener = urllib.request.build_opener(NoRedir)
    req = urllib.request.Request(url, headers={
        "Authorization": f"Bearer {token}",
        "Accept": "application/vnd.github+json",
        "User-Agent": "JavisBuilder/4.0"
    })
    try:
        with opener.open(req, timeout=30) as r:
            return r.read()
    except urllib.error.HTTPError as e:
        if e.code in (301, 302, 303, 307, 308):
            loc = e.headers.get("Location")
            with urllib.request.urlopen(loc, timeout=90) as r2:
                return r2.read()
        raise

print(f"Aguardando build do commit {sha[:7]} em {owner}/{repo}...")
time.sleep(5)
run = None
for i in range(45):
    runs = api_get(f"https://api.github.com/repos/{owner}/{repo}/actions/runs?head_sha={sha}&per_page=5").get("workflow_runs", [])
    if runs:
        run = runs[0]
        st = run.get("status")
        conc = run.get("conclusion")
        print(f"[{i+1}] Status: {st} | Resultado: {conc}")
        if st == "completed":
            break
    else:
        print(f"[{i+1}] Aguardando fila do GitHub Actions...")
    time.sleep(8)

if not run or run.get("status") != "completed":
    raise SystemExit("Tempo limite aguardando o GitHub Actions.")

if run.get("conclusion") != "success":
    print("BUILD FALHOU! Lendo erro:")
    jobs = api_get(f"https://api.github.com/repos/{owner}/{repo}/actions/runs/{run['id']}/jobs").get("jobs", [])
    for j in jobs:
        if j.get("conclusion") == "failure":
            for s in j.get("steps", []):
                if s.get("conclusion") == "failure":
                    print(f"Etapa com erro: {s.get('name')}")
            try:
                log_txt = download_bin(f"https://api.github.com/repos/{owner}/{repo}/actions/jobs/{j['id']}/logs").decode("utf-8", errors="ignore")
                lines = [ln for ln in log_txt.splitlines() if ("e:" in ln or "ERROR" in ln or "FAILURE" in ln or "Unresolved" in ln)]
                print("\n".join(lines[-25:] if lines else log_txt.splitlines()[-30:]))
            except Exception as ex:
                print("Erro ao baixar log:", ex)
    raise SystemExit(1)

arts = api_get(f"https://api.github.com/repos/{owner}/{repo}/actions/runs/{run['id']}/artifacts").get("artifacts", [])
if not arts:
    raise SystemExit("Nenhum APK encontrado nos artefatos.")
art = next((a for a in arts if "Javis" in a.get("name", "")), arts[0])
print(f"Baixando {art['name']}...")
zbytes = download_bin(art["archive_download_url"])

out_dir = Path("/sdcard/Download/APKS_NOVOS")
try:
    out_dir.mkdir(parents=True, exist_ok=True)
    test_f = out_dir / ".ok"
    test_f.write_text("1")
    test_f.unlink()
except Exception:
    out_dir = Path.home() / "APKS_NOVOS"
    out_dir.mkdir(parents=True, exist_ok=True)

apk_path = out_dir / "JAVIS_ATUAL.apk"
with zipfile.ZipFile(io.BytesIO(zbytes)) as zf:
    apk_names = [n for n in zf.namelist() if n.endswith(".apk")]
    if not apk_names:
        raise SystemExit("ZIP sem arquivo .apk dentro.")
    apk_path.write_bytes(zf.read(apk_names[0]))

print(f"\nAPK PRONTO EM: {apk_path}")
print("Abra no Chrome do celular: http://127.0.0.1:8765/JAVIS_ATUAL.apk")
print("Para parar depois, aperte Ctrl+C no Termux.\n")
subprocess.run(["python3", "-m", "http.server", "8765", "-d", str(out_dir)])
