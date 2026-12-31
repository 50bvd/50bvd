python3 - <<'PY'
import getpass, json, os, time, base64, urllib.request, urllib.error
API = os.environ.get("API", "https://api.github.com"); PAUSE = int(os.environ.get("PAUSE", "20"))
T = getpass.getpass("Token GitHub (saisie masquée) : ").strip()
B = "chore/uniformisation"; TITLE = "Uniform layout and conventions"; bad = []
SITE_CHANGELOG = "20b4dd066da8bd8d93a344268eac31f5a2f91c3b"
def api(m, p, d=None):
    q = urllib.request.Request(API + p, None if d is None else json.dumps(d).encode(), method=m, headers={
        "Authorization": "Bearer " + T, "Accept": "application/vnd.github+json", "User-Agent": "uniformisation"})
    for i in range(4):
        try:
            with urllib.request.urlopen(q, timeout=60) as r:
                b = r.read(); return r.status, json.loads(b) if b else {}
        except urllib.error.HTTPError as e:
            b = e.read()
            if e.code >= 500 and m == "GET" and i < 3: time.sleep(3); continue
            try: return e.code, json.loads(b)
            except ValueError: return e.code, {}
        except OSError as e:
            if m != "GET" or i == 3: return 0, {"message": str(e)}
            time.sleep(3)
def log(ok, msg, r=None):
    if not ok: bad.append(msg)
    print(("  OK     " if ok else "  ÉCHEC  ") + msg + ("" if ok or not r else f" (HTTP {r[0]} {r[1].get('message', '') if isinstance(r[1], dict) else ''})"), flush=True)
def tree(repo, c):
    s, d = api("GET", f"/repos/50bvd/{repo}/git/commits/{c}"); return d["tree"]["sha"] if s == 200 else None
def sha(repo, b):
    s, d = api("GET", f"/repos/50bvd/{repo}/git/ref/heads/{b}"); return d["object"]["sha"] if s == 200 else None
s, me = api("GET", "/user")
if s != 200 or me.get("login") != "50bvd": raise SystemExit(f"Token refusé ou mauvais compte (HTTP {s}). Rien n'a été modifié.")
CLIP, MMI, JEK, KMS, ME = "clipboardfilter", "mmi3g-green-menu-activator", "jekyll-infops-theme", "kmsact", "50bvd"
PLAN = {  # contenu attendu (arbre git), méthode de fusion, vérifications obligatoires
 ME:   ("007b311ef1cb489286ea92f4c068947250870a7f", "squash", []),
 JEK:  ("86ee84005a8786fcd72444e18fcfe611a1961df5", "squash", ["build", "Lint (shell, JavaScript)", "Analyze (JavaScript, Actions) (javascript-typescript)", "Analyze (JavaScript, Actions) (actions)"]),
 KMS:  ("75a2e5c47ab2ef88ebbdd1d3cc0a8730c4b77f9c", "merge", ["Build WPF (net48)"]),
 MMI:  ("4e8d446442ef304dfe874a57e497cf02d8479a28", "merge", ["ShellCheck", "Test"]),
 CLIP: ("b1e0240855e7f1ece5b501916b615a5acb5946d0", "merge", ["Test (ubuntu-latest)", "Test (windows-latest)", "Test (macos-latest)"])}
print("\n1. Branche dev de kmsact renommée en develop")
if sha(KMS, "develop"): log(True, "develop existe déjà")
else:
    r = api("POST", f"/repos/50bvd/{KMS}/branches/dev/rename", {"new_name": "develop"}); log(r[0] == 201, "dev -> develop", r)
print("\n2. Pull requests"); todo = {}; HEAD = {}
for repo, (want, how, need) in PLAN.items():
    head = sha(repo, B)
    s, l = api("GET", f"/repos/50bvd/{repo}/pulls?state=all&base=main&head=50bvd:{B}")
    if s != 200: log(False, f"{repo} : lecture des PR", (s, l)); continue
    if any(p["merged_at"] and tree(repo, p["head"]["sha"]) == want for p in l): log(True, f"{repo} : déjà fusionnée"); todo[repo] = None; continue
    if head is None or tree(repo, head) != want: log(False, f"{repo} : la branche a changé ({head}), je n'y touche pas"); continue
    HEAD[repo] = head
    o = [p for p in l if p["state"] == "open"]
    r = (201, o[0]) if o else api("POST", f"/repos/50bvd/{repo}/pulls", {"title": TITLE, "head": B, "base": "main",
        "body": "Same README layout, changelog format, guides, templates and pinned GitHub Actions as the other repositories."})
    log(r[0] == 201, f"{repo} : PR {r[1].get('html_url', '')}", r)
    if r[0] == 201: todo[repo] = r[1]["number"]
print("\n3. Attente des vérifications, puis fusion (30 min à 1 h 30, laisse tourner)")
done = {r for r, n in todo.items() if n is None}; wait = {r: n for r, n in todo.items() if n}; end = time.time() + 120 * 60
while wait and time.time() < end:
    for repo, n in list(wait.items()):
        how, need = PLAN[repo][1:]; want = HEAD[repo]
        s, d = api("GET", f"/repos/50bvd/{repo}/commits/{want}/check-runs?per_page=100")
        if s != 200: continue
        runs = d["check_runs"]; ko = [c["name"] for c in runs if c["status"] == "completed" and c["conclusion"] not in ("success", "neutral", "skipped")]
        if ko: log(False, f"{repo} : vérification en échec, PR laissée ouverte : {', '.join(ko)}"); del wait[repo]; continue
        if any(c["status"] != "completed" for c in runs) or not set(need) <= {c["name"] for c in runs}: continue
        s, p = api("GET", f"/repos/50bvd/{repo}/pulls/{n}")
        if s != 200 or p.get("mergeable") is None: continue
        r = api("PUT", f"/repos/50bvd/{repo}/pulls/{n}/merge", {"merge_method": how, "sha": want, "commit_title": f"{TITLE} (#{n})", "commit_message": ""})
        log(r[0] == 200, f"{repo} : PR n° {n} fusionnée dans main", r); del wait[repo]
        if r[0] == 200: done.add(repo)
    if wait: time.sleep(PAUSE)
for repo in wait: log(False, f"{repo} : vérifications trop longues, PR laissée ouverte (relance le script)")
print("\n4. develop remise à jour depuis main")
for repo in (KMS, CLIP, MMI):
    if repo not in done: print(f"  -      {repo} : ignoré, main n'est pas à jour"); continue
    r = api("POST", f"/repos/50bvd/{repo}/merges", {"base": "develop", "head": "main", "commit_message": "Merge main into develop"})
    log(r[0] in (201, 204), f"{repo} : main -> develop", r)
if JEK in done:  # changelog identique des deux côtés d'abord : la fusion n'a alors plus de conflit
    s, new = api("GET", f"/repos/50bvd/{JEK}/contents/CHANGELOG.md?ref=main"); s2, cur = api("GET", f"/repos/50bvd/{JEK}/contents/CHANGELOG.md?ref=site/perso")
    r = (s, new) if s != 200 else (s2, cur)
    if s == s2 == 200 and cur["sha"] != new["sha"]:
        if cur["sha"] == SITE_CHANGELOG: r = api("PUT", f"/repos/50bvd/{JEK}/contents/CHANGELOG.md", {"message": "docs: changelog format of main", "branch": "site/perso", "sha": cur["sha"], "content": new["content"].replace("\n", "")})
        else: r = (409, {"message": "CHANGELOG.md de site/perso modifié entre-temps"})
    if r[0] in (200, 201): r = api("POST", f"/repos/50bvd/{JEK}/merges", {"base": "site/perso", "head": "main", "commit_message": "Merge main into site/perso"})
    log(r[0] in (201, 204), f"{JEK} : main -> site/perso", r)
print("\n5. Protection des branches de kmsact et signalement privé des failles")
if KMS in done:
    s, l = api("GET", f"/repos/50bvd/{KMS}/rulesets"); have = {x["name"] for x in l} if s == 200 else None
    for f in ("main", "develop"):
        if have is None: log(False, "kmsact : lecture des protections", (s, l)); break
        if f + " protection" in have: log(True, f"{f} déjà protégée"); continue
        s2, c = api("GET", f"/repos/50bvd/{KMS}/contents/.github/rulesets/{f}.json?ref=main")
        r = api("POST", f"/repos/50bvd/{KMS}/rulesets", json.loads(base64.b64decode(c["content"]))) if s2 == 200 else (s2, c)
        log(r[0] == 201, f"{f} protégée", r)
r = api("PUT", f"/repos/50bvd/{KMS}/private-vulnerability-reporting"); log(r[0] == 204, "signalement privé activé", r)
print("\n6. Descriptions et topics")
META = {ME: ("Profile README: systems administration, Linux, Windows Server and Docker", ["profile-readme", "sysadmin", "linux", "windows-server", "docker"]),
 CLIP: ("Masks sensitive data (API keys, cards, IBAN, e-mails...) when you paste. Windows, macOS and Linux.", ["clipboard", "privacy", "security", "data-masking", "redaction", "rust", "tauri", "cross-platform"]),
 JEK: ("Jekyll theme for DevOps and SysOps blogs: interactive terminal, dark/light mode, search, GitHub Pages and Docker ready.", ["jekyll", "jekyll-theme", "github-pages", "devops", "sysops", "blog", "terminal", "docker"]),
 KMS: ("Windows and Office volume activation GUI (C# / WPF) for a KMS host you control", ["csharp", "dotnet", "wpf", "windows", "office", "kms"])}
for repo, (desc, top) in META.items():
    r = api("PATCH", f"/repos/50bvd/{repo}", {"description": desc}); log(r[0] == 200, f"{repo} : description", r)
    r = api("PUT", f"/repos/50bvd/{repo}/topics", {"names": top}); log(r[0] == 200, f"{repo} : topics", r)
print("\n7. Propositions Dependabot sans objet")
GONE = ("electron", "koffi", "typescript", "types/node", "undici", "fast-uri", "cross-spawn", "http-cache-semantics")  # retirés avec la 1.x
IN = {CLIP: ("upload-artifact-7.0.2", "download-artifact-8.0.2", "setup-node-7.2.0", "dependency-review-action-5.0.1", "codeql-action/init-4.39.7"), JEK: ("actions-c55967c727",)}  # déjà dans les PR fusionnées
for repo in (CLIP, JEK):
    if repo not in done: print(f"  -      {repo} : ignoré"); continue
    s, l = api("GET", f"/repos/50bvd/{repo}/pulls?state=open&per_page=100")
    if s != 200: log(False, f"{repo} : lecture des PR", (s, l)); continue
    for p in l:
        h = p["head"]["ref"]; old = repo == CLIP and "npm_and_yarn" in h and any(g in h for g in GONE)
        if p["user"]["login"] != "dependabot[bot]" or not (old or h.endswith(IN[repo])): continue
        r = api("PATCH", f"/repos/50bvd/{repo}/pulls/{p['number']}", {"state": "closed"}); log(r[0] == 200, f"{repo} : PR n° {p['number']} fermée ({h.split('/')[-1]})", r)
        if r[0] == 200 and sha(repo, h): r = api("DELETE", f"/repos/50bvd/{repo}/git/refs/heads/{h}"); r[0] in (204, 422) or log(False, f"{repo} : suppression de {h}", r)
print("\n8. Branches déjà fusionnées ou inutiles")
OLD = [(ME, "fix/workflow-metrics", "c19cda6175ae0d97785b008ed210368722d36063"), (KMS, "docs/readme", "113b72a7fdd359d96b60ae4664b10e3c3f7ae709"),
 (MMI, "docs/changelog-links", "365b1befe01a28e228e89d9d1e750c3d82cb6c5a"), (MMI, "docs/china-firmware", "6f4611688d15aa070bca63c1f2fa3bd2af7bb2d6"),
 (MMI, "fix/zip-et-preversions", "9826128e79a9e6e498faac51b22d58b6e13ef864"),
 (CLIP, "feature/gnome-shortcut-update-check", "8d610d670af3ed634022d58d7c10318ffd9cf174"), (CLIP, "fix/default-filter-false-positives", "1127c152379533a57e951e80824fbcf799ad30b4")]
OLD += [(r, B, HEAD.get(r)) for r in PLAN if r in done]
for repo, b, want in OLD:
    h = sha(repo, b)
    if h is None: log(True, f"{repo} : {b} déjà absente"); continue
    if want and h != want or not want and tree(repo, h) != PLAN[repo][0]: log(False, f"{repo} : {b} a changé, conservée"); continue
    r = api("DELETE", f"/repos/50bvd/{repo}/git/refs/heads/{b}"); log(r[0] == 204, f"{repo} : {b} supprimée", r)
print("\n" + ("TERMINÉ, tout est passé." if not bad else f"TERMINÉ avec {len(bad)} point(s) à revoir :\n  - " + "\n  - ".join(bad)))
PY
