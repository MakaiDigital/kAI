---
name: accept
description: Accept a merged change in the integration environment. Verifies it against the spec, tries to break it, fixes what fails in a fix PR, and when it passes runs the retro and opens the cleanup PR that removes the ticket's working documents.
argument-hint: <TICKET-KEY>
disable-model-invocation: true
---

# Accept

Tests prove the code matches the criteria. Acceptance checks that the criteria matched the ticket, by watching the deployed feature run and trying to break it. When it passes, the ticket's working documents in `docs/specs/<KEY>/` are removed, what was learned is folded back into the repository, and the ticket is done.

The engineer runs this once the deployment to integration is complete. Do not wait for or detect deployments.

If the repository has no `.kai/config`, it does not use Kai. Say so and help directly. Below `KAI_LEVEL` 4, acceptance isn't part of the repository's flow: run it only if the person asks.

Write everything a person reviews by `${CLAUDE_PLUGIN_ROOT}/references/writing.md`.

## 1. Prepare

- The key comes from `$ARGUMENTS`. Acceptance happens after merge, so the branch usually no longer carries it; ask if it is missing. Work from the base branch, up to date.
- Read `docs/specs/<KEY>/spec.md` (its **Context** and **End-to-end verification**), the plan and evidence. With no spec, use the ticket and the plan.
- Confirm the integration environment and how to reach it, and that the change is there: the commit it reports as running (a version or health endpoint, if it has one) must contain the ticket's latest merge commit, which after a fix cycle is the fix PR's (`git merge-base --is-ancestor <merge commit> <deployed commit>`). If you cannot reach it, or it runs older code, say so and stop. Evidence from somewhere else is evidence of the wrong thing.
- Integration only. With no integration environment, say so and ask the person. Use production only when they say so, and then run only step 2's verification, within the limits they set (requests, accounts, data); skip step 3, and record in `accept.md` that it ran in production at their request. Without QA there is no Verdict: leave it Pending and hand back before the retro, since accepting without QA is their call.
- Use synthetic test data. Never record personal data, credentials, or tokens.

## 2. Verify

Start from `${CLAUDE_PLUGIN_ROOT}/templates/accept.md` and save it as `docs/specs/<KEY>/accept.md`. It is a working file: never commit it; its summary goes in the cleanup PR description. Run the spec's end-to-end steps exactly as written (curl sequence, contract test, UI walkthrough with browser tools if you have them), including each step the evidence's Observed table marks LATER, then every check each criterion needs, and record the command, the output, and the criteria it shows. If a step cannot be run as written, record that and why rather than improvising a different check: a procedure that does not work is a finding. A step only production can show (real traffic, a production alert) is the exception: record it as not run, for the release owner.

## 3. Try to break it

Try to break it yourself: you know how to drive the environment, and step 4 needs each break's exact steps and output. Hand the attempts to an agent in a fresh context only when this session wrote the code under test (for example in a fix cycle, or when `/kai:implement` ran in this session), and then give it the spec, the way into the environment, and every limit in this step and step 1. Go beyond the criteria: the unhappy paths, boundaries (empty, huge, duplicate, malformed), repeated and concurrent actions, another user's data, signed-out and wrong-permission access, interruption halfway, and anything the spec-critic noted as uncovered. Record each attempt and what happened, including the ones that held. Run against integration, a preview deployment, or a local production build, never production, and do not run anything destructive against shared data.

At the end, set **Verdict** in `accept.md` to Pass when every criterion held and no attempt broke the feature, otherwise Fail.

## 4. If something fails

A failure is a criterion that does not hold or a break that matters. A break in behavior that the spec's **Out of scope** names as an accepted risk is not a failure: record it in `accept.md` with who decided. One fix cycle covers every failure of this pass, because each cycle costs a plan approval, a review, a merge and a deployment:

1. Reproduce each failure and record the exact steps and output in `accept.md`.
2. Create the fix branch from the up-to-date base (`git fetch origin && git switch --no-track -c <KEY>-fix-<n> origin/<KAI_BASE_BRANCH>`, where `<n>` counts the cycles) and leave `accept.md` uncommitted. Fix them there yourself: follow `${CLAUDE_PLUGIN_ROOT}/references/implement.md` for `<KEY>` with the reproductions as the ticket text, through its step 8, so the fix PR is reviewed and Steward answers its reviewers. Each failing test is a reproduction as an automated test, in a new test file when the original test file is locked. The person approves the fix's plan, as always.
3. Tell the person to merge the fix PR once its reviews are answered and its checks pass. Once it is merged and they say it is deployed, start again from step 1 and re-run everything that failed plus the full verification. If the session ends first, the person runs `/kai:accept <KEY>` again.

After 3 fix cycles, or if a failure needs a decision rather than a fix (the spec is wrong, or the behavior is disputed), stop and hand back to the person with `accept.md` and what you tried. A criterion that was wrong goes back to `/kai:spec`.

## 5. When it passes: retro

First create the cleanup branch from the up-to-date base: `git fetch origin && git switch --no-track -c <KEY>-cleanup origin/<KAI_BASE_BRANCH>`. Then follow `${CLAUDE_PLUGIN_ROOT}/references/retro.md` for `<KEY>` there, before deleting anything, because it reads the ticket's spec, plan, evidence, reviews, and `accept.md`. It commits its instruction changes on this branch and lists the lessons that need a ticket.

## 6. Open the cleanup PR

On `<KEY>-cleanup`:

- First find what still cites the folder: `git grep -nE 'specs/<KEY>([^A-Za-z0-9_-]|$)' -- ':(exclude)docs/specs'`. Each hit points nowhere once the folder is gone. Fix the hits in Markdown files that `.kai/tiers` ranks low in one commit, `<KEY>: citations`: put the cited fact in the file, or cite the ticket key. Any other hit needs its own PR, because this one must stay low tier: list it for the person. Name each hit and what happened to it in the PR description.
- Delete only `docs/specs/<KEY>/`: `git rm -r` its tracked files, and commit that alone as `<KEY>: cleanup`, in the repository's form (`${CLAUDE_PLUGIN_ROOT}/references/writing.md`).
- The PR changes only Markdown: the citation fixes, this deletion, and the retro's instruction changes, each in its own commit so any one can be reverted alone. That keeps it low tier, so it passes every gate without an exemption; the retro puts changes to files `.kai/tiers` ranks higher in their own PR. Lessons that need a hook, script, setting, or workflow are listed for the person to ticket.
- Push with `git push -u origin <KEY>-cleanup` and open a PR titled like that commit. Its description holds what the files held, since they no longer will: the outcome, the verification and QA summary from `accept.md` (what was run, what was attempted, what failed and was fixed in which PR), and the retro's lessons with the evidence for each. End the description with the line `<!-- claude-pr-steward-disable -->`, which keeps PR Steward off this PR where the organization runs it. Then remove the untracked `accept.md`.

## 7. Leave the cleanup PR's reviews to the person

Do not hand this PR to Steward. It changes the team's rules (`CLAUDE.md`, `REVIEW.md`, skills), which a person approves, and a `/steward` watch does not commit changes to those files. When a reviewer asks for a change, the person asks for it in a session on this branch, and it is committed in the ordinary way.

## 8. Tell the person

Report: the PR link, what verification and QA covered and found, the fix PRs it took, the lessons applied and those listed for a ticket, and anything needing their decision. Merging the cleanup PR is the person's sign-off: once they merge it, the ticket is accepted and done from the implementation standpoint. Do not move or comment on the ticket in the tracker.
