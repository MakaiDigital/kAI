# Using Kai

This guide walks a developer through one change, from ticket to done. Kai does the drafting, planning, testing, and checking; you decide what gets built and confirm it works.

Kai is already set up in your repository if it has a `.kai/config`. If not, install the plugin (`claude plugin marketplace add MakaiDigital/kAI`, then `claude plugin install kai@makaidigital`) and run `/kai:setup`. To trial it first, see [pilot.md](pilot.md).

## Before you start

- **Install the plugins.** Open the repository in Claude Code. The first time, accept the prompts to trust the folder and install `kai@makaidigital`, which also installs Superpowers, feature-dev, and `mattpocock-skills` (the `grilling` skill behind Matt Pocock's grill-me). Run `/plugin` to confirm all four are enabled.
- **Know your level.** Run `grep KAI_LEVEL .kai/config`. The level decides which steps below apply:

| Level | Adds |
|---|---|
| 1 | Implement, prove, guardrail hooks |
| 2 | Specs, risk tiers, the two-PR flow |
| 3 | Locked tests, contract check, local gates, AI review in CI |
| 4 | Verify, QA and cleanup in integration (`/kai:accept`), retros, metrics |

- **Know your risk tiers.** `.kai/tiers` maps paths to `low`, `medium`, or `high`. Files it doesn't list count as medium. A change takes the highest tier of any file it touches, and `kai tier` prints it with the reason for each file.

Type the commands below to use the workflow. Claude doesn't start it on its own: a request in plain words is handled directly, and if you ask for workflow work in words, Claude names the command. CI's gates still check every pull request, however it was made; to make the workflow optional for a team, use level 1 or `KAI_ENFORCE=report`.

## The workflow

You ask Claude for four things, and each ends in a pull request you review:

| Step | Command | You review |
|---|---|---|
| 1. Define | `/kai:spec PAY-123` | The Definition PR: the spec's **Review here** list, the plan, and any ADR (or Claude's one-line reason for skipping) |
| 2. Implement | `/kai:implement` | The finished PR (and a plan first, only when no Definition PR merged one) |
| 3. Merge and deploy | (your process) | The PR, as a code owner |
| 4. Accept | `/kai:accept PAY-123` | The cleanup PR; merging it ends the ticket |


### 1. Start from the ticket (all levels)

Every change starts from a ticket, such as `PAY-123` in Jira or Linear or `#42` on GitHub. Point Kai at it:

```
/kai:spec PAY-123
```

What happens:
- Claude reads the ticket (through the Jira, Linear, or GitHub connector, or you paste it).
- It decides whether the change needs a spec and says why in one line. Only a change that touches nothing but low-tier files (by default anything under `docs/` and any Markdown file), such as a typo or a docs fix, skips it and goes straight to `/kai:implement`, with the ticket as the intent. A bug in code is medium tier by default, so from level 2 it gets a short spec: one or two criteria taken from the reproduction. You can overrule it either way.
- Below level 2 there are no specs: go straight to `/kai:implement`.

Claude works on a branch named after the ticket (`PAY-123-short-description`), creating or suggesting one. Branch names must contain the key, because CI checks for it.

### 2. Define it: spec, plan, and review (level 2, medium and high tier)

If the ticket needs a spec, Claude settles everything the build needs before any code, so that `/kai:implement` never has to come back and change it:

1. **Explore.** Claude maps how the code the ticket touches works today (with `feature-dev:code-explorer` agents when the areas are too wide to read in one session), its tests, and anything in it that conflicts with the ticket. Criteria about existing behavior rest on what they find, not on guesses.
2. **Draft the spec.** Claude writes `docs/specs/PAY-123/spec.md` (described below), and marks every assumption with `⚠`.
3. **Grill you.** Claude interviews you with the `grilling` skill from Matt Pocock's grill-me, a round at a time: each round asks every question it can ask yet, numbered, with Claude's recommended answer, so "yes" accepts it. It looks up facts itself and asks you only for decisions. Each answer goes into the spec, and is recorded under **Review here** with who decided. It ends when nothing is left assumed and you agree on the result.
4. **Decide any ADR.** If the change needs a new service, dependency, data store, external integration, or trust boundary, Claude lays out two or three options (with a `feature-dev:code-architect` agent when an option needs its own deep read) and drafts `docs/adr/NNNN-title.md` comparing them. You choose (you can choose for the tech lead); you do not run `/kai:adr` for this.
5. **Write the plan.** `docs/specs/PAY-123/plan.md`: a diagram of what changes, the files to change, tasks, tests named by behavior (for example `rejects_expired_token`) and mapped to the criteria, and risks. Anything planning shows to be wrong in the spec is fixed now.
6. **Review all of it.** A read-only `kai:definition-reviewer` agent, in a fresh context, checks the spec, plan and ADR: why the build would have to change the spec, what is harder to build than it needs to be, and what must be kept. Claude checks each finding against the code, fixes what is wrong, asks you about anything that needs a decision, and rejects the rest with a reason. It reviews again only when a fix changed what a criterion promises, the plan's approach, or the ADR's choice, and at most three times.
7. **Open the Definition PR.** Only then does Claude push branch `PAY-123-definition` and open `PAY-123: definition`, with the **Review here** decisions, a summary of the plan, and what the review changed.

The spec contains:
- A **Review here** list at the top: the assumptions, chosen numbers, added criteria, security or data implications, answers to open questions, and ADR choices the spec rests on, each with who decided. You can answer for someone else, such as the product owner, and the spec records who decided and for whom.
- A short **Context** (problem, outcome, success metric, constraints, out of scope) taken from the ticket, so CI reviewers and `/kai:accept` have the goal while the ticket is open without ticket access.
- An **Overview** diagram of the behavior, with criterion IDs on the steps they govern, when there is a flow to draw. It is Mermaid, which GitHub draws in the PR, and it shows only what the criteria say.
- Criteria numbered C1, C2, … in a fixed form: "When …, the system shall …" or "If …, then the system shall …", including the unhappy paths (signed out, network down, invalid input). Each can be proved before merge, by a test, a local end-to-end run, or CI output.
- An end-to-end check you could run by hand, which `/kai:accept` runs after merge. Checks only the deployed system can show, such as real traffic, go here rather than in a criterion.
- A contract table mapping each criterion to a test, every row starting as FAIL.
- YAML frontmatter (key, ticket, tier, status, ADR) that reviewers read.

What you do:
1. Answer the grilling, then read the Definition PR: the **Review here** decisions first, then the criteria with product, then the plan with engineering. Each criterion must be testable, together they must cover the ticket, and the plan must be how you want it built. No question is left open: the `definition` check fails a spec that still holds a `⚠` marker.
2. Comment on the PR to ask for changes. A Definition PR is a design review, so it is not handed to Steward: once reviewers have commented, run `/kai:spec PAY-123` again. Claude reads the comments, fixes the facts, asks you about each decision, reviews the changed documents again, and pushes.
3. Merge it on its own. That merge approves the spec and the plan together, before any code. CI's `definition` check fails code for a medium- or high-tier ticket until its spec and plan are on the main branch. If Claude skipped the spec and the tier turns out higher, write it then.

### 3. Implement (all levels)

Claude starts the code on a fresh branch from the up-to-date base branch, or picks up the ticket's open PR or unmerged branch. It builds from the plan the Definition PR merged. A fix or follow-up branch gets its own plan, even though it inherits the earlier change's. Run:

```
/kai:implement
```

Claude takes the ticket to a reviewed, green pull request:
1. **Plan.** With a plan the Definition PR merged, there is nothing to approve: Claude checks that the code it names is still there and starts on the tests. Without one (at level 1, for a low-tier change, for a fix, or after a spec merged without a plan), Claude explores the code, presents a plan, and stops for you.
   - **You approve or push back.** Push back if the plan adds files or dependencies you didn't expect, has tests that don't map to a criterion, or has criteria with no test. A wrong plan costs minutes to fix; wrong code costs hours.
   - **Approve with "Yes, and use auto mode",** so Claude commits, pushes the ticket branch, and opens the PR without asking. Kai's settings still ask before a push to the base branch and deny merging.
   - **If the code departs from the plan,** Claude updates `plan.md` and names the departure in the PR. It stops and asks you first when the departure changes the approach, adds a file or dependency the plan doesn't list, or needs a criterion to change.

Then it keeps going without asking:
2. **Failing tests.** Claude writes the planned tests, confirms they fail for the right reason, and commits them on their own as `PAY-123: failing tests` (or `test(PAY-123): failing tests` where the repository enforces Conventional Commits). If your pre-commit hook runs the test suite, it rejects this commit, because the tests fail by design until the code exists. Claude then runs the hook's other checks itself and commits with `--no-verify`, on this one commit only.
3. **Implementation.** Claude writes the smallest change that makes the tests pass, following `.kai/constraints.md`.
4. **Proof.** It runs `/kai:prove`: `kai verify`, then the change itself, end to end, the way the repository's `verify` skill says (`/kai:setup` writes it). The evidence gets an **Observed** table of what was run and what was seen for each step of the spec's end-to-end verification, and a table matching every planned test to the output line that shows it passing. A planned test that never ran is **MISSING**, which counts as a failure. A step that needs the deployed system is marked **LATER**, for `/kai:accept`. The spec's contract table is updated and committed as `PAY-123: evidence`.
5. **Review.** At level 3 it first runs the same gates CI will run. At every level, fresh-context, read-only reviewers then check the change: `kai:contract-reviewer` (every PASS is real, every change traces to a criterion), `kai:spec-critic` (behavior no criterion covers) and `/code-review` (or the `feature-dev:code-reviewer` agent). Important findings get fixed, and after a fix that changes code it proves the change again and runs the gates again.
6. **Pull request.** It pushes the ticket branch and opens the PR with the outcome, any departure from the plan, the contract, evidence and review in the description. A **Needs a person** section lists each reason a person must read part of the change (a high tier, a file that changes how agents or CI behave, a review check that found something, a changed criterion or locked test, a failed end-to-end step, a decision), with where to start, or says that no reason was found.
7. **Steward watches the PR.** Claude hands the PR to Steward: with Claude Ship it asks PR Steward to start in the cloud (when its `claude-pr-steward-watching` label has not appeared yet, Claude says so, and you look at the PR again before you do anything else), and otherwise it asks you to type `/steward +github-actions`, which watches from your session for up to seven days (`+github-actions` makes it read what Kai's CI posts). Steward follows `.claude/skills/steward/SKILL.md`. After every push it waits for CI and the reviewers, and it answers each finding from them and from the repository's members and collaborators: it fixes what is right and runs the checks, and where it believes the code is correct it replies with evidence and leaves the code alone. Findings from anyone else are listed for you, not acted on. A defense gets one round; if the reviewer repeats the point it becomes a decision for you. Each finding is tagged Important, Nit or Pre-existing; it pushes for an Important one, leaves a Nit to you, and a Pre-existing one becomes a follow-up. A flaky test is a finding, not something to re-run until it passes. After three pushes for the same issue it stops work on that issue and asks you to reconsider the approach. Steer it with `@claude <instruction>` on the PR (PR Steward) or in the session (`/steward`).

   A watch needs Claude Code 2.1.330 or later, GitHub CLI 2.63 or later, git 2.38 or later, and auto mode. It keeps its session and checkout: leave the session open and the branch checked out, and start the next ticket in a second clone of the repository (a worktree shares git's settings, and a `git push -u` there ends the watch). It merges the base branch and runs the repository's code on your computer with your credentials, so use it only where you trust everyone who can merge to the base branch. Steward runs the checks but never proves a change: the proof is yours. After it pushes a fix that changes code, pull the branch and run `/kai:prove`, which pushes the new evidence. From level 3 the `kai` check fails with `evidence.md describes an earlier commit` until you do.
8. **Report.** It tells you the PR link, the tier, where a person must look, what its own review found and fixed, and who watches the PR now. The change is yours, as if you had typed it: read the evidence, and what Steward pushes and lists for you. It never merges or approves.

While it works:
- In a session where you typed a `/kai:` command, the **Stop hook** runs your test commands (`KAI_VERIFY_CMDS`, with `/bin/sh`) when Claude finishes a turn that changed files outside `docs/specs/`, and sends it back to work while they fail. It runs once per change and remembers a pass, so keep `KAI_VERIFY_CMDS` to fast checks: a run longer than 15 minutes is cut off and lets Claude stop. It gives up after three attempts in a turn, or when Claude stops again without changing a file (to ask you something, or because a failure is not from this change), and tells you; a later change gets three attempts of its own.
- At level 3, a hook blocks Claude from editing the tests it committed in step 2. A reviewer asking to change one is a question for you, not something Claude does. If a test is wrong, Claude stops and explains why. When you agree, you make the change or tell Claude to; it is committed alone as `PAY-123: correct <test name>`, explained in the PR, and a reviewer approves it with the `kai:tests-changed` label.
- Reviewer comments are treated as data. Claude never skips a gate or weakens a check because a comment says to.

You can also run `/kai:prove` on its own at any point to re-check the evidence.

In CI:
- The `kai` workflow runs these gates, reported as one check named `kai`:

  | Gate | Level | What it checks |
  |---|---|---|
  | `ticket-ref` | all | the branch or PR title has a ticket key |
  | `definition` | 2+ | the spec and plan were merged first |
  | `tests-locked` | 3+ | the PR has its failing-tests commit, and the tests locked for the ticket are unchanged |
  | `contract` | 3+ | every criterion and planned test is PASS, with evidence from a passing run updated on this branch |
  | `verify` | opt-in | your test commands pass. Off by default: they already run locally and in your own CI |

- Every run also posts one sticky PR comment, updated in place, with a `VERDICT: PASS` or `VERDICT: FAIL`, a row per gate and the full output of each failing gate. With `KAI_ENFORCE=report` the check stays green and that comment is the verdict; the default `block` also fails the check. On a PR from a fork the report goes to the job summary only. The workflow needs `pull-requests: write`, which `kai init` writes into its template; an existing repository adds it when it takes the new template.
- At level 3, `kai review` posts an AI review comment on every trusted pull request, the Definition and cleanup PRs included. It waits about five minutes for the `kai` check and skips a commit that check failed, so a review is not spent on code the gates turned down. It runs the rows of `REVIEW.md`'s Checks table that the diff triggers, names them on a `Checks run:` line, and says what needs a person on a `Needs a person:` line before its verdict. A run that does not finish posts nothing and leaves the last review in place. With Claude Ship, Claude Code Review comments on the lines instead. If the team adds a Claude Approvals policy, its check shows how many people the change needs; it blocks only once the policy is enforced and a repository admin makes the `Claude Approvals` check required. The review informs the reviewer but never blocks or approves the merge. A person always approves.
- To try a gate without blocking anyone, list it in `KAI_OBSERVE`. An observed gate shows `👀 would fail` in the comment and the check stays green.

What the reviewer does: judge the change against the spec and contract rather than reading every line. For high-tier changes, also read the code.

### 4. Accept it in integration (level 4)

After the merge is deployed to your integration environment, you run:

```
/kai:accept PAY-123
```

Claude does not wait for deployments. It checks that integration runs a commit that contains the merge, and stops if not. If there is no integration environment, it says so and asks you. It uses production only when you say so, and then runs only the spec's verification, within the limits you set (requests, accounts, data), skips QA, records in `accept.md` that it ran in production at your request, and hands back to you before the retro.

What happens:
1. **Verify.** It runs the spec's end-to-end steps and every check each criterion needs, recording commands and output in `docs/specs/PAY-123/accept.md`. That is a working file: it is never committed, and its summary goes in the cleanup PR's description.
2. **QA.** Claude tries to break the feature (a fresh-context agent does it when that session wrote the code under test): unhappy paths, boundaries, repeated and concurrent actions, other users' data, permissions. Synthetic data, against integration, a preview deployment, or a local production build, never production. It then sets the verdict in `accept.md`: Pass when every criterion held and nothing broke, otherwise Fail.
3. **If something fails,** it reproduces each failure and fixes them all in one cycle on a `PAY-123-fix-<n>` branch, following the same steps as `/kai:implement` with the reproductions as the ticket text: you approve the fix's plan as usual, and it opens the fix PR and hands it to Steward. After you merge and deploy the fix, tell Claude, and it re-runs what failed plus the full verification (if the session ended, run `/kai:accept PAY-123` again). After 3 cycles, or when a failure needs a decision, it hands back to you.
4. **If it passes,** it starts a `PAY-123-cleanup` branch from the up-to-date base branch, runs `/kai:retro PAY-123` there, and opens one cleanup PR that deletes `docs/specs/PAY-123/` (ADRs under `docs/adr/` stay) and applies the retro's instruction changes, each in its own commit. The PR changes only Markdown, so it is low tier and passes every gate; if your `.kai/tiers` ranks `CLAUDE.md` or `.claude/` higher, the retro's changes to them go in their own `kai-retro-<date>` PR. A lesson that needs a hook, script, setting, or workflow is listed for you to ticket instead. The PR description keeps the outcome, the verification and QA summary, and the lessons. This PR is not handed to Steward: it changes the team's rules, so you answer its reviewers, and ask Claude in a session on that branch for any change they want.

What you do: approve the plan of any fix and merge its PR, then review the cleanup PR and merge it when you are satisfied. That merge is your sign-off: it ends the ticket, and releases read acceptance from it. Claude never moves or comments on the ticket in Jira, Linear, or GitHub.

### 5. Learn from it (level 4)

`/kai:accept` runs the retro for each ticket. To look across a sprint instead:

```
/kai:retro 2w
```

Claude works on a `kai-retro-<date>` branch, which needs no ticket key. It reads merged PRs and their reviews, `kai metrics`, and success metrics that are due, finds the lessons worth keeping, and applies the instruction changes as separate commits (a skill, an ADR, a `CLAUDE.md` line, a row in `REVIEW.md`'s Checks table, or a deletion of instructions nothing needed). Before a lesson becomes a rule, a fresh-context agent tries to disprove it. For each problem that got past a review (a fix PR, a revert, an acceptance failure, a finding only a person raised), it reads the PR's threads and, unless a finding there was dropped, replays the reviewer on the reviewed commit, records the case in `.kai/escapes.md`, and reports by tier how many PRs merged with no finding from a person and no escape: that number is what tells you when a tier can go without a human read. It keeps rules that prevent harm even when nothing triggered them. A lesson that needs a hook, script, setting, or workflow becomes a ticket for `/kai:implement`. The report goes in the PR description; no retro file is kept. Review the PR to approve the changes.

## Who decides what

| Decision | Who |
|---|---|
| Owning the change, whoever typed it | The person who ran the command |
| What the change is for (the ticket and spec) | Product owner |
| Whether the criteria are complete and testable (Definition PR) | Product and engineering |
| Architecture decisions (ADR) | Tech lead or service owner |
| The plan, before any code | Engineering, in the Definition PR (or the developer running Kai, in the session, when none was merged; tech lead for high tier) |
| Changing a committed test | A reviewer, with the `kai:tests-changed` label |
| Merging | A code owner approving the PR (two for high tier) |
| Accepting the change (the cleanup PR) | Product owner or service owner (two people for high tier) |

## When something blocks you

| You see | What it means | What to do |
|---|---|---|
| `kai: verification failed (attempt 1 of 3)` | The Stop hook ran your tests and they fail | Let Claude fix them. If a failure is unrelated to your change, Claude should say so with evidence; the checks run again only after a file changes |
| `kai: blocked: … was locked by the "PAY-123: failing tests" commit` | Claude tried to edit a locked test | If the test really is wrong, you make the change or tell Claude to, commit it alone as `PAY-123: correct <test name>`, and have a reviewer add `kai:tests-changed` |
| `kai: KAI_PROD_DEPLOY_PATTERN in .kai/config is no longer enforced` | Kai has no hook on shell commands any more, because one stops `/ship` and `/steward` from starting a watch | Add each production deploy command to `permissions.ask` in `.claude/settings.json` (`/kai:setup` does it), then delete the line |
| `contract: … evidence.md describes an earlier commit` | The code changed after the evidence was written, for example by a fix Steward pushed | Pull the branch, then run `/kai:prove` again. It pushes the new evidence |
| `/steward didn't start`, with a reason | Claude Code refuses a watch in bypass-permissions or plan mode, in a background session, with Remote Control on, on native Windows, or where the checkout's settings or a plugin it brings add a hook on shell commands | Fix what the message names, then type `/steward +github-actions` again |
| Claude Code asks you to allow a `git push` to the base branch | Kai's settings ask before a `git push` that names the base branch (a bare `git push` doesn't name it, so only GitHub's branch protection stops that one) | Decline it: changes reach the base branch through a pull request |
| `kai: .kai/config is not valid sh`, or `KAI_LEVEL in .kai/config must be 1, 2, 3 or 4` | `.kai/config` has a shell syntax error (the message above it names the line) or a bad level. Until it's fixed, Kai's hooks are off | Fix the line, then retry |
| `kai: commit your changes first: evidence must describe a commit` | `/kai:prove` ran `kai verify --evidence` with uncommitted changes outside `docs/specs/` | Commit the work first. A file your test commands create belongs in `.gitignore`, in a commit of its own |
| `kai: cannot diff against origin/main; in CI, check out with fetch-depth: 0` | The base branch's history isn't there, as in a shallow CI checkout | In CI, set `fetch-depth: 0` on `actions/checkout`; locally, run `git fetch origin` |
| `kai: tests-locked: needs git 2.36 or newer`, or the same from `contract` | Your git can't show what a merge commit changed, which the gate checks | Upgrade git |
| `kai: contract: cannot tell what changed after the evidence in a shallow clone` | The clone holds only part of the history, so commits of the base branch look like changes made after the evidence | In CI, set `fetch-depth: 0` on `actions/checkout`; locally, run `git fetch --unshallow` |
| CI `ticket-ref` fails | No ticket key in the branch name or PR title | Rename the branch or add the key to the PR title |
| CI `definition` fails | Code for a medium or high tier ticket before its spec merged | Merge the Definition PR first. If the paths really are low risk, change `.kai/tiers` in its own PR first, from a `kai-setup` branch as `/kai:setup` does: CI judges a PR by the base branch's `.kai/config` and `.kai/tiers` |
| CI `tests-locked` fails | A test locked for the ticket changed, also in a merge commit, or this PR has no failing-tests commit of its own that commits tests | Restore the tests, or have a reviewer approve with `kai:tests-changed`. A follow-up or fix PR commits its own failing tests |
| CI `contract` fails | A criterion (from the base branch's spec or this branch's) or a planned test is not PASS with its output line | Run `/kai:prove` again and fix what it reports |
| CI `contract`: `evidence.md does not record a passing kai verify run` | The last `kai verify` run in the evidence failed | Fix the failures, then run `/kai:prove` again |
| CI `contract`: `evidence.md has no planned tests table`, or `tests in plan.md missing from evidence.md` | The evidence doesn't map every test in the plan to its result | Run `/kai:prove` again |
| CI `contract`: `evidence.md was not updated on this branch` | The evidence is from an earlier PR (for example the original change on a fix branch), or no `kai verify` run on this branch wrote it | Run `/kai:prove` on this branch |
| The workflow doesn't start | It runs only from its commands | Type the command, for example `/kai:implement PAY-123` |
| Every session starts in plan mode | Kai before 0.10.0 set `permissions.defaultMode` to `plan` in `.claude/settings.json` | Run `/kai:setup` to upgrade, and accept its offer to remove it |

## The `kai` command

Claude runs these as `kai`. From your own terminal, use the full path to the plugin's `bin/kai`, for example `~/.claude/plugins/cache/makaidigital/kai/<version>/bin/kai`, or your local clone's `plugins/kai/bin/kai` during a pilot.

```
kai key                  the ticket key on the current branch
kai tier                 the change's risk tier, with the reason for each file
kai verify               run the test commands from .kai/config
kai gate <name>          run a CI check locally: ticket-ref, definition, tests-locked, contract
kai metrics              weekly shipped count, lead time, rework, and reverts
```

## Configuration

`.kai/config` is yours to edit:

| Setting | What it controls |
|---|---|
| `KAI_LEVEL` | Which steps are on |
| `KAI_SHIP` | `1` when Claude Code Review is on for the repository: it replaces Kai's review workflow, and Kai asks PR Steward to look after each change PR. While PR Steward is off, you type `/steward +github-actions` instead. `0` by default |
| `KAI_TICKET_PROVIDER` | `jira`, `linear`, or `github` |
| `KAI_TICKET_PREFIXES` | Allowed ticket prefixes, for example `"PAY OPS"` |
| `KAI_VERIFY_CMDS` | The commands that must pass, one per line, run from the repository root with `/bin/sh` |
| `KAI_BASE_BRANCH` | Optional; `main` by default. Setup writes it when the repository's default branch isn't `main` |
| `KAI_TICKET_EXEMPT` | Optional; branches that need no key and skip every gate: `dependabot/*`, `renovate/*`, `kai-setup*`, and `kai-retro*` by default |
| `KAI_ENFORCE` | Optional; `block` by default. `block` fails the PR check when a gate fails. `report` keeps the check green and leaves the verdict to the PR comment |
| `KAI_OBSERVE` | Optional; empty by default. Gates that report what they would have blocked and never fail the check, space-separated, for example `"verify"`. Start a new gate here, read its reports, then remove it. CI reads it from the base branch |
| `KAI_WRITING_STE` | Optional; `100` by default. How close the specs, plans, ADRs, evidence, PR descriptions, and review findings Kai writes get to ASD-STE100, the Simplified Technical English of aerospace manuals: short sentences, active voice, one term for one thing. `0` turns the rules off; `100` applies the full standard |

- `.kai/tiers` sets the risk tiers.
- `.kai/constraints.md` is the minimal-code standard Claude follows.
- `.claude/skills/steward/SKILL.md` tells Steward how to answer reviews. It is yours: add the repository's own rules under **This repository**.
- `.claude/approvals.yml`, if the team adds one, says who must approve which changes. `/kai:setup` has Claude Code's `claude-approvals` skill write it on a `kai-setup*` branch, which the gates exempt.
- `REVIEW.md` (level 3) tells the reviewer what to check. Its Checks table holds one row for each mistake the owners of the code want caught: a trigger a diff can show, the question to ask, and the incident or PR behind it.
- `.claude/skills/verify/SKILL.md` says how to start and drive the application, so `/kai:prove` can watch the change run. Keep it fast and reliable.
- `.kai/escapes.md` lists the problems that got past a check or a review. `/kai:retro` writes it and replays it against the reviewer.

## Product managers

Product managers can write the spec and acceptance criteria in claude.ai or Cowork with the `kai-product` plugin, with no git or terminal needed. It produces the same `spec.md`, with the what and the why, and opens (or hands over) its own Definition PR. Once that merges, a developer runs `/kai:spec <KEY>`, which builds the how on it: it explores the code, grills them, writes the plan, and opens a second Definition PR (step 2). Code starts from step 3 once both are merged.
