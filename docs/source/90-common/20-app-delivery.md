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

## lightweight release checklist

- [ ] User outcome and acceptance criteria are clear.
- [ ] Review and required CI checks pass; the artifact and change are identifiable.
- [ ] Any real-user test is opt-in, scoped, privacy-conscious and has success/stop criteria.
- [ ] Rollout, monitoring, owner and rollback or disablement path are ready.
- [ ] Feedback and production signals will be reviewed and acted on.
