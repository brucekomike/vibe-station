# app delivery — practical DevOps for product teams

DevOps is the habit of owning an application from idea through production and learning from how
people actually use it. Automation helps, but the outcome is a safe, useful change for users—not a
pipeline for its own sake. Keep delivery frequent, observable and reversible.

## start with a user outcome

- State the user problem, the smallest useful change and how you will know it helped.
- Write acceptance examples in the user's language. Include unhappy paths, accessibility and the
  devices or browsers that matter to the audience.
- Keep changes small enough to review, test, release and roll back independently. Keep the main
  branch releasable; use short-lived branches and review changes before merge.

## automate confidence, not just compilation

Run the same useful checks locally and in CI. A practical baseline is:

1. formatting, lint and static analysis;
2. unit tests for business rules;
3. integration tests for databases, APIs and other service boundaries;
4. end-to-end checks for the few critical user journeys;
5. dependency, secret and security checks appropriate to the app.

CI should build a reproducible, identifiable artifact once, attach test results to the change, and
block a release when required checks fail. Keep credentials out of source, logs and build artifacts;
use the platform's secret store and grant each job only the access it needs. Avoid brittle tests that
assert implementation details instead of user-visible behavior.

## test with real users safely

Automated tests cannot tell you whether the feature makes sense to people. For meaningful changes,
validate the working app with a small, representative group before a broad launch:

- Get informed, voluntary participation; explain what is being tested and how feedback or data will
  be used. Do not expose private or sensitive production data in a test.
- Give participants realistic tasks and observe where they hesitate or fail. Ask open questions;
  distinguish what people do from what they say they might do.
- Prefer a staging environment with realistic, synthetic data. If validation must happen in
  production, use an opt-in beta, allowlist or small canary cohort, and avoid sending everyone the
  unfinished experience by default.
- Agree on success and stop criteria before the test: task completion, errors, latency, support
  contacts, accessibility barriers, or another measure tied to the user outcome.
- Collect the minimum useful feedback, protect it, summarize findings without unnecessary personal
  information, and tell participants what changed as a result.

Use feature flags or staged exposure when they make a test safer, but assign an owner and expiry to
each flag. A test is not a substitute for accessibility review, security checks or automated
regression coverage.

## release in small, reversible steps

- Keep development, staging and production as similar as practical. Separate environment-specific
  configuration and secrets from the application artifact.
- Deploy the same tested artifact forward; do not rebuild a different binary for production.
- Prefer backward-compatible database changes: expand the schema, deploy code that supports both
  shapes, migrate data, then remove obsolete fields in a later release. Back up data before risky
  migrations and test restore procedures.
- Roll out progressively when risk warrants it. Check health and user outcomes between stages, and
  pause or roll back when a pre-agreed threshold is crossed.
- Make rollback, disablement or a safe degraded mode a planned operation, not an improvised fix.
  Remember that reverting code alone may not reverse a data migration.

## operate what you ship

- Monitor service health and user-visible outcomes: availability, latency, error rates, failed key
  journeys and support reports. Keep dashboards and alerts actionable and owned by a person or team.
- Use structured logs and traces to diagnose issues, but do not log passwords, tokens or unnecessary
  personal data. Set retention and access controls deliberately.
- Document how to deploy, roll back, restore data and contact the owner. Practice recovery before an
  emergency; a backup that has never been restored is unproven.
- When incidents happen, restore service first, communicate clearly, then investigate contributing
  system factors without blame. Turn lessons into a prioritized follow-up, not just a postmortem.

## mirroring container images (OCI)

measured against `registry:2` and public mirrors; every tool below exited 0 including the ones
that silently changed the artefact.

### which copy recipes keep the digest

| recipe | index digest | plain HTTP to a routable address |
| --- | --- | --- |
| `skopeo copy --all --dest-tls-verify=false` | **preserved** | works |
| `skopeo copy` without `--all` | **changed** — picks the host platform, re-serialises | works |
| `docker buildx imagetools create` | **preserved** | fails (`server gave HTTP response to HTTPS client`); loopback or TLS only |
| `docker pull` + `tag` + `push` | **changed** (single-platform manifest) | works via daemon `insecure-registries` |
| `buildx imagetools create --platform …` | **changed** — re-wraps the child in a fresh index | same limitation |

"mirror and pin by upstream digest" and "store only one platform" are mutually exclusive —
filtering rewrites the manifest. multi-platform copies store every platform's blobs (measured
5.65× the amd64-compressed figure overall) plus buildkit `unknown/unknown` attestation children;
`BUILDX_NO_DEFAULT_ATTESTATIONS=1` avoids the attestation manifest changing what a tag resolves to.
always **read the digest back from the destination** (`Docker-Content-Digest`). the source half
needs `--src-tls-verify=false` too when the seed registry is HTTP — a hardcoded `true` makes an
airgapped LAN untestable, which reads like a missing network rather than a flag.

### garbage collection: never `--delete-untagged` on a multi-platform store

only the index carries a tag, so `--delete-untagged` deletes the untagged child manifests first;
the mark phase can no longer walk index → child and removes **every blob** (measured: 1.5 GB →
7.3 MB, exit 0, catalog and manifest GETs still 200, all blobs 404). plain GC is the safe default
("N blobs marked, 0 eligible"). capture the collector's full log — a `tail` hides the summary —
and end every prune by verifying blobs, not manifests. related: `DELETE` is keyed by digest (two
tags sharing one cannot be separated), needs `delete.enabled: true` (else 405), and blobs only go
during an offline GC with the serving container stopped.

### acceptance is a blob probe, not a tag check

a mirrored tag can pass every manifest-level check — tag lists, platform counts, byte-identical
manifests — while every layer/config blob 404s (`BLOB_UNKNOWN` at pull time). for each selected
platform, resolve the manifest and fetch every `.config.digest` and `.layers[].digest`, requiring
200/206. use a **ranged 1-byte GET**, not HEAD: blob HEAD answers 307 to an object-store URL
pre-signed for GET, so HEAD-only probes report false negatives. a sync whose idempotence test
reads only tag→digest will report green over a broken store — it needs a force flag.

### probe traps that read as "image missing"

- **401 is an auth result, not an existence result.** CN pull-through mirrors gate
  `/v2/…/manifests/` behind the bearer-token flow and answer 401 for present *and* absent tags
  alike; coverage is per-repository, not global. always send a control request for a known-good
  tag; only a 404 after successful auth means absent.
- **GHCR answers `HEAD /v2/` with 405 and no `WWW-Authenticate`** — token discovery must use a GET
  (`curl -o /dev/null -D -`), with known-token fallbacks (`ghcr.io/token`, `quay.io/v2/auth`,
  `auth.docker.io/token`).
- **sub-manifests need the OCI `Accept` media type**; `registry:2` 404s an OCI manifest when the
  header omits it (`MANIFEST_UNKNOWN` — distinct from `NAME_UNKNOWN`). send both OCI and docker
  media-type families. the index alone gives the manifest size (~6 kB), not the payload: sum
  `layers[].size + config.size` from the platform manifest, and treat `size=0` as probe failure.
- **`docker save` from a containerd image store can export missing layer blobs** — the manifest
  references digests absent from the tarball; `sha256sum -c` passes, `docker load` prints "Loaded
  image", the image ID matches, and only unpacking fails. a `--platform` pull can fail save
  outright (`NotFound` on the *other* platform's manifest; inspect reads layers=0). verify the
  tarball self-consistently (every blob name in the manifest exists in the tar), or skip the local
  store: `skopeo copy --override-os linux --override-arch <arch> docker://<img> docker-archive:/xfer/img.tar:<img>`.
  on a target that can reach a mirror, an explicit mirror pull there is simpler than any relay.
- **anonymous Docker Hub pulls hit `429 TOOMANYREQUESTS`** after a few dozen manifest reads — a
  source that worked minutes ago reads as unreachable. reuse stored credentials, and note the Hub
  entry in `~/.docker/config.json` is keyed `https://index.docker.io/v1/`, not the bare host.
  parse the real `realm`/`service` out of each registry's challenge instead of hardcoding one.
- **crane**: the release asset is `go-containerregistry_<os>_<arch>.tar.gz`, not `crane_…` (which
  404s); it extracts to a single static binary needing no root. `crane pull` writes a **docker
  archive**, not an OCI layout. an OCI layout may reference a nested index from `index.json` —
  skopeo/podman read it correctly; prefer `skopeo --raw` + jq over `--format` templates, whose
  fields are not all present for every transport.

## lightweight release checklist

- [ ] User outcome and acceptance criteria are clear.
- [ ] Review and required CI checks pass; the artifact and change are identifiable.
- [ ] Any real-user test is opt-in, scoped, privacy-conscious and has success/stop criteria.
- [ ] Rollout, monitoring, owner and rollback or disablement path are ready.
- [ ] Feedback and production signals will be reviewed and acted on.
