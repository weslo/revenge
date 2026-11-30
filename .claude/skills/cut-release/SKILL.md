---
name: cut-release
description: Cut a Revenge release by following docs/RELEASING.md. Prepare vX.Y.Z in a pull request; then, only when the owner says so, merge it, tag it, and check the GitHub release and the CurseForge upload. Use when asked to "prepare vX.Y.Z", "cut a release", "release this", "ship it to CurseForge", or to "merge and tag" a release pull request.
---

# Cutting a Revenge release

The steps are in [`docs/RELEASING.md`](../../../docs/RELEASING.md), checked in next to the
workflow they describe. Read it at the start, every time, and follow it. This file covers how an
agent runs those steps. Whatever the owner says in the moment wins over both files.

## Where to stop

The owner makes three decisions. Stop before each one and ask, unless their message already
made it:

1. **Merging the release pull request.** "Prepare vX.Y.Z" means getting as far as an open pull
   request, not merging it.
2. **Pushing the tag.** A pushed tag publishes to GitHub and CurseForge at once, and a published
   tag is never moved. "Merge and tag" is approval for both 1 and 2.
3. **Changing the CurseForge listing.** Propose the text; don't edit `docs/curseforge/listing.md`
   or the live page.

Don't choose the version yourself. Suggest one only when asked.

## How to work

- **Template:** the last release's pull request is the model. Find it with
  `gh pr list --state merged --search "Prepare v in:title" --limit 1`, then read it with
  `gh pr view <N>`.
- **Worktree:** work in a git worktree on `feature/prepare-vX.Y.Z`, cut from `origin/main`.
  - Never switch the main checkout's branch: the game loads it through junctions (the matrix's
    resume checkpoint says how).
  - To tag, first fast-forward the main checkout (`git -C <main checkout> pull --ff-only origin main`).
  - Then tag the squash commit by its hash: `git tag -a vX.Y.Z -m "…" <sha>`.
- **Line endings:** keep each file's line endings when you edit it. Windows checkouts have CRLF.
- **Waiting on CI:** wait in the background with `gh run watch <run-id> --exit-status`. Don't
  poll.
- **Secrets:** never read, print or ask for `CF_API_TOKEN` or any other token. Check the
  CurseForge upload by its log lines only. If the token needs replacing, the owner does that
  (listing notes, "Later releases").
- **When a step fails:** follow "When something goes wrong" in the checklist. Deleting a tag that
  hasn't published is safe. Anything that touches a published release needs the owner first.

## What to report

- **After preparing:** the pull request's link, what the release holds, and what isn't checked in
  game.
- **After merging and tagging:**
  - the squash commit and the tag;
  - the run's three jobs;
  - the GitHub release's files;
  - CurseForge's upload line and `Success!`, and that the file now waits for a moderator;
  - what was cleaned up.

  Say plainly anything that didn't go to plan.
