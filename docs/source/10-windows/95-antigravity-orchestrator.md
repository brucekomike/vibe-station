# antigravity orchestrator

How the `@svylabs/antigravity-orchestrator` plugin is installed and kept working on Windows under
**Node.js v26.12.1**, including the `better-sqlite3` upgrade required after cloning.

| tool | version | source | use |
| --- | --- | --- | --- |
| `@svylabs/antigravity-orchestrator` | 1.0.0 | `git clone` (`svylabs/antigravity-orchestrator`) | SQLite Kanban board and multi-agent DAG orchestrator plugin |
| Node.js | v26.12.1 | `C:\Program Files\nodejs\node.exe` | Runtime for `orchestrator/server.mjs` and CLI |
| npm | 11.20.0 | bundled with Node.js | Plugin dependency installation |
| `better-sqlite3` | 13.2.0 (upgraded from `^11.8.1` / `11.10.0`) | npm (`better-sqlite3@latest`) | Synchronous SQLite driver with Node 26 prebuilt binaries |
| `yaml` | 2.9.1 | npm | Product backlog (`product.yaml`) parser |

## layout and directories

| item | Windows path |
| --- | --- |
| plugin checkout | `C:\Users\brucekomike\.agents\plugins\antigravity-orchestrator\` |
| server entrypoint | `C:\Users\brucekomike\.agents\plugins\antigravity-orchestrator\orchestrator\server.mjs` |
| manifest & lockfile | `C:\Users\brucekomike\.agents\plugins\antigravity-orchestrator\package.json` |
| installed deps | `C:\Users\brucekomike\.agents\plugins\antigravity-orchestrator\node_modules\` |

## known failure modes after cloning

### 1. Missing `node_modules` (`ERR_MODULE_NOT_FOUND: Cannot find package 'yaml'`)

The upstream README omits `npm install` after `git clone`. Starting the server directly fails with:

```text
Error [ERR_MODULE_NOT_FOUND]: Cannot find package 'yaml' imported from
C:\Users\brucekomike\.agents\plugins\antigravity-orchestrator\orchestrator\backlog.mjs
```

### 2. `better-sqlite3@11.10.0` fails to build on Node.js v26.12.1

Running a plain `npm install` resolves the pinned `better-sqlite3` (`^11.8.1` → `11.10.0`), which
has no prebuilt binary for Node 26 (`target=26.12.1`). The fallback `node-gyp` build with VS 2026
(18.x) fails because Node 26 removed V8 APIs used by `better-sqlite3` 11.x:

```text
prebuild-install warn install No prebuilt binaries found (target=26.12.1 runtime=node arch=x64 libc= platform=win32)
error C2039: 'GetPrototype': 'v8::Object' のメンバーではありません
error C2039: 'GetIsolate': 'v8::Context' のメンバーではありません
error C2039: 'This': 'v8::PropertyCallbackInfo<v8::Value>' のメンバーではありません
```

A failed build can also leave a partial `node_modules\better-sqlite3` directory that causes `EPERM`
cleanup warnings on retry.

## setup and fix

Clear any partial `node_modules`, install `better-sqlite3@latest` (which pulls `13.2.0` with
Node 26 prebuilt binaries and `engines.node >=22`), and record the dependency in `package.json`:

```powershell
cd C:\Users\brucekomike\.agents\plugins\antigravity-orchestrator
Remove-Item -Recurse -Force node_modules -ErrorAction SilentlyContinue
npm install better-sqlite3@latest
```

After this update, `package.json` contains:

```json
"dependencies": {
  "better-sqlite3": "^13.2.0",
  "yaml": "^2.9.1"
},
"allowScripts": {
  "better-sqlite3@13.2.0": true
}
```

````{note}
If you need to keep the upstream-pinned `better-sqlite3@11.10.0` untouched, run `npm install` under
a Node.js LTS release (e.g. Node 22) via `nvm-windows` or `fnm` instead of upgrading the package.
````

## start the server

```powershell
cd C:\Users\brucekomike
node .agents/plugins/antigravity-orchestrator/orchestrator/server.mjs
```

The web UI listens on `http://localhost:4040`.

## inspect versions and paths

```powershell
node -v
Get-Content C:\Users\brucekomike\.agents\plugins\antigravity-orchestrator\node_modules\better-sqlite3\package.json | ConvertFrom-Json | Select-Object -ExpandProperty version
Get-Content C:\Users\brucekomike\.agents\plugins\antigravity-orchestrator\node_modules\yaml\package.json | ConvertFrom-Json | Select-Object -ExpandProperty version
```
