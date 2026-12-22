# shellcheck shell=bash
# security-scan.sh: a secret blocks and is not printed, a clean file passes, a new dependency warns, --base sees only added lines,
# a bad argument exits 2, one case per defect of the 0.16.0 review (SEC-SCAN-1 to 12) and one per limit closed after it
# (SEC-SCAN-13 to 19), and one per finding of the second round (SEC-SCAN-20 to 22: a path list in one argument, a credential
# in localStorage, five more shapes of the mask) and one per finding of the engineer who checked that round (SEC-SCAN-23 to 25:
# a named folder that gave no line, a full path below the folder, ?.setItem, a tokenizer and a count of model tokens, four
# more shapes of the mask and four defaults it must leave alone), and one per finding of the fourth round (SEC-SCAN-26 to 31,
# after the other runs: a folder of source named like build output, an app more than two folders down, a report line
# written by a dependency name, a named file with a colon in its name, a time limit that is no number, a cut inside a
# character). Every run is SECURITY_SCAN_TOOLS=none.
# The strings the scan looks for are put together here, so that this file holds none of them.
sec_d="$(mktemp -d)"
sec_k="AKIA""IOSFODNN7EXAMPLE"
sec_t='rejectUnauthorized'": false"
sec_z="Zq9x"  # part of every made-up secret below: it must never be printed
sec_y="Jw7k"  # the same for the shapes of SEC-SCAN-14
sec_x="Vb3n"  # and for those of SEC-SCAN-22
sec_u="Kd5m"  # and for those of SEC-SCAN-25
sec_e="NODE_TLS_REJECT_""UNAUTHORIZED=0"
sec_run() { sec_o="$(SECURITY_SCAN_TOOLS=none bash tools/security-scan.sh "$sec_d" "$@" 2>&1)"; sec_rc=$?; }
sec_has() { printf '%s\n' "$sec_o" | grep -qE -- "$1"; }
sec_fix() { printf '%s\n' "$sec_o" | grep -qF -- "$1"; }  # the same for a fixed text
mkdir -p "$sec_d/tests" "$sec_d/db" "$sec_d/sub" "$sec_d/desk" "$sec_d/.github/workflows"
printf 'export const k = "%s";\n' "$sec_k" > "$sec_d/bad.ts"; cp "$sec_d/bad.ts" "$sec_d/tests/bad.ts"
printf 'export const add = (a: number, b: number): number => a + b;\n' > "$sec_d/good.ts"
{ printf 'const db = { password: "%s", ssl: { %s } };\n' "$sec_z-Tr0ub4dor" "$sec_t"
  printf 'const u = { url: "postgres://app:%s@db.internal/prod", %s };\n' "$sec_z@p/w" "$sec_t"
  printf 'const h = { Authorization: "Bearer %s", %s };\n' "${sec_z}12345678" "$sec_t"
  printf 'const m = { k: "%s", auth: { pass: "%s" }, u: "http://x.example/?api_key=%s&v=1", %s };\n' "${sec_z}wJalrXUtnFEMI/K7MDENG""/bPxRfiCYEXAMPL" "$sec_z-pw" "${sec_z}77" "$sec_t"; } > "$sec_d/both.ts"
printf 'const o = { %s };\n' "$sec_t" | tee "$sec_d/sub/in.ts" "$sec_d/old.ts" > "$sec_d/db/20261222093000_add_customer_payment_tables.ts"
printf '{ "name": "d", "dependencies": { "electron": "^45.0.0", "expo": "~58.0.0" } }\n' > "$sec_d/desk/package.json"
printf '  [FuseV1Options.RunAsNode]: false,\n  [FuseV1Options.%s]: true,\n' GrantFileProtocolExtraPrivileges > "$sec_d/desk/forge.config.ts"
printf '{ "expo": { "updates": { "url": "https://u.example/x", "codeSigningCertificate": "./c.pem" } } }\n' > "$sec_d/desk/app.json"
printf '{ "ssl": { "%s": false } }\n' rejectUnauthorized > "$sec_d/desk/conf.json"
printf '%s=%s\n' "TAURI_SIGNING_""PRIVATE_KEY" dW50cnVzdGVkIGNvbW1lbnQ > "$sec_d/k.example"
printf '%s=path-to-your-key-file\n' "TAURI_SIGNING_""PRIVATE_KEY" > "$sec_d/.env.example"
sec_w='on: push\npermissions:\n  contents: read\nconcurrency:\n  group: ci-${{ github.event.pull_request.head.ref }}\njobs:\n  a:\n    runs-on: ubuntu-latest\n    steps:\n      - name: Release ${{ github.event.release.name }}\n'
printf '%b        run: echo ok\n' "$sec_w" > "$sec_d/.github/workflows/ci.yml"
printf '%b        run: echo "${{ github.event.pull_request.title }}"\n' "$sec_w" > "$sec_d/.github/workflows/bad.yml"
sec_c() { printf '{\n  "productName": "%s",\n  "plugins": {\n    "updater": {\n%b      "endpoints": ["https://u.example/l.json"]\n    }\n  },\n  "app": { "security": { "csp": "default-src" } }\n}\n' "$1" "$2"; }
mkdir "$sec_d/a" "$sec_d/b"; sec_c x '      "pubkey": "k",\n' > "$sec_d/a/tauri.conf.json"; sec_c x '' > "$sec_d/b/tauri.conf.json"
printf '{\n  "name": "x",\n  "dependencies": {\n    "zod": "^4.0.0"\n  }\n}\n' > "$sec_d/package.json"
printf 'const a = 1;\nconst b = 2;\nconst c = 3;\nconst d = 4;\n' > "$sec_d/hunk.tsx"
# SEC-SCAN-13: AsyncStorage, a flag and design tokens against a credential, a call that runs over four lines, and a line
# with two calls where the second one stores the credential under a quoted property name
{ printf "await AsyncStorage.setItem('pushTokenAsked', '1');\nawait AsyncStorage.setItem('theme', JSON.stringify(tokens.dark));\n"
  printf "await AsyncStorage.setItem('token', token);\nawait AsyncStorage.setItem(\n  'refreshToken',\n  refreshToken,\n);\n"
  printf "await AsyncStorage.setItem('a', '1'); await AsyncStorage.setItem('k', JSON.stringify({ \"jwt\": j }));\n"; } > "$sec_d/desk/store.ts"
# SEC-SCAN-14: the five shapes the mask did not know, and a secret under the bare name key (it must stay hidden after SEC-SCAN-15)
{ printf 'const a = { credentials: "svc:%s", %s };\n' "${sec_y}1pw" "$sec_t"
  printf 'const b = { headers: { Authorization: "Token %s", Cookie: "session=%s" }, %s };\n' "${sec_y}2tok" "${sec_y}3sid" "$sec_t"
  printf 'const c = { dsn: "app:%s@tcp(db:3306)/x", cmd: "curl -u admin:%s https://x.example", %s };\n' "${sec_y}4pw" "${sec_y}5pw" "$sec_t"
  printf 'const d = { key: "%s", %s };\n' "${sec_y}6key" "$sec_t"
  printf 'const e = { u: "https://x.example/b?sig=%s", pwd: p, %s };\n' "${sec_y}7sig" "$sec_t"; } > "$sec_d/mask.ts"  # SEC-SCAN-19
# SEC-SCAN-15: harmless text the mask used to hide
{ printf 'const a = <li key="row" dangerouslySetInnerHTML={x} />;\n'
  printf 'const b = { reg: process.env.npm_config_registry, p: "src/Components/UserProfileCard2/AccountSettingsPanel3/IndexView", %s };\n' "$sec_t"; } > "$sec_d/over.tsx"
printf 'KEYS_DIR=/etc/keys %s node x.js\n' "$sec_e" > "$sec_d/over.sh"
# SEC-SCAN-16: two configs to rename after the commit (r: the updater key was never there; k: the change deletes it)
mkdir "$sec_d/r" "$sec_d/k"; sec_c r1 '' > "$sec_d/r/tauri.conf.json"; sec_c k1 '      "pubkey": "k",\n' > "$sec_d/k/tauri.conf.json"
# (m: moved with plain mv, so git has a deleted file and an untracked one; a line rule must see only the line the change adds)
mkdir "$sec_d/m"; sec_c m1 '' > "$sec_d/m/tauri.conf.json"; printf 'const a = 1;\nconst o = { %s };\nconst b = 2;\nconst c = 3;\n' "$sec_t" > "$sec_d/m/x.ts"
# SEC-SCAN-17: Next.js modules that read a server variable: bare, guarded by server-only, and a client file
mkdir "$sec_d/web"; printf 'export default {};\n' > "$sec_d/web/next.config.ts"
printf 'export const u = process.env.DATABASE_URL;\n' > "$sec_d/web/a.ts"
printf 'import "server-only";\nexport const u = process.env.DATABASE_URL;\n' > "$sec_d/web/b.ts"
printf '"use client";\nexport const u = process.env.API_TOKEN;\n' > "$sec_d/web/c.tsx"
# SEC-SCAN-18: paths the scan never reads, and a binary file (.next: left out with and without git; for dist see SEC-SCAN-26)
mkdir "$sec_d/.next"; printf 'const o = { %s };\n' "$sec_t" | tee "$sec_d/.next/app.js" "$sec_d/icon.svg" > "$sec_d/bun.lock"; printf 'PNG\000 %s\n' "$sec_t" > "$sec_d/logo.bin"
# SEC-SCAN-21: a credential in localStorage or sessionStorage (lines 1, 4 and 8), two flags and design tokens
{ printf 'localStorage.setItem("token", token);\nlocalStorage.setItem("tokenExpired", "1");\nlocalStorage.setItem("hasSeenTokenIntro", "true");\n'
  printf 'sessionStorage.setItem(\n  "auth",\n  JSON.stringify({ refreshToken }),\n);\n'
  printf 'localStorage.setItem("theme", JSON.stringify(tokens.dark)); window.localStorage.setItem(K, session.apiKey);\n'; } > "$sec_d/web/store.ts"
# SEC-SCAN-22: secrets under otp, pin, jwt, salt and a name that ends in one, the default of an environment variable, a
# signature in a URL, and a cookie under a name that starts with one of the new words (it was masked before them)
{ printf 'const a = { otp: "%s", pin: "%s", %s };\n' "${sec_x}1-482913" "${sec_x}2-4821" "$sec_t"
  printf 'const b = { jwt: "%s", salt: "%s", userPin: "%s", %s };\n' "${sec_x}3.abc.def" "${sec_x}4-abcdefgh" "${sec_x}5-9911" "$sec_t"
  printf 'const c = { k: process.env.JWT_SECRET || "%s", l: process.env["DB_PASSWORD"] ?? "%s", %s };\n' "${sec_x}6-dev-secret" "${sec_x}7-hunter2" "$sec_t"
  printf 'const d = { u: "https://b.example/k?X-Amz-Signature=%s&X-Amz-Expires=60", jwtCookie: "sid=%s", %s };\n' "${sec_x}eightabcdefabcdef" "${sec_x}9abcdef" "$sec_t"
  printf 'const e = { t: getenv("API_TOKEN", "%s"), %s };\n' "${sec_x}10-tok" "$sec_t"; } > "$sec_d/mask2.ts"
# and harmless text under the same names, which must stay as it is
{ printf 'const a = { pin: "top", spin: "fast-1234", shipping: "express-2024", v: { pin: "1.2.3" }, %s };\n' "$sec_t"
  printf 'const b = { m: process.env.AUTH_MODE || "jwt", p: process.env.PORT || "3000-default", s: process.env.SORT_KEY || "name", %s };\n' "$sec_t"
  printf 'const c = { u: "https://x.example/doc?signature=true", saltRounds: "12-rounds", otp: "sms", t: typeof salt === "string", %s };\n' "$sec_t"; } > "$sec_d/over2.ts"
# SEC-SCAN-23: folders that give no line (an empty one, one with a binary file only, one that git ignores)
mkdir "$sec_d/emptyd" "$sec_d/bind" "$sec_d/ign"; printf 'PNG\000 %s\n' "$sec_t" > "$sec_d/bind/logo.bin"
printf 'const o = { %s };\n' "$sec_t" > "$sec_d/ign/in.ts"; printf 'ign/\n' > "$sec_d/.gitignore"
# SEC-SCAN-24: ?.setItem, and a tokenizer and counts of model tokens, which are no credential (web: WARN, Expo: BLOCK)
{ printf 'localStorage?.setItem("accessToken", t);\nlocalStorage.setItem("draft", JSON.stringify(tokenizer.encode(text)));\n'
  printf 'sessionStorage.setItem("usage", JSON.stringify({ inputTokens, outputTokens, maxTokens }));\n'; } > "$sec_d/web/store2.ts"
{ printf "await AsyncStorage.setItem('usage', JSON.stringify({ inputTokens, outputTokens }));\n"
  printf "await AsyncStorage.setItem('draft', JSON.stringify(tokenizer.encode(text)));\nawait AsyncStorage.setItem('tokens', JSON.stringify(tokens));\n"; } > "$sec_d/desk/store2.ts"
# SEC-SCAN-25: pinCode and otp_code, the default of an environment variable after "!" or "as string)", a variable whose
# last word is PIN; and the defaults of settings, a signature that is a word and names that only hold pin, which must stay
{ printf 'const a = { pinCode: "%s", otp_code: "%s", %s };\n' "${sec_u}1-4821" "${sec_u}2-482913" "$sec_t"
  printf 'const b = { k: (process.env.JWT_SECRET as string) || "%s", l: process.env.DB_PASS! ?? "%s", m: process.env.ADMIN_PIN || "%s", %s };\n' "${sec_u}3-dev" "${sec_u}4-hunter2" "${sec_u}5-4821" "$sec_t"; } > "$sec_d/mask3.ts"
{ printf 'const a = { e: process.env.JWT_EXPIRES_IN || "3600", c: process.env.COOKIE_MAX_AGE || "86400", p: process.env.AUTH_PORT ?? "8081", %s };\n' "$sec_t"
  printf 'const b = { u: "/docs?signature=required&x=1", spinCode: "x-12345", pinCode: "top", %s };\n' "$sec_t"; } > "$sec_d/over3.ts"
sec_git=0
if command -v git >/dev/null 2>&1; then
  sec_git=1; sec_g() { git -C "$sec_d" -c user.name=check -c user.email=check@example.invalid -c commit.gpgsign=false "$@"; }
  sec_g init -q
  sec_run --base HEAD old.ts
  { [ "$sec_rc" = 1 ] && sec_has '^BLOCK tls-unverified old.ts:1: '; } || bad "security-scan --base HEAD must scan everything in a repo with no commit (SEC-SCAN-6)"
  sec_g add -A && sec_g commit -q -m base && sec_g config diff.interHunkContext 3
  sec_run ign; { [ "$sec_rc" = 3 ] && sec_has '^SKIP ign: never scanned, a folder with no line to read' && ! sec_has '^BLOCK'; } || bad "security-scan: a named folder that git ignores is not read: it must print SKIP and exit 3, not pass in silence (SEC-SCAN-23)"
  sec_run ign/in.ts; { [ "$sec_rc" = 1 ] && sec_has '^BLOCK tls-unverified ign/in.ts:1: '; } || bad "security-scan: a named file is read also when git ignores it (SEC-SCAN-23)"
fi
# one run over the files that must be reported (old.ts is committed by now: a file list reads the whole file all the same)
sec_l="old.ts bad.ts tests/bad.ts both.ts db/20261222093000_add_customer_payment_tables.ts sub nope.ts desk/forge.config.ts desk/app.json desk/conf.json k.example .github/workflows/bad.yml desk/store.ts mask.ts over.tsx over.sh web .next/app.js icon.svg bun.lock logo.bin mask2.ts over2.ts desk/store2.ts mask3.ts over3.ts"
# shellcheck disable=SC2086
sec_run $sec_l
{ [ "$sec_rc" = 1 ] && sec_has '^BLOCK provider-key bad.ts:1: '; } || bad "security-scan missed a provider key"
sec_has 'IOSFODNN7' && bad "security-scan printed the secret it matched"
sec_has '^WARN provider-key tests/bad.ts:1: ' || bad "security-scan must warn, not block, in a test file"
sec_has '^BLOCK tls-unverified old.ts:1: ' || bad "security-scan with a file list must read the whole file"
{ sec_has '^BLOCK tls-unverified both.ts:1: \[redacted\] this line also matched a secret rule$' && sec_has '^BLOCK tls-unverified both.ts:2: .*app:\[redacted\]@db\.internal' && sec_has '^BLOCK tls-unverified both.ts:3: .*Bearer \[redacted\]"' && sec_has '^BLOCK tls-unverified both.ts:4: .*k: "\[redacted\]".*pass: "\[redacted\]".*api_key=\[redacted\]&v=1' && ! sec_has "$sec_z"; } || bad "security-scan printed a secret on a line that another rule matched (SEC-SCAN-1)"
sec_has '^BLOCK tls-unverified db/20261222093000_add_customer_payment_tables.ts:1: ' || bad "security-scan masked a file path (SEC-SCAN-3)"
{ sec_has '^BLOCK tls-unverified sub/in.ts:1: ' && sec_has '^SKIP nope.ts: no such file$'; } || bad "security-scan dropped a folder or a missing path of the file list in silence (SEC-SCAN-4)"
{ sec_has '^BLOCK tls-unverified desk/conf.json:1: ' && sec_has '^WARN electron-fuse desk/forge.config.ts:2: ' && sec_has '^WARN expo-update-signing desk/app.json:1: '; } || bad "security-scan missed a quoted key, the file-protocol fuse or a missing codeSigningMetadata (SEC-SCAN-9)"
{ sec_has '^BLOCK tauri-signing-key k.example:1: ' && sec_has '^BLOCK workflow-injection .github/workflows/bad.yml:11: '; } || bad "security-scan must still block a signing key in an example file and an event value inside run:"
{ sec_has '^BLOCK expo-asyncstorage-secret desk/store.ts:3: ' && sec_has "^BLOCK expo-asyncstorage-secret desk/store.ts:4: .*'refreshToken', refreshToken" && sec_has '^BLOCK expo-asyncstorage-secret desk/store.ts:8: ' && ! sec_has 'desk/store.ts:[12]: '; } || bad "security-scan: expo-asyncstorage-secret must block a stored credential, also over several lines or in the second call of a line, and pass a flag and design tokens (SEC-SCAN-13)"
{ sec_has '^BLOCK tls-unverified mask.ts:1: .*credentials: "\[redacted\]"' && sec_has '^BLOCK tls-unverified mask.ts:2: .*Authorization: "Token \[redacted\]", Cookie: "\[redacted\]"' && sec_has '^BLOCK tls-unverified mask.ts:3: .*"app:\[redacted\]@tcp\(db:3306\)/x", cmd: "curl -u admin:\[redacted\] https' && sec_has '^BLOCK tls-unverified mask.ts:4: .*key: "\[redacted\]"' && ! sec_has "$sec_y"; } || bad "security-scan printed a credentials value, an Authorization Token, a cookie, a DSN password, a curl -u password or a secret under key (SEC-SCAN-14)"
{ sec_has '^WARN inner-html over.tsx:1: const a = <li key="row" ' && sec_has '^BLOCK tls-unverified over.tsx:2: .*npm_config_registry, p: "src/Components/UserProfileCard2/AccountSettingsPanel3/IndexView"' && sec_has '^BLOCK tls-unverified over.sh:1: KEYS_DIR=/etc/keys '; } || bad "security-scan masked key=\"row\", an npm_config_ variable, a path of words or KEYS_DIR= (SEC-SCAN-15)"
{ sec_has '^WARN next-server-only web/a.ts:1: ' && ! sec_has 'next-server-only web/(b\.ts|c\.tsx)' && sec_has '^WARN next-client-env web/c.tsx:2: '; } || bad "security-scan: next-server-only is for a module that reads a server variable with no server-only import and is not a client file (SEC-SCAN-17)"
{ grep -q "xargs -0 grep -l -e 'server-only'" tools/security-scan.sh && ! grep -q "grep -q 'server-only' \"\$f\"" tools/security-scan.sh; } || bad "security-scan: next-server-only must ask one grep for all files, not start programs per file (SEC-SCAN-17)"
{ sec_has '^SKIP \.next/app\.js: never scanned, below \.next/' && sec_has '^SKIP icon.svg: never scanned, a .svg file$' && sec_has '^SKIP bun.lock: never scanned, a lockfile$' && sec_has '^SKIP logo.bin: never scanned, a binary file' && ! sec_has '(BLOCK|WARN) [a-z-]+ (\.next/app\.js|icon.svg|bun.lock|logo.bin):'; } || bad "security-scan gave no SKIP line for a named path it never reads, or read one (SEC-SCAN-18)"
{ sec_has '^WARN web-storage-secret web/store.ts:1: ' && sec_has '^WARN web-storage-secret web/store.ts:4: sessionStorage.setItem\( "auth", JSON.stringify\(\{ refreshToken \}\), \);' && sec_has '^WARN web-storage-secret web/store.ts:8: ' && ! sec_has 'web/store.ts:[23]: ' && ! sec_has '^BLOCK web-storage-secret'; } || bad "security-scan: web-storage-secret must warn (not block) about a credential in localStorage or sessionStorage, also over several lines or in the second call of a line, and pass tokenExpired, hasSeenTokenIntro and design tokens (SEC-SCAN-21)"
{ sec_has '^BLOCK tls-unverified mask2.ts:1: const a = \{ otp: "\[redacted\]", pin: "\[redacted\]", ' && sec_has '^BLOCK tls-unverified mask2.ts:2: const b = \{ jwt: "\[redacted\]", salt: "\[redacted\]", userPin: "\[redacted\]", ' && sec_fix 'mask2.ts:3: const c = { k: process.env.JWT_SECRET || "[redacted]", l: process.env["DB_PASSWORD"] ?? "[redacted]", ' && sec_fix 'mask2.ts:4: const d = { u: "https://b.example/k?X-Amz-Signature=[redacted]&X-Amz-Expires=60", jwtCookie: "[redacted]", ' && sec_fix 'mask2.ts:5: const e = { t: getenv("API_TOKEN", "[redacted]"), ' && ! sec_has "$sec_x"; } || bad "security-scan printed a secret under otp, pin, jwt, salt or userPin, the default of an environment variable with a secret name, the value of X-Amz-Signature= or a cookie under jwtCookie (SEC-SCAN-22)"
{ sec_fix 'over2.ts:1: const a = { pin: "top", spin: "fast-1234", shipping: "express-2024", v: { pin: "1.2.3" }, ' && sec_fix 'over2.ts:2: const b = { m: process.env.AUTH_MODE || "jwt", p: process.env.PORT || "3000-default", s: process.env.SORT_KEY || "name", ' && sec_fix 'over2.ts:3: const c = { u: "https://x.example/doc?signature=true", saltRounds: "12-rounds", otp: "sms", t: typeof salt === "string", '; } || bad "security-scan masked a text with no digit or a version under pin, otp or salt, a name that only holds pin (spin, shipping), saltRounds, the default of AUTH_MODE, PORT or SORT_KEY, or signature=true (SEC-SCAN-22)"
{ sec_has '^WARN web-storage-secret web/store2.ts:1: ' && ! sec_has 'web/store2.ts:[23]: ' && sec_has '^BLOCK expo-asyncstorage-secret desk/store2.ts:3: ' && ! sec_has 'desk/store2.ts:[12]: '; } || bad "security-scan: a credential stored through localStorage?.setItem must warn, and a tokenizer or a count of model tokens (inputTokens, maxTokens) is no credential, in web storage and in AsyncStorage (SEC-SCAN-24)"
{ sec_fix 'mask3.ts:1: const a = { pinCode: "[redacted]", otp_code: "[redacted]", ' && sec_fix 'mask3.ts:2: const b = { k: (process.env.JWT_SECRET as string) || "[redacted]", l: process.env.DB_PASS! ?? "[redacted]", m: process.env.ADMIN_PIN || "[redacted]", ' && ! sec_has "$sec_u"; } || bad "security-scan printed a secret under pinCode or otp_code, or the default of an environment variable after ! or \"as string)\" or of one whose last word is PIN (SEC-SCAN-25)"
{ sec_fix 'over3.ts:1: const a = { e: process.env.JWT_EXPIRES_IN || "3600", c: process.env.COOKIE_MAX_AGE || "86400", p: process.env.AUTH_PORT ?? "8081", ' && sec_fix 'over3.ts:2: const b = { u: "/docs?signature=required&x=1", spinCode: "x-12345", pinCode: "top", '; } || bad "security-scan masked the default of a setting (JWT_EXPIRES_IN, COOKIE_MAX_AGE, AUTH_PORT), ?signature=required, spinCode or pinCode: \"top\" (SEC-SCAN-25)"
# SEC-SCAN-19, the same output on Linux as on macOS: every other awk on this machine prints the same lines, and the
# things that differed there stay out (a \/ inside brackets in an awk regex, grep --exclude-dir, find output not sorted, and
# pwd beside pw in the names of the mask: mawk then found the later name of a line first and left the value of the earlier one)
{ sec_has '^BLOCK tls-unverified mask.ts:5: .*sig=\[redacted\]", pwd: p' && ! sec_has "${sec_y}7"; } || bad "security-scan printed the value of sig= on a line that has pwd: after it, as mawk did (SEC-SCAN-19)"
sec_w="$(mktemp -d)"; sec_v="$sec_o"
for sec_a in gawk mawk "busybox awk"; do
  command -v "${sec_a%% *}" >/dev/null 2>&1 || continue
  printf '#!/bin/sh\nexec %s "$@"\n' "$sec_a" > "$sec_w/awk"; chmod +x "$sec_w/awk"
  # shellcheck disable=SC2086
  [ "$(PATH="$sec_w:$PATH" SECURITY_SCAN_TOOLS=none bash tools/security-scan.sh "$sec_d" $sec_l 2>&1)" = "$sec_v" ] || bad "security-scan prints other lines under $sec_a than under the awk of this machine (SEC-SCAN-19)"
done
rm -rf "$sec_w"
[ "$(grep -cE '\[[^]]*\\/[^]]*\]|--exclude-dir' tools/security-scan.sh)" = 0 ] || bad "security-scan: no \\/ inside brackets in an awk regex and no grep --exclude-dir: busybox reads them another way (SEC-SCAN-19)"
grep -q ' N = "(pass|pw|secret|' tools/security-scan.sh || bad "security-scan: the names of the mask have pw and no pwd, mawk gives a later match for (pwd|pw) before a loop (SEC-SCAN-19)"
sec_p="$(sed -n 's/.* N = "(\([^"]*\))".*/\1/p' tools/security-scan.sh | sed 's/sess(ion)?_?id/sess/' | tr '|' '\n' | awk '{ w[NR] = $0 } END { for (i = 1; i <= NR; i++) for (j = 1; j <= NR; j++) if (i != j && index(w[j], w[i]) == 1) printf "%s starts %s. ", w[i], w[j]; if (NR < 10) printf "the list N was not found. " }')"
[ -z "$sec_p" ] || bad "security-scan: no name of the mask may be the start of another one, mawk then gives a later match (SEC-SCAN-19, 22): $sec_p"
grep -q '^walk() .*| sort; }$' tools/security-scan.sh || bad "security-scan: walk must sort the names find gives, the order differs between file systems (SEC-SCAN-19)"
# one run over the files that must pass
sec_run good.ts .env.example .github/workflows/ci.yml
sec_has 'tauri-signing-key' && bad "security-scan blocked a placeholder in an example file (SEC-SCAN-7)"
sec_has 'workflow-injection' && bad "security-scan blocked a workflow key that no shell reads (SEC-SCAN-8)"
{ [ "$sec_rc" = 0 ] && printf '%s\n' "$sec_o" | tail -1 | grep -q '^security-scan: 0 blocking, 0 warnings$'; } || bad "security-scan flagged a clean file"
# SEC-SCAN-20: a path list in one argument (what "$FILES", or an unquoted $FILES from zsh, gives) is one path per line, and
# is cut at spaces when the line names nothing; a run that was given paths and read none of them exits 3, not 0
sec_run "$(printf 'old.ts\ngood.ts')"; { [ "$sec_rc" = 1 ] && sec_has '^BLOCK tls-unverified old.ts:1: ' && ! sec_has '^SKIP [a-z.]*ts'; } || bad "security-scan: a path list given as one argument, one path per line, must be read (SEC-SCAN-20)"
sec_run "old.ts good.ts"; { [ "$sec_rc" = 1 ] && sec_has '^BLOCK tls-unverified old.ts:1: ' && ! sec_has '^SKIP [a-z. ]*ts'; } || bad "security-scan: a path list given as one argument with spaces between the paths must be read (SEC-SCAN-20)"
sec_run src/old.ts; { [ "$sec_rc" = 3 ] && sec_has '^SKIP src/old.ts: no such file$' && sec_has '^security-scan: none of the 1 given paths was read' && printf '%s\n' "$sec_o" | tail -1 | grep -q '^security-scan: 0 blocking, 0 warnings$'; } || bad "security-scan: given paths of which none is there must exit 3 and say that nothing was checked, with the last line unchanged (SEC-SCAN-20)"
sec_run .next/app.js icon.svg; [ "$sec_rc" = 3 ] || bad "security-scan: given paths that are all left out must exit 3 (SEC-SCAN-20)"
sec_run ""; [ "$sec_rc" = 3 ] || bad "security-scan: an empty path list must exit 3: nothing was read (SEC-SCAN-20)"
sec_run nope.ts good.ts; { [ "$sec_rc" = 0 ] && sec_has '^SKIP nope.ts: no such file$'; } || bad "security-scan: one path read and one missing is exit 0 with a SKIP line (SEC-SCAN-20)"
# SEC-SCAN-23: a named folder that gave no line is not a pass, and a full path below the folder is read
sec_run emptyd bind; { [ "$sec_rc" = 3 ] && sec_has '^SKIP emptyd: never scanned, a folder with no line to read' && sec_has '^SKIP bind: never scanned, a folder with no line to read' && sec_has '^security-scan: none of the 2 given paths was read'; } || bad "security-scan: a named folder that is empty or holds a binary file only must print SKIP, and exit 3 when nothing else was read (SEC-SCAN-23)"
sec_run emptyd good.ts; { [ "$sec_rc" = 0 ] && sec_has '^SKIP emptyd: never scanned, a folder with no line to read'; } || bad "security-scan: an empty folder beside a clean file is exit 0 with a SKIP line (SEC-SCAN-23)"
sec_run sub; { [ "$sec_rc" = 1 ] && ! sec_has '^SKIP sub'; } || bad "security-scan: a named folder that was read has no SKIP line (SEC-SCAN-23)"
sec_run "$sec_d/old.ts"; { [ "$sec_rc" = 1 ] && sec_has '^BLOCK tls-unverified old.ts:1: '; } || bad "security-scan: a full path below the folder must be read under its relative name (SEC-SCAN-23)"
sec_run /nowhere/old.ts; [ "$sec_rc" = 2 ] || bad "security-scan: a full path outside the folder must exit 2 (SEC-SCAN-23)"
sec_run web/store.ts; { [ "$sec_rc" = 0 ] && printf '%s\n' "$sec_o" | tail -1 | grep -q '^security-scan: 0 blocking, 3 warnings$'; } || bad "security-scan: web-storage-secret alone is 3 warnings and exit 0 (SEC-SCAN-21)"
if [ "$sec_git" = 1 ]; then
  printf '{\n  "name": "x",\n  "dependencies": {\n    "left-pad": "1.3.0",\n    "zod": "^4.0.0"\n  }\n}\n' > "$sec_d/package.json"
  printf 'export const next = 1;\n' >> "$sec_d/old.ts"
  printf 'const a = 1;\nconst b = 2;\nconst one = <p dangerouslySetInnerHTML={x} />;\nconst c = 3;\nconst d = 4;\nconst two = <p dangerouslySetInnerHTML={y} />;\n' > "$sec_d/hunk.tsx"
  sec_c x '' > "$sec_d/a/tauri.conf.json"; sec_c y '' > "$sec_d/b/tauri.conf.json"  # a: the change deletes the key; b: it was never there
  : > "$sec_d/we\"ird.ts"; : > "$sec_d/co:lon.ts"
  mkdir "$sec_d/r2" "$sec_d/k2"; sec_g mv r/tauri.conf.json r2/tauri.conf.json; sec_g mv k/tauri.conf.json k2/tauri.conf.json; sec_c k1 '' > "$sec_d/k2/tauri.conf.json"
  mkdir "$sec_d/m2"; mv "$sec_d/m/tauri.conf.json" "$sec_d/m/x.ts" "$sec_d/m2/"; printf 'const two = <p dangerouslySetInnerHTML={y} />;\n' >> "$sec_d/m2/x.ts"
  sec_i="$(sec_g ls-files -s | cksum) $(find "$sec_d/.git/objects" -type f | wc -l)"
  sec_run --base HEAD
  sec_has '^WARN new-dependency package.json:4: ' || bad "security-scan did not warn about a new dependency"
  sec_has 'zod' && bad "security-scan reported a dependency that was already there"
  sec_has 'old\.ts|bad\.ts' && bad "security-scan --base reported a line the change did not add"
  { [ "$sec_rc" = 1 ] && sec_has '^BLOCK tauri-updater a/tauri.conf.json:4: ' && sec_has '^WARN tauri-updater b/tauri.conf.json:4: '; } || bad "security-scan --base: a whole-file hit is BLOCK when the change made it and WARN when the base had it (SEC-SCAN-2)"
  { sec_has '^WARN tauri-updater r2/tauri.conf.json:4: ' && sec_has '^BLOCK tauri-updater k2/tauri.conf.json:4: '; } || bad "security-scan --base: after a rename a whole-file hit the file already had is WARN, and one the change made is BLOCK (SEC-SCAN-16)"
  { sec_has '^WARN tauri-updater m2/tauri.conf.json:4: ' && sec_has '^WARN inner-html m2/x.ts:5: ' && ! sec_has 'm2/x.ts:2: '; } || bad "security-scan --base: a file moved with plain mv (deleted and untracked) must be read as renamed: its old hits are WARN and its old lines are not scanned (SEC-SCAN-16)"
  [ "$sec_i" = "$(sec_g ls-files -s | cksum) $(find "$sec_d/.git/objects" -type f | wc -l)" ] || bad "security-scan --base wrote to the repository it scans: the entries of the index or the number of objects changed (SEC-SCAN-16)"
  { sec_has '^WARN unscanned-file "we\\"ird.ts":0: ' && sec_has '^WARN unscanned-file co:lon.ts:0: '; } || bad "security-scan passed over a file name with a quote or a colon in silence (SEC-SCAN-5)"
  { sec_has '^WARN inner-html hunk.tsx:3: ' && sec_has '^WARN inner-html hunk.tsx:6: '; } || bad "security-scan --base gave a wrong line number with diff.interHunkContext set (SEC-SCAN-12)"
  sec_run --base HEAD r2; sec_has '^WARN tauri-updater r2/tauri.conf.json:4: ' || bad "security-scan --base with a path: a renamed file must still be paired with its old name (SEC-SCAN-16)"
  sec_run --base no-such-ref; [ "$sec_rc" = 2 ] || bad "security-scan: a --base ref that does not exist must exit 2"
fi
sec_run --base; [ "$sec_rc" = 2 ] || bad "security-scan: --base without a ref must exit 2"
sec_run --frob; [ "$sec_rc" = 2 ] || bad "security-scan: an unknown option must exit 2"
SECURITY_SCAN_TOOLS=none bash tools/security-scan.sh "$sec_d/none" >/dev/null 2>&1; [ $? = 2 ] || bad "security-scan: a missing folder must exit 2"
# --- the fourth round (SEC-SCAN-26 to 31): each on its own small folder under $sec_n. sec_at <folder> [args]: one run.
# GIT_CEILING_DIRECTORIES keeps git from finding a repo above the sample folder, so "plain" has no git wherever /tmp lies.
sec_n="$(mktemp -d)"; sec_n="$(cd "$sec_n" && pwd -P)"
sec_at() { sec_o="$(GIT_CEILING_DIRECTORIES="$sec_n" SECURITY_SCAN_TOOLS=none bash tools/security-scan.sh "$@" 2>&1)"; sec_rc=$?; }
# sec_deep <folder>: an Electron app, a Next.js app and an Expo app, each three folders down (SEC-SCAN-27)
sec_deep() {
  mkdir -p "$1/apps/desktop/shell/src" "$1/apps/web/admin" "$1/packages/mobile/app/src"
  printf '{ "name": "d", "dependencies": { "electron": "^45.0.0" } }\n' > "$1/apps/desktop/shell/package.json"
  printf 'new BrowserWindow({ webPreferences: { nodeIntegration: true } });\n' > "$1/apps/desktop/shell/src/main.ts"
  printf 'export default { experimental: { serverActions: { allowedOrigins: ["*"] } } };\n' > "$1/apps/web/admin/next.config.ts"
  printf '{ "name": "m", "dependencies": { "expo": "~58.0.0" } }\n' > "$1/packages/mobile/app/package.json"
  printf 'await AsyncStorage.setItem("authToken", token);\n' > "$1/packages/mobile/app/src/a.ts"
}
sec_deep_ok() { sec_has '^BLOCK electron-webprefs apps/desktop/shell/src/main.ts:1: ' && sec_has '^BLOCK next-allowed-origins apps/web/admin/next.config.ts:1: ' && sec_has '^BLOCK expo-asyncstorage-secret packages/mobile/app/src/a.ts:1: '; }
# SEC-SCAN-26, no git: a folder named dist, build, coverage or target is left out by its name, and one SKIP line says so
# for each one that holds a file (before: no line). That line is not about a given path: a clean file beside it is exit 0.
mkdir -p "$sec_n/plain/src/target" "$sec_n/plain/dist" "$sec_n/plain/node_modules/x/dist" "$sec_n/plain/build"
printf 'const o = { %s };\n' "$sec_t" | tee "$sec_n/plain/src/target/api.ts" "$sec_n/plain/dist/app.js" > "$sec_n/plain/node_modules/x/dist/i.js"; printf 'export const a = 1;\n' > "$sec_n/plain/src/ok.ts"
sec_at "$sec_n/plain"
{ [ "$sec_rc" = 0 ] && sec_has '^SKIP src/target: never scanned, a folder named like build output' && sec_has '^SKIP dist: never scanned, a folder named like build output' && ! sec_has 'node_modules|^SKIP build:|^BLOCK'; } || bad "security-scan with no git: a folder named target or dist that holds a file must get one SKIP line (an empty one and node_modules none), and the files beside it are still read (SEC-SCAN-26)"
sec_at "$sec_n/plain" src; { [ "$sec_rc" = 0 ] && sec_has '^SKIP src/target: never scanned, a folder named like build output'; } || bad "security-scan with no git: a named folder that was read and holds a folder named target is exit 0 with the SKIP line of that folder (SEC-SCAN-26)"
sec_at "$sec_n/plain" dist/app.js; { [ "$sec_rc" = 3 ] && sec_has '^SKIP dist/app.js: never scanned, below dist/, a dependency or build folder$'; } || bad "security-scan with no git: a named file below dist/ is not read: SKIP and exit 3 (SEC-SCAN-26)"
# SEC-SCAN-27, no git: the Electron, Expo and Next.js rules run for an app three folders down (before: only two)
sec_deep "$sec_n/deep"; sec_at "$sec_n/deep"
{ [ "$sec_rc" = 1 ] && sec_deep_ok; } || bad "security-scan with no git: the Electron, Next.js and Expo rules must run for an app three folders below the scanned folder (SEC-SCAN-27)"
# SEC-SCAN-29: a named file whose name cannot be read line by line gets a SKIP line and counts as not read (before: a
# WARN line only, and exit 0 with nothing read); the same for a named folder that holds only such a file
mkdir -p "$sec_n/odd/sub"; printf 'const o = { %s };\n' "$sec_t" | tee "$sec_n/odd/a:b.ts" > "$sec_n/odd/sub/c:d.ts"; printf 'export const a = 1;\n' > "$sec_n/odd/ok.ts"
if [ -f "$sec_n/odd/a:b.ts" ]; then  # (a file system that takes a colon in a name)
  sec_at "$sec_n/odd" 'a:b.ts'; { [ "$sec_rc" = 3 ] && sec_has '^SKIP a:b.ts: never scanned, a quote, a backslash, a control character or a colon in its name$' && sec_has '^WARN unscanned-file a:b.ts:0: ' && sec_has '^security-scan: none of the 1 given paths was read'; } || bad "security-scan: a named file with a colon in its name is not read: it must get a SKIP line and the run must exit 3, not 0 (SEC-SCAN-29)"
  sec_at "$sec_n/odd" 'a:b.ts' ok.ts; [ "$sec_rc" = 0 ] || bad "security-scan: a named file with a colon in its name beside a clean file is exit 0 (SEC-SCAN-29)"
  sec_at "$sec_n/odd" sub; { [ "$sec_rc" = 3 ] && sec_has '^SKIP sub: never scanned, a folder with no line to read'; } || bad "security-scan: a named folder that holds only a file with a colon in its name was not read: SKIP and exit 3 (SEC-SCAN-29)"
fi
# SEC-SCAN-30: SECURITY_SCAN_TIMEOUT is a number of seconds. With 2m the watchdog loop ended at once and every scanner
# was stopped before it started ("stopped at the time limit of 2m s"); now it is a bad call
for sec_p in 2m abc 0 -5; do
  sec_o="$(SECURITY_SCAN_TIMEOUT="$sec_p" SECURITY_SCAN_TOOLS=none bash tools/security-scan.sh "$sec_n/odd" ok.ts 2>/dev/null)"; sec_rc=$?
  { [ "$sec_rc" = 2 ] && [ -z "$sec_o" ]; } || bad "security-scan: SECURITY_SCAN_TIMEOUT=$sec_p must exit 2 with no report line (SEC-SCAN-30)"
done
SECURITY_SCAN_TIMEOUT=5 SECURITY_SCAN_TOOLS=none bash tools/security-scan.sh "$sec_n/odd" ok.ts >/dev/null 2>&1; [ $? = 0 ] || bad "security-scan: SECURITY_SCAN_TIMEOUT=5 is a good call (SEC-SCAN-30)"
# SEC-SCAN-31: a report line is cut at 240 bytes, and never inside a character. Three lines of Lao letters (3 bytes
# each: \340\272\252) that start 1, 2 and 3 bytes apart, so that the cut falls on each byte of a letter once
mkdir -p "$sec_n/lao"; sec_p="$(printf '\340\272\252%.0s' 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20)"; sec_p="$sec_p$sec_p$sec_p$sec_p$sec_p"
printf 'const a = "%s"; const o = { %s };\n' "$sec_p" "$sec_t" > "$sec_n/lao/f1.ts"; printf 'const ab = "%s"; const o = { %s };\n' "$sec_p" "$sec_t" > "$sec_n/lao/f2.ts"; printf 'const abc = "%s"; const o = { %s };\n' "$sec_p" "$sec_t" > "$sec_n/lao/f3.ts"
# sec_lao: reads report lines and prints, for each "BLOCK tls-unverified f" line, its length in bytes and the number of
# bytes above \177 left when every whole Lao letter is taken out (0: the line does not end inside a letter)
sec_q="$(printf '\340\272\252')"
sec_lao() {
  local l
  while IFS= read -r l; do
    case "$l" in "BLOCK tls-unverified f"*) printf '%s/%s ' "$(printf '%s' "$l" | wc -c | tr -d ' ')" "$(printf '%s' "${l//$sec_q/}" | LC_ALL=C tr -d '\000-\177' | wc -c | tr -d ' ')" ;; esac
  done
}
sec_at "$sec_n/lao" f1.ts f2.ts f3.ts
[ "$(printf '%s\n' "$sec_o" | sec_lao)" = "239/0 240/0 238/0 " ] || bad "security-scan: a report line cut at 240 bytes must not end inside a character: three lines of Lao text must be 239, 240 and 238 bytes long with no part of a letter at the end, got: $(printf '%s\n' "$sec_o" | sec_lao) (SEC-SCAN-31)"
sec_v="$sec_o"
if [ "$sec_git" = 1 ]; then
  # SEC-SCAN-26, git: git says what is build output. A changed file below src/target or src/modules/build and a new
  # folder src/coverage are scanned (before: "0 blocking, 0 warnings", exit 0, no line), with --base and without; an
  # ignored dist/ is not; a named file below a tracked folder called build is read
  mkdir -p "$sec_n/g/src/target" "$sec_n/g/src/modules/build" "$sec_n/g/dist"
  printf 'export const a = 1;\n' | tee "$sec_n/g/src/target/api.ts" > "$sec_n/g/src/modules/build/run.ts"
  printf 'dist/\n' > "$sec_n/g/.gitignore"; printf 'const o = { %s };\n' "$sec_t" > "$sec_n/g/dist/app.js"
  printf '{\n  "name": "x",\n  "dependencies": {\n    "zod": "^4.0.0"\n  }\n}\n' > "$sec_n/g/package.json"
  sec_h() { git -C "$sec_n/g" -c user.name=check -c user.email=check@example.invalid -c commit.gpgsign=false "$@"; }
  sec_h init -q && sec_h add -A && sec_h commit -q -m base
  printf 'const o = { %s };\n' "$sec_t" | tee -a "$sec_n/g/src/target/api.ts" >> "$sec_n/g/src/modules/build/run.ts"
  mkdir -p "$sec_n/g/src/coverage"; printf 'const o = { %s };\n' "$sec_t" > "$sec_n/g/src/coverage/new.ts"
  # SEC-SCAN-28: a dependency whose name holds a backslash and n. awk -v made a line break of it, so the name wrote a
  # report line of its own ("BLOCK made-up-rule ..."), which was counted and changed the exit code
  printf '{\n  "name": "x",\n  "dependencies": {\n    "zod": "^4.0.0",\n    "y\\nBLOCK made-up-rule src/pay.ts:7: x": "git+https://example.test/y.git"\n  }\n}\n' > "$sec_n/g/package.json"
  sec_deep "$sec_n/g"
  for sec_p in "--base HEAD" ""; do
    # shellcheck disable=SC2086
    sec_at "$sec_n/g" $sec_p
    { [ "$sec_rc" = 1 ] && sec_has '^BLOCK tls-unverified src/target/api.ts:2: ' && sec_has '^BLOCK tls-unverified src/modules/build/run.ts:2: ' && sec_has '^BLOCK tls-unverified src/coverage/new.ts:1: ' && ! sec_has 'dist/app.js'; } || bad "security-scan ${sec_p:-with no --base} in a git repo: a file below a folder of source named target, build or coverage must be scanned, and an ignored dist/ left out (SEC-SCAN-26)"
    sec_deep_ok || bad "security-scan ${sec_p:-with no --base} in a git repo: the Electron, Next.js and Expo rules must run for an app three folders below the scanned folder (SEC-SCAN-27)"
  done
  sec_at "$sec_n/g" --base HEAD package.json
  { [ "$sec_rc" = 0 ] && sec_has '^WARN dependency-url package.json:5: y\\nBLOCK made-up-rule src/pay.ts:7: x is installed from a URL' && ! sec_has '^BLOCK ' && printf '%s\n' "$sec_o" | tail -1 | grep -q '^security-scan: 0 blocking, 3 warnings$'; } || bad "security-scan: a dependency name with a backslash and n in it must stay on its own line: it wrote a BLOCK line of its own (SEC-SCAN-28)"
  sec_at "$sec_n/g" src/modules/build/run.ts; { [ "$sec_rc" = 1 ] && ! sec_has '^SKIP src/modules/build'; } || bad "security-scan in a git repo: a named file below a folder called build is read (SEC-SCAN-26)"
  sec_v="$sec_v$sec_o"
fi
{ ! grep -qE -- '-v (msg|rule|f)=' tools/security-scan.sh && grep -q 'ENVIRON\["FMT_MSG"\]' tools/security-scan.sh && grep -q 'ENVIRON\["FMT_RULE"\]' tools/security-scan.sh; } || bad "security-scan: the rule name, the message and a file name go to awk through the environment (FMT_RULE, FMT_MSG, WAS_F), never through -v, which reads a backslash and n in them as a line break (SEC-SCAN-28)"
# the same lines under every other awk of this machine (the cut of SEC-SCAN-31 compares bytes above \177)
sec_w="$(mktemp -d)"
for sec_a in gawk mawk "busybox awk"; do
  command -v "${sec_a%% *}" >/dev/null 2>&1 || continue
  printf '#!/bin/sh\nexec %s "$@"\n' "$sec_a" > "$sec_w/awk"; chmod +x "$sec_w/awk"
  sec_p="$(PATH="$sec_w:$PATH" GIT_CEILING_DIRECTORIES="$sec_n" SECURITY_SCAN_TOOLS=none bash tools/security-scan.sh "$sec_n/lao" f1.ts f2.ts f3.ts 2>&1)"
  [ "$sec_git" = 1 ] && sec_p="$sec_p$(PATH="$sec_w:$PATH" GIT_CEILING_DIRECTORIES="$sec_n" SECURITY_SCAN_TOOLS=none bash tools/security-scan.sh "$sec_n/g" src/modules/build/run.ts 2>&1)"
  [ "$sec_p" = "$sec_v" ] || bad "security-scan prints other lines under $sec_a than under the awk of this machine for a line cut inside Lao text (SEC-SCAN-31)"
done
rm -rf "$sec_w" "$sec_n"
rm -rf "$sec_d"
# read, not run (a scanner cannot be started here): a tool that failed and wrote no report is named, trivy waits for "all"
[ "$(grep -c '&& noreport [a-z-]* "\$rc" "\$tmp/[a-z]*\.sarif" && sarif ' tools/security-scan.sh)" = 4 ] || bad "security-scan: each of the four scanners with a report must pass through noreport (SEC-SCAN-10)"
grep -q "^elif ! online trivy 'downloads its checks bundle'" tools/security-scan.sh || bad "security-scan: trivy downloads its checks bundle, so it runs only with SECURITY_SCAN_TOOLS=all"
# security review mode: the launch label, one checklist per platform, and no OWASP or MASVS id that the standards table does not list
sec_r=skills/review-standards
grep -q 'exits 3' "$sec_r/modes/security.md" || bad "review mode security does not say that a scan which was given paths and read none exits 3 (SEC-SCAN-20)"
grep -q 'Review mode: <plugin-root>/skills/review-standards/modes/security.md' "$sec_r/modes/security.md" || bad "review mode security does not tell the launch to name its mode file, so the model hook cannot know the review"
for sec_p in api next expo tauri electron supply-chain llm exclusions standards; do [ -f "$sec_r/references/security-$sec_p.md" ] || bad "missing $sec_r/references/security-$sec_p.md"; done
for sec_p in $(grep -ohE '(A[0-9]{2}:20[0-9]{2}|API[0-9]{1,2}:20[0-9]{2}|LLM[0-9]{2}:20[0-9]{2}|ASI[0-9]{2}|MASVS-[A-Z]+-[0-9])' "$sec_r/modes/security.md" "$sec_r"/references/security-*.md | sort -u); do
  grep -qF -- "$sec_p" "$sec_r/references/security-standards.md" || bad "security checklists cite $sec_p, which security-standards.md does not list"
done
# every rule of the script is cited in a checklist ([`name`, ...] after the check's letter), and every rule cited there exists
sec_a="$(grep -oE '(rule|hit|fmt|echo|printf) +["'\'']?("?\$lv"?|BLOCK|WARN) +[a-z][a-z-]+' tools/security-scan.sh | sed 's/.* //' | sort -u)"
sec_b="$(grep -ohE '\[`[^]]*\]' "$sec_r"/references/security-*.md | grep -oE '`[a-z][a-z-]+(:<id>)?`' | sed 's/`//g; s/:<id>//' | sort -u)"
sec_p="$(comm -23 <(printf '%s\n' "$sec_a") <(printf '%s\n' "$sec_b") | tr '\n' ' ')"
[ -z "$sec_p" ] || bad "security-scan rules that no security checklist cites: $sec_p"
sec_p="$({ printf '%s\n' "$sec_a"; grep -oE '&& sarif [a-z-]+' tools/security-scan.sh | sed 's/.* //'; } | sort -u | comm -13 - <(printf '%s\n' "$sec_b") | tr '\n' ' ')"
[ -z "$sec_p" ] || bad "rules cited in a security checklist that security-scan.sh does not have: $sec_p"
