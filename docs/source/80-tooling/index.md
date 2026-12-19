# tooling — cross-platform tool workflows

knowledge about the tools themselves, not about any one machine: auth flows, credential
helpers, cli quirks, and the agent skills that query and maintain toolchains. how each tool
*gets installed* stays in the setup half ([ubuntu](../00-ubuntu/index.md),
[windows](../10-windows/index.md), [macos](../20-macos/index.md),
[macos legacy](../21-macos-legacy/index.md)); what the tool does after that is identical
everywhere, so it lives here once.

## at a glance

| topic | covers | page |
| --- | --- | --- |
| repo access | `gh` / `glab` setup, hosts, credential helpers, aliases | [repo access](10-repo-access.md) |
| workflow skills | `workflow-read` and `workflow-doc` agent skills for querying and maintaining toolchains | [workflow skills](20-workflow-skills.md) |
| playwright | Playwright installation, browser cache paths, screenshots, and interactive automation | [playwright](30-playwright.md) |

```{toctree}
:hidden:
:maxdepth: 2
10-repo-access
20-workflow-skills
30-playwright
```