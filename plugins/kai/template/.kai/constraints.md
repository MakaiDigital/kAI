# Implementation constraints

The minimal-code standard for a change built from a ticket and its approved plan, whoever or whatever writes it. People approved that plan, so a line outside it is scope nobody reviewed, and it makes the change harder to read and to revert.

- Implement only what the ticket (and spec, when there is one) requires. No functionality, configuration, or flags that nothing asks for.
- Prefer the smallest change that makes the tests pass. Modify existing code before adding new code.
- No new files, modules, or dependencies unless the approved plan lists them. When the work shows that one is needed, ask the person before you add it, then update the plan.
- No abstraction for a single use. Extract a helper once three similar call sites exist, not before.
- No speculative generality: no interfaces with one implementation, no plugin points, no future-proofing.
- Handle the error cases the ticket or spec names. Do not add defensive handling for states that cannot occur.
- Reuse what the codebase already has (HTTP client, logger, test helpers) instead of adding a second one. Where the repository's own conventions ask for more than this standard (an interface for each service, a log line in each handler), the convention wins.
- Do not refactor outside the task. Note it for a separate ticket instead.
- No comments that restate the code, no docstrings on trivial functions, no logging nobody asked for.
- If you see a simpler approach than the plan's, propose it in the plan. When it appears after the plan is approved, ask the person before you change the approach, then update the plan and say so in the pull request.
- Before finishing, trace every added file, function, and dependency to the plan. Remove anything that does not trace.
- **Exception for security-sensitive code** (authentication, authorization, payments, secrets, trust boundaries): fail closed and validate all inputs, even where the ticket is silent.
