---
name: release
description: Publish Shoko's Hackage packages (shoko-core, then shoko-cli) under one shared PVP version and one v<version> tag, create the GitHub release, and record it in Mori.
argument-hint: "[major|minor|patch]"
disable-model-invocation: true
allowed-tools: Read, Bash, Edit, Glob, Grep, Write, AskUserQuestion
---

# Shoko Release Skill

Publish Shoko's Hackage packages following the Haskell **PVP** (`A.B.C.D`).
All published packages **share one version**. Every release run releases
both of them together, with one commit, one tag, one GitHub release, and one
Mori release.

## Versioning Strategy (PVP)

The Haskell PVP version format is `A.B.C.D`:

- `A.B` is **major**: breaking API changes (removed or renamed exports,
  changed types, changed semantics, a new result schema version).
- `C` is **minor**: backwards-compatible API additions (new exports, new
  modules, new instances).
- `D` is **patch**: bug fixes, documentation, internal-only changes,
  performance improvements.

**shoko-core and shoko-cli share a version.** Both packages get the same
version, even if only one of them changed. Base the bump on the most
significant change in either package. For example, a breaking change in
shoko-core means a major bump for both.

> **Aligning the versions on the first release.** Neither package has been
> released yet. shoko-core is at `0.3.0.0` and shoko-cli is at `0.2.0.0`. The
> first release is **`0.3.0.0` for both**: raise shoko-cli's `version:` to
> `0.3.0.0` and don't bump shoko-core. Tag it `v0.3.0.0`.

## Packages (in dependency order)

Publish in this order because of the inter-package dependency:

1. **shoko-core** (`shoko-core/`) is the core framework. It has no internal dependencies.
2. **shoko-cli** (`shoko-cli/`) depends on `shoko-core` (`>=A.B && <A.(B+1)`).

These packages are **NOT released** to Hackage. They keep their own versions
and are never uploaded or tagged. You still have to update their `shoko-core`
bounds (step 3) so the workspace keeps building:

- **shoko-kafka-adapter** can't be published. It depends on `rdkafka-hs`, a git
  `source-repository-package` in `cabal.project` that is **not on Hackage**. A
  package can't be built from Hackage unless all of its dependencies are on
  Hackage.
- **shoko-postgres-adapter**, **shoko-http-adapter**, **shoko-email-adapter**,
  **shoko-event-store**, **shoko-event-store-sql**, **shoko-kiroku-adapter**, and
  **shoko-message-db-adapter** have no such blocker, but publishing them hasn't
  been decided. Don't publish them unless the user asks.
- **shoko-event-store-conformance** contains only tests.

## Arguments

`$ARGUMENTS` is optional:

- `major`, `minor`, or `patch` sets the bump level for the shared version.
- If you omit it, infer the bump level from the changes (step 2).

## Steps

### 1. Determine what changed since the last release

- Read the current versions from `shoko-core/shoko-core.cabal` and
  `shoko-cli/shoko-cli.cabal`.
- Find the latest release tag: `git tag --list 'v*' --sort=-v:refname | head -1`.
  Tags are annotated and look like `v<version>`, for example `v0.3.0.0`.
- **First release** (no `v*` tag yet): use the alignment rule above. The
  version is `0.3.0.0`, so skip step 2's bump.
- Otherwise, list the commits since the last tag for each published package:
  - `git log --oneline v<last>..HEAD -- shoko-core`
  - `git log --oneline v<last>..HEAD -- shoko-cli`

Present a summary of the current version, the last tag, and the commits for
each package. If neither published package has commits since the last tag,
tell the user there is nothing to release and stop.

### 2. Determine the next shared version using PVP

- If `$ARGUMENTS` is `major`, `minor`, or `patch`, use that bump level.
- Otherwise infer the bump level from the commits across **both** packages,
  and use the highest level found:
  - "breaking", "remove", "rename", "change type", `feat!` or `fix!`, or a new
    result schema version → **major**
  - "add", "new", "feature", "export" → **minor**
  - "fix", "docs", "refactor", "internal", "test", "chore" → **patch**
- Increment the version:
  - **major**: bump `B` and reset `C` and `D` to 0 (`0.3.0.0` → `0.4.0.0`)
  - **minor**: bump `C` and reset `D` to 0 (`0.3.0.0` → `0.3.1.0`)
  - **patch**: bump `D` (`0.3.0.0` → `0.3.0.1`)

Present the proposed version and the reason for it. **Ask the user to
confirm** before you edit anything.

### 3. Update versions, internal bounds, and changelogs

#### Versions

- Set `version:` to the new shared version in both
  `shoko-core/shoko-core.cabal` and `shoko-cli/shoko-cli.cabal`.
- Leave the versions of the adapter and event-store packages alone.

#### Internal dependency bounds

- `shoko-cli` and every adapter and event-store package declare
  `shoko-core >=0.3 && <0.4`. When the major (`A.B`) changes, update that bound
  to `>=A.B && <A.(B+1)` in **every** file listed by
  `git grep -l 'shoko-core >=' -- '*.cabal'`.

#### Changelogs

There are three changelogs:

- **`CHANGELOG.md` (repo root)** holds the project-wide release notes. GitHub
  and Mori read their notes from it. If it doesn't exist yet, create it at the
  first release. Use the same heading style as the package changelogs: a
  `# <version>` section per release and no title above them.
- **`shoko-core/CHANGELOG.md`** ships to Hackage and is already listed in
  `extra-doc-files`.
- **`shoko-cli/CHANGELOG.md`** ships to Hackage. It doesn't exist yet. At the
  first release, create it and add `extra-doc-files: CHANGELOG.md` to
  `shoko-cli.cabal`.

In each changelog, add a `# <version>` section at the **top**, above the
older entries. Each package changelog describes only that package's changes.
The root section summarizes the whole release. Match the existing style:
short prose paragraphs, like the entries in `shoko-core/CHANGELOG.md`.

**The root section becomes the permanent Mori release notes.** That means:

- It must be final before the tag is created, because the notes are taken from
  the tagged commit.
- It must not contain secrets, private hostnames or addresses, or customer
  details.
- Use exactly one `# <version>` heading per version.
- Add a `## Breaking Changes` heading inside the section **only** when the
  release has breaking changes. Mori marks a release as breaking when that
  heading is present. In the root changelog, don't use an inline "Breaking:"
  paragraph instead of the heading.

Show the user **all** changes (versions, bounds, changelog text) for review
before committing.

### 4. Verify (mandatory gates; all run before the tag)

Run these in order and stop at the first failure:

1. `just fmt` formats everything (`nix fmt -- --formatters cabal-gild`, then
   `nix fmt`: fourmolu, cabal-gild, nixpkgs-fmt). Check that the tree is clean
   afterward.
2. `cabal build all` must succeed. The workspace builds with `-Werror`.
3. `cabal test shoko-core-test shoko-cli-test` runs the pure unit suites. The
   adapter, kafka, event-store, and email suites need external
   infrastructure, so they aren't release gates.
4. `nix flake check` runs the treefmt and pre-commit gates.
   - Run `git add` on new files first (the root `CHANGELOG.md`,
     `shoko-cli/CHANGELOG.md`). Nix evaluates the git tree, so it can't see
     untracked files.
5. Run `cabal check` in each published package directory (`shoko-core/`,
   then `shoko-cli/`). Hackage would reject a package that fails it, and you
   can't fix that after the tag is pushed.

If any gate fails, fix the problem before you continue.

### 5. Commit, tag, and push

- Stage the modified `.cabal` and `CHANGELOG.md` files.
- Create one Conventional Commits commit with the message
  `chore(release): <version>`. In the body, summarize the release and explain
  why you chose that bump level.
- Create one annotated tag: `git tag -a v<version> -m "Release <version>"`.
- Push the commit and the tag: `git push && git push origin v<version>`.

### 6. Publish to Hackage (in dependency order)

For each package, in order (`shoko-core`, then `shoko-cli`):

1. `cd <pkg-dir>`.
2. Run `cabal sdist`, then
   `cabal upload --publish <dist-newstyle/sdist/<pkg>-<version>.tar.gz>`.
   This publishes the source distribution and **cannot be undone**.
3. Run `cabal haddock --haddock-for-hackage --haddock-hyperlink-source --haddock-quickjump`,
   then `cabal upload --publish --documentation <docs-tarball>`. This
   publishes the Haddock docs.
4. Report the Hackage URL: `https://hackage.haskell.org/package/<pkg>-<version>`.

> You need Hackage upload rights for each package and `cabal upload`
> credentials (in `~/.config/cabal/config` or the `HACKAGE_*` environment
> variables). The first upload of a package creates it on Hackage.

Then present this summary:

| Package | Version | Hackage URL |
|---------|---------|-------------|
| shoko-core | … | https://hackage.haskell.org/package/shoko-core-… |
| shoko-cli | … | https://hackage.haskell.org/package/shoko-cli-… |

### 7. Create the GitHub release

Create the GitHub release once **both** Hackage uploads have succeeded:

```bash
gh release create v<version> --title "v<version>" --notes "$(cat <<'EOF'
## Packages

| Package | Hackage |
|---------|---------|
| shoko-core | https://hackage.haskell.org/package/shoko-core-<version> |
| shoko-cli | https://hackage.haskell.org/package/shoko-cli-<version> |

## What's Changed

<the root CHANGELOG.md section for this version>
EOF
)"
```

Report the GitHub release URL.

### 8. Record the release in Mori

Do this last, after the tag is pushed, both Hackage uploads have succeeded,
and the GitHub release exists. Nothing records tags automatically:

1. Run `./scripts/record-release.sh --show v<version>` and check the notes and
   metadata. This command writes nothing.
2. Run `./scripts/record-release.sh v<version>`. It records the release in Mori
   with the root `CHANGELOG.md` section as its notes.
3. Check the result with `mori registry release show shinzui/shoko <version>`.

If this step fails, the release is already out. Fix the cause and run the
same command again, which is safe to repeat. **Don't** tag or upload again.

## Important

- **Confirm the version and the changelog text with the user before
  committing.** Create the commit and the tag only after the user approves.
- shoko-core and shoko-cli always share one version and one `v<version>` tag.
- Always publish in dependency order: `shoko-core`, then `shoko-cli`.
- Never skip the gates (`just fmt`, `cabal build all`, the unit tests,
  `nix flake check`, `cabal check`). All of them run before the tag.
- If any step fails, **stop and report the error.** Don't continue.
- If the shoko-core upload fails, **don't** upload shoko-cli.
- Never upload or tag the adapter and event-store packages. See "Packages" for
  the reasons.
- `cabal upload --publish` can't be undone, and Hackage never accepts the same
  version number twice.
- Record the release in Mori last. Mori keeps recorded releases and their
  notes permanently.
