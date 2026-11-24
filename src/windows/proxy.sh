#!/usr/bin/env bash
# Export the local HTTP proxy for THIS shell, then report whether it works.
# Source it, do not execute it: `source src/windows/proxy.sh`
#
# The port is read from the Windows system proxy every time, because it has moved before
# (7890 -> 7897) and a hard-coded port fails in the confusing direction: the command hangs
# instead of erroring.
#
# The live copy on this machine is Documents\JUCE\tools\proxy.sh; this is the copy the
# 40-windows pages document, and the two are kept in sync by hand.

_ps=$(powershell.exe -NoProfile -Command \
  "(Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings').ProxyServer" \
  2>/dev/null | tr -d '\r')
_p=${_ps%%;*}        # some setups list "http=host:port;https=host:port"
_p=${_p#*=}

if [ -z "$_p" ]; then
    echo "proxy: none set in Windows system settings" >&2
    return 1 2>/dev/null || exit 1
fi

# Windows keeps its own bypass list in NoProxyFor, and this machine's is empty, so the
# exclusion has to be exported here or the self-hosted GitLab goes out through the proxy.
export HTTP_PROXY="http://$_p" HTTPS_PROXY="http://$_p" ALL_PROXY="http://$_p"
export NO_PROXY="localhost,127.0.0.1,.motewiki.cn"
# Two statements, deliberately. With `export NO_PROXY=... no_proxy="$NO_PROXY"` in one command,
# a lowercase no_proxy that was already in the environment keeps its old value — reproducible
# here — and that stale list sends the GitLab back through the tunnel.
export no_proxy="$NO_PROXY"

if curl -s --connect-timeout 8 -o /dev/null "https://api.github.com/zen"; then
    echo "proxy: $_p OK (self-hosted GitLab bypassed)"
else
    echo "proxy: $_p configured but not reachable" >&2
fi
