# gemini desktop proxy

Enable the Google Gemini desktop app's built-in Windows system proxy resolver via
`sys_preferences.json`, so requests (including OAuth token exchange) follow the Windows system
proxy without enabling TUN mode or patching shortcuts.

| tool | version | source | use |
| --- | --- | --- | --- |
| Gemini Desktop | 1.29.2 | `%LOCALAPPDATA%\Google\Gemini\` | Electron desktop client for Gemini |
| System Proxy | `127.0.0.1:7890` | `HKCU\...\Internet Settings` | Local HTTP proxy (port may vary; `win8910` uses `7897`) |

## layout and paths

| item | path |
| --- | --- |
| Stub launcher | `%LOCALAPPDATA%\Google\Gemini\Gemini.exe` |
| Versioned Electron binary | `%LOCALAPPDATA%\Google\Gemini\app-1.29.2\Gemini.exe` |
| Config directory | `%LOCALAPPDATA%\Google\Gemini\Config\` |
| Proxy config file | `%LOCALAPPDATA%\Google\Gemini\Config\sys_preferences.json` |
| Helper script | `src/windows/set-gemini-proxy.ps1` |

## setup

Close the Gemini app completely (ensure it is not running in the system tray). Then write
`{ "EnableProxyResolver": true }` into `%LOCALAPPDATA%\Google\Gemini\Config\sys_preferences.json`
(preserving any existing keys) using `src/windows/set-gemini-proxy.ps1`:

````{literalinclude} ../../../src/windows/set-gemini-proxy.ps1
:language: powershell
````

Run it from the repository root:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File src/windows/set-gemini-proxy.ps1
```

Relaunch Gemini for Windows normally from either the Desktop or Start Menu shortcut.

````{note}
This avoids passing `--proxy-server` flags on `Gemini.lnk`, which is brittle across Squirrel
updates and only applies to launches through the modified shortcut. Reference:
[Google Gemini Help thread 481627442](https://support.google.com/gemini/thread/481627442/gemini-for-windows-1-27-4-oauth-token-exchange-bypasses-windows-system-proxy-callback-4?hl=en).
````

## inspect versions and paths

Check `sys_preferences.json`:

```powershell
Get-Content "$env:LOCALAPPDATA\Google\Gemini\Config\sys_preferences.json" -Raw
```

Check the active Windows system proxy:

```powershell
Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings' | Select-Object ProxyEnable, ProxyServer
```

Confirm no stale proxy flags remain on the Desktop shortcut:

```powershell
(New-Object -ComObject WScript.Shell).CreateShortcut("$env:USERPROFILE\Desktop\Gemini.lnk") | Select-Object TargetPath, Arguments
```
