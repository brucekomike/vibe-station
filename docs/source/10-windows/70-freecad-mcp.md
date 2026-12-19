# freecad mcp

How FreeCAD 1.1 and the `freecad-mcp` bridge (`neka-nat/freecad-mcp`) are installed and wired into
Antigravity's global MCP configuration on Windows.

| tool | version | source | use |
| --- | --- | --- | --- |
| FreeCAD | 1.1.1 | winget `FreeCAD.FreeCAD` (per-user) | Parametric 3D CAD host application |
| uv / uvx | 0.14.0 | winget `astral-sh.uv` | Launches the isolated `freecad-mcp` stdio server |
| `freecad-mcp` | 0.1.34 | PyPI via `uvx` | External MCP server talking XML-RPC to FreeCAD |
| `FreeCADMCP` addon | 0.1.34 | `neka-nat/freecad-mcp` `addon/FreeCADMCP` | In-process RPC workbench inside FreeCAD |

## layout and paths

| item | path |
| --- | --- |
| FreeCAD binaries | `%LOCALAPPDATA%\Programs\FreeCAD 1.1\bin\freecad.exe` (`freecadcmd.exe`) |
| FreeCAD 1.1 user data dir | `%APPDATA%\FreeCAD\v1-1\` |
| FreeCADMCP addon | `%APPDATA%\FreeCAD\v1-1\Mod\FreeCADMCP\` |
| Source checkout (archive) | `C:\Users\brucekomike\Documents\Workspace\freecad-mcp\` |
| Antigravity global MCP config | `%USERPROFILE%\.gemini\config\mcp_config.json` |

````{note}
FreeCAD 1.1 uses a versioned user data directory (`%APPDATA%\FreeCAD\v1-1\`) rather than the
legacy `%APPDATA%\FreeCAD\`. Always confirm the active path with `FreeCAD.getUserAppDataDir()`
before copying addons.
````

## setup and configuration

### 1. fetch the addon and install into `Mod\`

Download the `main` branch archive from `neka-nat/freecad-mcp` (using the local proxy if GitHub
requires it — this host uses `127.0.0.1:7890`; `win8910` uses `7897`, see
[git clis](40-git-cli.md)):

```powershell
curl.exe -x http://127.0.0.1:7890 -fSL -o "$HOME\Documents\Workspace\freecad-mcp-main.zip" `
  "https://codeload.github.com/neka-nat/freecad-mcp/zip/refs/heads/main"
Expand-Archive -Path "$HOME\Documents\Workspace\freecad-mcp-main.zip" `
  -DestinationPath "$HOME\Documents\Workspace" -Force
Rename-Item -Path "$HOME\Documents\Workspace\freecad-mcp-main" -NewName "freecad-mcp"
Remove-Item -Path "$HOME\Documents\Workspace\freecad-mcp-main.zip" -Force

New-Item -ItemType Directory -Force -Path "$env:APPDATA\FreeCAD\v1-1\Mod" | Out-Null
Copy-Item -Path "$HOME\Documents\Workspace\freecad-mcp\addon\FreeCADMCP" `
  -Destination "$env:APPDATA\FreeCAD\v1-1\Mod\" -Recurse -Force
```

If `git clone` works cleanly on your network, cloning `https://github.com/neka-nat/freecad-mcp.git`
into `Workspace\freecad-mcp` is equivalent.

### 2. configure the MCP client

Ensure `freecad-mcp` is cached and runnable via `uvx` (pass `HTTP_PROXY`/`HTTPS_PROXY` if PyPI is
only reachable through the proxy):

```powershell
$env:HTTP_PROXY = "http://127.0.0.1:7890"
$env:HTTPS_PROXY = "http://127.0.0.1:7890"
uvx freecad-mcp --help
```

Add the `freecad` server to `%USERPROFILE%\.gemini\config\mcp_config.json`:

```json
{
  "mcpServers": {
    "freecad": {
      "command": "uvx",
      "args": [
        "freecad-mcp"
      ]
    }
  }
}
```

### 3. start the RPC server in FreeCAD

1. Launch FreeCAD 1.1.
2. Switch to the **MCP Addon** workbench from the workbench dropdown.
3. Click **Start RPC Server** in the toolbar (optionally enable auto-start in preferences).
4. Reload MCP servers or restart Antigravity so the `freecad` tools are discovered.

## inspect versions and paths

Verified on **2026-12-20**:

```powershell
& "$env:LOCALAPPDATA\Programs\FreeCAD 1.1\bin\freecadcmd.exe" -c "import FreeCAD; print(FreeCAD.getUserAppDataDir(), '.'.join(FreeCAD.Version()[:3]))"
uvx --version
uvx --from freecad-mcp python -c "import importlib.metadata; print(importlib.metadata.version('freecad-mcp'))"
Get-ChildItem "$env:APPDATA\FreeCAD\v1-1\Mod\FreeCADMCP" | Select-Object Name
Get-Content "$env:USERPROFILE\.gemini\config\mcp_config.json"
```

Expected: `USER_APP_DATA_DIR` under `AppData\Roaming\FreeCAD\v1-1\` with version `1.1.1`,
`uvx 0.14.0`, `freecad-mcp` version `0.1.34` matching `package.xml`, `Init.py` / `InitGui.py` /
`package.xml` / `rpc_server` present under `Mod\FreeCADMCP\`, and the `freecad` entry present in
`mcp_config.json`.
