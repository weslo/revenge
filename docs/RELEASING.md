# Cutting a release

This is how a Revenge release goes out, from choosing what goes in to checking that the file
reached CurseForge. Agents follow it through the `cut-release` skill
([`.claude/skills/cut-release/SKILL.md`](../.claude/skills/cut-release/SKILL.md)).

A release happens in two parts, with a stop between them:
1. A pull request prepares the release.
2. Once the owner says so, it's merged, tagged and checked.

The version comes from the tag alone. The packager writes it into both TOCs in place of
`@project-version@`, so nothing else gets a version bump.

## 1. Decide what goes in

- **See what's merged since the last release:**

  ```
  git fetch origin --tags
  git describe --tags --abbrev=0 origin/main
  git log --oneline <that tag>..origin/main
  ```

- **Changelog bullets:** every change a player would notice needs a bullet under `## Unreleased`
  at the top of `CHANGELOG.md`. Changes to the tests, the tools or the plan don't. The changelog
  is the release notes players read, on GitHub and CurseForge.
- **Open pull requests:** run `gh pr list` to see whether any are meant to make this release.
- **The version:** the owner names it. So far a new slice has raised the minor version (`v0.6.0`)
  and fixes the patch version (`v0.6.1`), though not strictly: `v0.6.2` added the map link.

## 2. Prepare it in a pull request

1. **Branch:** cut `feature/prepare-vX.Y.Z` from the latest `origin/main`. Agents work in a git
   worktree, because the game loads the main checkout through junctions.
2. **Changelog:** in `CHANGELOG.md`, rename the top heading `## Unreleased` to `## vX.Y.Z`.
   - Keep the bullets as they are.
   - Don't add an empty `## Unreleased` above it; the next change adds one.
3. **Checkpoint:** update the resume checkpoint in
   [`IMPLEMENTATION-MATRIX.md`](plans/revenge/IMPLEMENTATION-MATRIX.md) for the release:
   - **Updated** (at the top): what's released, with its pull requests.
   - **Updated by / at.**
   - **Repository / branch:** add "merged (pull request #N) and released as `vX.Y.Z`" to the
     list of releases.
   - **Last completed slice.**
   - **Current slice and pending edits:** "none", plus which in-game checks are still not run.
   - **Next executable action:** add any new V- rows to the list of in-game checks.
4. **Checks:** run the same checks CI runs, plus the changelog check for this version:

   ```
   luacheck .
   python -I tools/check_lua51.py
   .venv/Scripts/python.exe -I tests/run.py
   python -I -m unittest discover -s tools -p "test_*.py"
   python -I tools/check_changelog.py vX.Y.Z
   ```

   The README's Development section sets up `.venv`.

5. **Pull request:** open it, titled `Prepare vX.Y.Z: <what's in it>`. The body says:
   - what the release holds, with each change's pull request;
   - that it changes only documentation;
   - what isn't checked in game yet.

   If something else has to change for the release, give it a pull request of its own first.

Stop here. The owner reviews the pull request and decides when it merges.

## 3. Merge and tag, when the owner says so

1. **CI:** it passed on the pull request (`gh pr checks <N>`).
2. **Merge:** squash-merge with the subject `Prepare vX.Y.Z: <what's in it> (#N)`.
3. **Tag:** tag the squash commit on `main`, not the release branch's own commit, which the squash
   leaves behind. Each tag is annotated, with the message `Revenge vX.Y.Z: <what's in it>`:

   ```
   git checkout main
   git pull --ff-only origin main
   git log --oneline -1
   python -I tools/check_changelog.py vX.Y.Z
   git tag -a vX.Y.Z -m "Revenge vX.Y.Z: <what's in it>"
   git push origin vX.Y.Z
   ```

   `git log` should show the "Prepare vX.Y.Z" squash commit. Pushing the tag publishes the
   release.
4. **Cleanup:** delete the release branch, both locally and on GitHub.

## 4. Check what was published

The tag starts its own run of the Build workflow. Find it with
`gh run list --branch vX.Y.Z --limit 1` and wait for it with
`gh run watch <run-id> --exit-status`.

- **The run:** all three jobs pass: "Static checks and offline tests", "Build the package" and
  "Publish the release".
  - On a tag, the first job checks the changelog first (`tools/check_changelog.py`), so a wrong
    top section stops the run before anything is published.
- **GitHub:** `gh release view vX.Y.Z` shows a release that's neither a draft nor a pre-release.
  - It holds `Revenge-vX.Y.Z-forever.zip` and `release.json`, which is what instawow installs.
  - The release job's `check_package.py --release-json` has already checked both.
- **CurseForge:** the job passing isn't enough, because without the `CF_API_TOKEN` secret the
  packager skips the upload and the step still passes. Look for the upload in that step's log:

  ```
  gh run view <run-id> --log | grep 'Package and upload to CurseForge' | grep -E 'Uploading|Success'
  ```

  In PowerShell, use `Select-String` in place of each `grep`, without `-E`. Expect two lines:
  `Uploading Revenge-vX.Y.Z-forever.zip (1.60.1 release) to https://wow.curseforge.com/projects/1836789`,
  then `Success!`. The log masks the token; never print it or the secret.

## 5. After the release

- **Moderation:** the CurseForge file is Under Review on the project's **Files** tab until a
  moderator approves it. Only then does it show on the project page and in the CurseForge app.
- **The listing:** if the release adds or changes a feature that the CurseForge description
  lists, propose the new text. [`docs/curseforge/listing.md`](curseforge/listing.md) mirrors the
  live page, and both change only with the owner's approval.
- **In-game checks:** the ones the release carries stay "not run" in the matrix until someone
  plays it.
- **CurseForge's own packaging:** don't turn it on, nor its packaging webhook. Every release would
  then be uploaded twice ([listing notes](curseforge/listing.md#later-releases)).

## When something goes wrong

- **The tag's run fails before "Publish the release":** nothing went out.
  1. Delete the tag on GitHub and locally: `git push origin --delete vX.Y.Z`, then
     `git tag -d vX.Y.Z`.
  2. Fix the cause in a pull request.
  3. Tag the new squash commit.
- **The GitHub release is out, but the CurseForge step failed:** the cause is usually the token
  ([listing notes](curseforge/listing.md#later-releases)).
  - Once it's fixed, run `gh run rerun <run-id> --failed`.
  - That runs the whole release job again, the GitHub upload included. Check afterwards that the
    GitHub release still holds just its two files, and that the CurseForge upload succeeded.
  - Or upload the release's zip by hand on the **Files** tab, as the first file was.
- **A published tag:** never move it or reuse it. People may already have installed that version,
  so ship a fix as the next patch version.
- **A tag pushed by mistake:** if its run hasn't reached "Publish the release", cancel it
  (`gh run cancel <run-id>`), then delete the tag as above.
