# delivery — from commit to running service

development workflows end at a verified commit; this section picks up there: continuous
integration, releases, deployment and the operations/SRE side of keeping a delivered service
alive. platform-independent — the toolchains that build the artifacts are in the setup half.

## at a glance

| question | page |
| --- | --- |
| how does code become a release, get deployed, and stay observable in production? | [app delivery](10-app-delivery.md) |
| how is the self-hosted `om-ct` container stack configured with Casdoor OIDC/SAML? | [self-hosted stack (`om-ct`)](20-om-ct-stack.md) |
| how is `llama.cpp` built and deployed for Qwen4 on Windows ARM64 (`BK-A14`, Snapdragon X Elite)? | [llama.cpp on Snapdragon X Elite (`BK-A14`)](30-llama-cpp-snapdragon-x1e.md) |

```{toctree}
:hidden:
:maxdepth: 2
10-app-delivery
20-om-ct-stack
30-llama-cpp-snapdragon-x1e
```