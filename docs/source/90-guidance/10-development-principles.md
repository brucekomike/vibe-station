# software development and project management principles

Platform-independent basics for taking work from an idea to a maintainable change. These principles
are intentionally tool-agnostic: use the issue tracker, build system and release process already
documented for the project and platform. For delivery, operations and release practices, see
[app delivery](../60-delivery/10-app-delivery.md).

| phase | useful practice | evidence of progress |
| --- | --- | --- |
| Understand | Identify the user/problem, desired outcome, constraints and non-goals. | A short problem statement and measurable acceptance criteria. |
| Plan | Prioritize by user value, risk and dependencies; assign an owner and break work into reviewable tasks. | A small, ordered backlog with dependencies and open questions visible. |
| Design | Choose the simplest design that meets the requirements; record important trade-offs and interfaces. | A reviewed design note or decision record for changes with meaningful risk. |
| Build | Make incremental changes, keep the main branch usable, and get peer review. | Small changes with focused diffs and understandable commit history. |
| Verify | Test behavior at the right level and include failure paths, security and accessibility where relevant. | Reproducible checks and results attached to the change. |
| Learn | Compare outcomes with the original goal; capture follow-up work and lessons. | Feedback and production signals turn into explicit next actions. |

## Set direction before implementation

- Describe the problem and who experiences it before choosing a solution.
- Define the smallest useful outcome, how success will be observed, and what is deliberately out of scope.
- Record functional requirements, important quality constraints (such as performance, reliability,
  privacy or accessibility), and assumptions that could change the plan.
- Write acceptance criteria as observable behavior. Include expected failures and edge cases, not only
  the happy path.

## Make a plan people can maintain

- Keep one visible, prioritized backlog. Order work by value, urgency, risk and dependencies rather
  than by who asked most recently.
- Give each active item an owner, a clear outcome and a way to verify completion. Split work when it
  cannot be reviewed or tested as one coherent change.
- Track blockers, decisions and external dependencies explicitly. Raise risks early and update the
  plan when facts change; estimates are forecasts, not guarantees.
- Limit work in progress. Finishing and integrating a small change is usually more useful than
  starting several partially complete ones.
- Communicate status in terms of outcomes, remaining work and blockers—not just time spent or tasks
  started.

## Build for change and review

- Prefer clear, direct designs over speculative abstractions. Add complexity when a demonstrated
  requirement justifies it.
- Keep interfaces and responsibilities explicit. Isolate platform-specific behavior behind a small
  boundary instead of scattering conditionals through shared logic.
- Follow the repository's existing conventions and automate formatting, linting and repeatable checks
  where practical.
- Keep changes focused. Review the diff for correctness, unintended files, secrets, error handling and
  whether the change is understandable to the next maintainer.
- Document decisions that are costly to reverse; do not write a long design document for a trivial,
  easily reversible change.

## Verify the outcome

- Choose checks that match the risk: unit tests for logic, integration tests for boundaries, and a
  small number of end-to-end checks for critical user journeys.
- Run the same required checks locally and in continuous integration when feasible.
- Test failure behavior and relevant supported platforms, not just compilation on the developer's
  machine.
- Treat a passing build as evidence that code compiles—not proof that the feature meets the user's
  need. Compare the result with the acceptance criteria.

## A lightweight work-item template

For a feature or project, capture the following before substantial implementation:

* **Problem and users:** who is affected, and what is difficult today?
* **Outcome:** what useful change should users observe?
* **Scope and non-goals:** what will and will not be included?
* **Acceptance criteria:** how will the team verify the outcome?
* **Constraints and risks:** platform, data, security, accessibility, performance or dependency limits.
* **Owner and plan:** responsible person, small tasks, dependencies and next milestone.
* **Verification:** tests, review and platform coverage needed before delivery.

## Definition of done

A work item is ready to close when the agreed outcome is met, acceptance criteria and relevant tests
pass, the change has been reviewed and integrated, and required user/developer documentation is
updated. If deployment is part of the task, also follow the [app delivery](../60-delivery/10-app-delivery.md)
guidance for rollout, monitoring and rollback.
