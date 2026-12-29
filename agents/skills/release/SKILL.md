---
name: release
description: Publish Shoko's Hackage packages following the PVP. shoko-core and shoko-cli share one version and a v<version> tag; each adapter and event-store package has its own version and <pkg>-v<version> tag. Publishes in dependency order, creates GitHub releases, and records v<version> releases in Mori.
argument-hint: "[major|minor|patch]"
disable-model-invocation: true
allowed-tools: Read, Bash, Edit, Glob, Grep, Write, AskUserQuestion
---

# Shoko Release Skill

Publish Shoko's packages to Hackage following the Haskell **PVP**
(`A.B.C.D`). There are two release groups:

- **The core group:** `shoko-core` and `shoko-cli` share one version and one
  `v<version>` tag. That tag is the project's release. It gets a GitHub
  release and is recorded in Mori.
- **The component packages:** each adapter and event-store package has its
  **own** version and its own `<pkg>-v<version>` tag, for example
  `shoko-http-adapter-v0.2.0.0`. Each tag gets a GitHub release. Mori doesn't
  record them, because Mori keeps one release history per project and that
  history is the `v<version>` tags.

A release run releases every published package that changed since its last
tag, whichever group it is in. It uses one commit, and all tags point at that
commit.

## Versioning Strategy (PVP)

The Haskell PVP version format is `A.B.C.D`:

- `A.B` is **major**: breaking API changes (removed or renamed exports,
  changed types, changed semantics, a new result schema version).
- `C` is **minor**: backwards-compatible API additions (new exports, new
  modules, new instances).
- `D` is **patch**: bug fixes, documentation, internal-only changes,
  performance improvements, and dependency-bound updates that need a new
  upload.

**shoko-core and shoko-cli share a version.** Both get the same version, even
if only one of them changed. Base the bump on the most significant change in
either one.

**Component packages version independently.** Bump each one only for its own
changes.

## Packages (in dependency order)

Publish in this order. Each package comes after every package it depends on,
including the dependencies of its test suites:

| # | Package | Directory | Group | Internal library deps |
|---|---------|-----------|-------|-----------------------|
| 1 | shoko-core | `shoko-core/` | core | none |
| 2 | shoko-cli | `shoko-cli/` | core | shoko-core |
| 3 | shoko-postgres-adapter | `shoko-postgres-adapter/` | component | shoko-core |
| 4 | shoko-http-adapter | `shoko-http-adapter/` | component | shoko-core (its tests use shoko-postgres-adapter) |
| 5 | shoko-email-adapter | `shoko-email-adapter/` | component | shoko-core (its tests use shoko-http-adapter) |
| 6 | shoko-event-store | `shoko-event-store/` | component | shoko-core |
| 7 | shoko-event-store-sql | `shoko-event-store-sql/` | component | shoko-core, shoko-event-store, shoko-postgres-adapter |
| 8 | shoko-kiroku-adapter | `shoko-kiroku-adapter/` | component | shoko-core, shoko-event-store, shoko-event-store-sql |
| 9 | shoko-kafka-adapter | `shoko-kafka-adapter/` | component | shoko-core, shoko-event-store |

**shoko-kafka-adapter has a precondition.** It can be published only once it
builds against `rdkafka-hs` from Hackage. Check both of these before including
it in a run:

- `cabal.project` has no `source-repository-package` for `rdkafka-hs`.
- The `rdkafka-hs` bound in `shoko-kafka-adapter.cabal` admits a version that
  is on Hackage (`cabal info rdkafka-hs`). Hackage has 1.1.0.0 and later. A
  `<1.1` bound only matches the old git-only 1.0.0.1.

If either check fails, **leave shoko-kafka-adapter out of the run** and tell
the user that it is waiting for the move to `rdkafka-hs` from Hackage. Don't
change its bound or remove the pin as part of a release. That is a code
change with its own tests.

These packages are **never released**, uploaded, or tagged. Still keep their
internal bounds current (step 3) so the workspace keeps building:

- **shoko-message-db-adapter** stays internal. The user chose not to publish it
  for now.
- **shoko-event-store-conformance** contains only tests. It holds the shared
  Kiroku and Message DB contract suite.

## Arguments

`$ARGUMENTS` is optional:

- `major`, `minor`, or `patch` sets the bump level for every package released
  in this run.
- If you omit it, infer the bump level for each package from its changes
  (step 2).

## Steps

### 1. Determine what changed since each package's last release

- Read each published package's current `version:` from its `.cabal` file.
- Find the last tags:
  - Core group: `git tag --list 'v*' --sort=-v:refname | head -1`
  - Each component: `git tag --list '<pkg>-v*' --sort=-v:refname | head -1`
- **First release** (no tag yet): release the package at the version in its
  `.cabal` file, with no bump. The component packages start at `0.2.0.0`.
  For the core group, the first release is **`0.3.0.0` for both**: raise
  shoko-cli's `version:` from `0.2.0.0` to `0.3.0.0`, and don't bump
  shoko-core.
- Otherwise, list the commits since the last tag:
  - Core group: `git log --oneline v<last>..HEAD -- shoko-core shoko-cli`
  - Component: `git log --oneline <pkg>-v<last>..HEAD -- <pkg-dir>`
- Check the shoko-kafka-adapter precondition (see "Packages").

Present one summary table:

| Package | Current version | Last tag | Commits since | Action |
|---------|-----------------|----------|---------------|--------|
| shoko-core / shoko-cli | … | `v…` or "none (first release)" | … | release / skip |
| shoko-postgres-adapter | … | … | … | release / skip |
| … | | | | |
| shoko-kafka-adapter | … | … | … | release / skip / blocked (rdkafka-hs) |

If nothing can be released, tell the user and stop.

### 2. Determine the next versions using PVP

For each package being released, skipping first releases:

- If `$ARGUMENTS` is `major`, `minor`, or `patch`, use that bump level.
- Otherwise infer the bump level from that package's commits. For the core
  group, use the commits to both shoko-core and shoko-cli, and take the
  highest level:
  - "breaking", "remove", "rename", "change type", `feat!` or `fix!`, a
    `BREAKING CHANGE:` footer, or a new result schema version → **major**
  - "add", "new", "feature", "export" → **minor**
  - "fix", "docs", "refactor", "internal", "test", "chore" → **patch**
- Increment the version:
  - **major**: bump `B` and reset `C` and `D` to 0 (`0.3.0.0` → `0.4.0.0`)
  - **minor**: bump `C` and reset `D` to 0 (`0.3.0.0` → `0.3.1.0`)
  - **patch**: bump `D` (`0.3.0.0` → `0.3.0.1`)

**Major bumps spread downstream.** A major bump of a package moves its bound
in every package that depends on it (step 3). A package that is already on
Hackage then needs a new release with the new bound, at least a patch bump,
even if its own code didn't change. For example, a major bump of shoko-core
means every published component is released in that run. Add those packages
to the plan.

Present every proposed version and the reason for it. **Ask the user to
confirm** before you edit anything.

### 3. Update versions, internal bounds, and changelogs

#### Versions

- Set `version:` in each released package's `.cabal` file. Set the same core
  group version in both `shoko-core/shoko-core.cabal` and
  `shoko-cli/shoko-cli.cabal`.
- Don't change the versions of shoko-message-db-adapter or
  shoko-event-store-conformance.

#### Internal dependency bounds

For every package whose **major** (`A.B`) changes, update its bound to
`>=A.B && <A.(B+1)` in **every** `.cabal` file that depends on it. This
includes test suites and the internal packages. Find them with:

```bash
git grep -n '<pkg> >=' -- '*.cabal'
```

For example, `shoko-core >=0.3 && <0.4` appears in shoko-cli and in every
adapter and event-store package. `shoko-event-store >=0.2 && <0.3` appears in
event-store-sql, kiroku, message-db, kafka, and conformance.

If a package starts using new API from a dependency, raise its lower bound to
the version that added that API.

#### Changelogs

- **Every released package** has its own `<pkg-dir>/CHANGELOG.md`, which ships
  to Hackage. Only `shoko-core/CHANGELOG.md` exists so far. When you release a
  package for the first time, create its changelog and add
  `extra-doc-files: CHANGELOG.md` to its `.cabal` file if it isn't there. Add
  a `# <version>` section at the **top**, describing only that package's
  changes. Match the style of `shoko-core/CHANGELOG.md`: short prose
  paragraphs.
- **The root `CHANGELOG.md`** gets a `# <version>` section only when the core
  group is released. Create it at the first core release, with the same
  heading style and no title above the sections. The section summarizes the
  release. If component packages ship in the same run, end the section with a
  line that lists them with their versions.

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

### 4. Verify (mandatory gates; all run before any tag)

Run these in order and stop at the first failure:

1. `just fmt` formats everything (`nix fmt -- --formatters cabal-gild`, then
   `nix fmt`: fourmolu, cabal-gild, nixpkgs-fmt). Check that the tree is clean
   afterward.
2. `cabal build all` must succeed. Every package builds with `-Werror`.
3. `cabal test shoko-core-test shoko-cli-test` runs the pure unit suites. The
   adapter, email, event-store, and Kafka suites (`just test-adapters`,
   `just test-email`, `just test-event-stores`, `just test-kafka`) need
   external infrastructure. Run the ones for the components you are releasing
   when that infrastructure is available, and tell the user which ones you
   skipped.
4. `nix flake check` runs the per-package native checks, treefmt, and the
   pre-commit gates.
   - Run `git add` on new files first (new `CHANGELOG.md` files). Nix
     evaluates the git tree, so it can't see untracked files.
5. Run `cabal check` in **each released package's directory**, in publish
   order. Hackage would reject a package that fails it, and you can't fix that
   after the tags are pushed.

If any gate fails, fix the problem before you continue.

### 5. Commit, tag, and push

- Stage the modified `.cabal` and `CHANGELOG.md` files.
- Create one Conventional Commits commit with the message
  `chore(release): <list>`. List the core group version first, then each
  component with its version. For example:
  `chore(release): 0.4.0.0, shoko-http-adapter 0.2.1.0`. In the body,
  explain the bump level for each package.
- Create one annotated tag for each release, all on that commit:
  - Core group: `git tag -a v<version> -m "Release <version>"`
  - Each component: `git tag -a <pkg>-v<version> -m "<pkg> <version>"`
- Push the commit, then each new tag by name:
  `git push && git push origin <tag> <tag> …`.

### 6. Publish to Hackage (in dependency order)

For each released package, in the order of the "Packages" table:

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

If an upload fails, **don't upload any package that depends on it**, directly
or through another package. For example, a failed shoko-event-store upload
blocks event-store-sql, kiroku, and kafka. Unrelated packages, such as
shoko-http-adapter, can still go ahead, but only if the user agrees.

Then present one summary table:

| Package | Version | Hackage URL |
|---------|---------|-------------|
| … | … | https://hackage.haskell.org/package/…-… |

### 7. Create the GitHub releases

Once all of a release's packages are on Hackage, create its GitHub release.

Core group:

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

Each component:

```bash
gh release create <pkg>-v<version> --title "<pkg> <version>" --notes "$(cat <<'EOF'
Hackage: https://hackage.haskell.org/package/<pkg>-<version>

<the <pkg-dir>/CHANGELOG.md section for this version>
EOF
)"
```

Only the core group's GitHub release is marked latest. Pass `--latest=false`
for component releases. Report every GitHub release URL.

### 8. Record the core release in Mori

Do this only when the run created a `v<version>` tag. Component tags aren't
recorded in Mori. Do it last, after the tags are pushed, the Hackage uploads
have succeeded, and the GitHub releases exist. Nothing records tags
automatically:

1. Run `./scripts/record-release.sh --show v<version>` and check the notes and
   metadata. This command writes nothing.
2. Run `./scripts/record-release.sh v<version>`. It records the release in Mori
   with the root `CHANGELOG.md` section as its notes.
3. Check the result with `mori registry release show shinzui/shoko <version>`.

If this step fails, the release is already out. Fix the cause and run the
same command again, which is safe to repeat. **Don't** tag or upload again.

## Important

- **Confirm every version and all changelog text with the user before
  committing.** Create the commit and the tags only after the user approves.
- shoko-core and shoko-cli always share one version and one `v<version>` tag.
  Each component package versions and tags on its own.
- A major bump spreads: every package that depends on the bumped package gets
  updated bounds, and every published one is released again.
- Always publish in the order of the "Packages" table.
- Never skip the gates (`just fmt`, `cabal build all`, the unit tests,
  `nix flake check`, `cabal check` for each package). All of them run before
  any tag.
- If any step fails, **stop and report the error.** Don't continue.
- If an upload fails, don't upload anything that depends on that package.
- Publish shoko-kafka-adapter only when it builds against `rdkafka-hs` from
  Hackage, with no git pin.
- Never upload or tag shoko-message-db-adapter or
  shoko-event-store-conformance.
- `cabal upload --publish` can't be undone, and Hackage never accepts the same
  version number twice.
- Record the core release in Mori last. Mori keeps recorded releases and their
  notes permanently.
