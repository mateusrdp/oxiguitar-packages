# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project
follows [Semantic Versioning](https://semver.org/).

## [Unreleased]

### Added

- **Publishing a plugin release tells the Homebrew tap again** (mateusrdp/homebrew-oxiguitar): `plugin-publish.yml` sends it the same `plugin-published` event as this repository, and the tap opens a pull request that updates its casks. The manual says how to install with `brew` on macOS.
- **The Release button releases OxiGuitar for Android** (mateusrdp/oxiguitar-mobile), whose own Release workflow builds and signs the APK.
- **The Release button releases OxiGuitar for Obsidian** (mateusrdp/oxiguitar-obsidian), whose own Release workflow makes the release Obsidian downloads the plugin from.
- **oxiguitar-alphatex** in `repositories.txt`: the alphaTex plugin, which reads and writes alphaTab's `.atex` files and copies bars as alphaTex, can be released with the Release button. Its packages join apt, dnf and the Flatpak repository once its first release is published and this line has reached `main`. The manual's plugin list, the README and the site name it.
- **oxiguitar-abc** in `repositories.txt`: the ABC plugin, which reads and writes ABC notation (`.abc`) and copies bars and beats as ABC, can be released with the Release button. Its packages join apt, dnf and the Flatpak repository with its first release.
- **oxiguitar-tabit** in `repositories.txt`: the TabIt plugin, which reads and writes TabIt's `.tbt` files, can be released with the Release button. Its packages join apt, dnf and the Flatpak repository once its first release is published and this line has reached `main`. The manual's plugin list, the README and the site name it.
- **CI tests what a change needs** (`plan.yml`, called first by the workflows of every repository; `scripts/ci/plan.sh`). Pull requests and pushes are tested on Linux, with at most a `.deb`; documents, and files that passed the same workflow already, are not tested again. The label `skip-tests` leaves a pull request its lints only, `test-windows` and `test-macos` add a system, and a workflow started by hand takes the systems named. Between 10 and 29 December 2026, 236 of 330 CI runs on develop and main had tested files that had passed already.
- **A release begins with a pre-flight** (`scripts/release/preflight.sh`): develop is tested and packaged on every system before the version changes, in repositories whose workflows have the `systems` input. The Release run ends when the draft is ready.
- **A job GitHub had no machine for is run again by itself** (`retry.yml`), up to ten attempts. GitHub cancels a job that waits 15 minutes for one, and in the last week of December 2026 three Mac jobs in ten ended that way. A job that ran and failed is never run again.

### Changed

- **Releases take turns**, in two lanes: OxiGuitar in one, every other repository in the other. They use two Macs at most, and any number can be started at once.
- **A release stops at the first real failure.** It used to run any failed job again twice; now only a job that got no machine. Its waits last three hours instead of one and a half and two.
- **A plugin's pull request makes a `.deb` for x86_64 and no other package.** The macOS `.pkg` is made in the job that builds the plugin, and no longer waits for a Mac of its own.

### Fixed

- **`ci-success` no longer passes when a job never ran** (GitHub calls a job that got no runner `abandoned`). A release that waits for it now runs such a job again instead of going on untested.

### Changed

- **Made for v1.0**: OxiGuitar and every plugin are released at 1.0.0 as stable releases, and the trial plugins build on the v1.0.0 SDK.

### Added

- **oxiguitar-powertab** in `repositories.txt` (OxiGuitar #384): the Power Tab plugin, which reads and writes Power Tab Editor's `.ptb` files, can be released with the Release button, its packages joining apt, dnf and the Flatpak repository once its first release is published and this line has reached `main`. The manual's plugin list, the README and the site name it.

### Changed

- **A release no longer needs a non-empty `[Unreleased]`, and pull requests no longer need a sign-off.** `bump.sh` gives an empty `[Unreleased]` an empty section of its own; the DCO job and `scripts/check-dco.sh` are gone.
- **A resumed release commit that stays red says what to do** in the Release run: fold its CHANGELOG section back into [Unreleased] and release the next version typed in full (RELEASING.md, "A release commit that stays red"). On 7 Dec 2026 serde_json's new advisories made "Release 0.29.1" and "Release 0.8.3" red for good, and every run resumed them.
- **A Windows x86_64 build for x86-64-v3 processors is packaged too** (mateusrdp/oxiguitar-nam: NeuralAmpModeler-rs 4.0 builds for Windows). `specs.sh` installs any `FILE-VERSION-SYSTEM-x86_64-v3.oxp`, Linux's or Windows', as `FILE-x86-64-v3.oxp` beside `FILE.oxp`, so the Windows installer and zip hold both NAM files; before, only Linux's was recognised and a Windows one would have been installed as `FILE.oxp` over the first. `tests/test-release-checks.sh` now tries `specs.sh`.

- **Plugin files are tar archives** (mateusrdp/oxiguitar#347): `check-glibc.sh` checks the library inside a plugin file (its second member, `plugin.so`) and names the plugin file; a bare library, the format before, is still checked as it is, so releases of either kind pass. The trial plugins' `build-oxp.sh` packs archives as a plugin repository now does: `manifest.json` first, the library second, with the system's `tar`.
- `scripts/test-all.py` 1.1.0, as in every repository: a plugin repository's plugins are packed as archives when the core it tests against reads them.
- **The trial plugins** (`plugins/trial`, for trying the plugin release workflow) build on OxiGuitar's SDK v0.29.3 and ask for interface 3.3, instead of v0.21.3 and interface 1.4.

### Added

- **oxiguitar-vibrato** and **oxiguitar-volume** in `repositories.txt` (OxiGuitar #379, #388): the vibrato plugin (each vibrato's depth, speed and randomness) and the volume plugin (a volume pedal moved by a curve on each beat: fades and swells) can be released with the Release button (their first releases, 0.1.0, need OxiGuitar 0.27.1, plugin interface 3.2), their `.deb`, `.rpm` and Flatpaks (`io.github.mateusrdp.OxiGuitar.Plugin.vibrato`, `.volume`) joining the repositories once those releases are published and this line has reached `main`. Until then the Site workflow skips them. OxiGuitar's own `.deb` and `.rpm` suggest them (OxiGuitar #403), since the palette's vibrato and fade tools are theirs now. The site's Flatpak list also names `picking`, which it had left out.

- **oxiguitar-picking** in `repositories.txt` (OxiGuitar #364): the picking plugin (notes played as they are picked, and the palette's pick strokes and right-hand fingers) can be released with the Release button (its first release, 0.1.0, needs the OxiGuitar release with plugin interface 3.1), its `.deb`, `.rpm` and Flatpak (`io.github.mateusrdp.OxiGuitar.Plugin.picking`) joining the repositories once that release is published and this line has reached `main`. OxiGuitar's own `.deb` and `.rpm` suggest it (they recommended it until OxiGuitar #403).

- **oxiguitar-plugin-manager** is in `repositories.txt`, so its releases go into the apt, dnf and Flatpak repositories and the Release button can release it. No package recommends or suggests it, and the packages manual doesn't list it (mateusrdp/oxiguitar#344). Until its first release, the Site workflow skips it.

### Removed

- The last mentions of Homebrew, in plugin-publish.yml's comment and the manual.

### Fixed

- **The trial plugins' `--locked` build works again** (15 Dec 2026): Dependabot's #50 (23 Nov 2026) moved `plugins/trial/Cargo.lock` to oxiguitar-plugin v0.21.3 but left `plugins/trial/Cargo.toml` asking for v0.11.0, so `build-oxp.sh` and the plugins' tests stopped with "cannot update the lock file". No CI job caught it: the Rust jobs wait for a root `Cargo.toml`, and this repository has none. The manifest now asks for v0.21.3, the tag the lock already pins; `scripts/test-all.py`'s trial-plugin stages are the check.
- **The Understand-Anything knowledge graph is valid again** (13 Dec 2026). The graph #61 committed carried merge-conflict markers, which made `.ua/knowledge-graph.json` invalid JSON; #73 rebuilt it with every file covered (94 nodes, 167 edges, 7 layers, 9 tour stops). The two `.ua/intermediate/` build artifacts #61 committed against `.gitignore` are no longer tracked. This PR changes no graph content.
- **A release no longer stops on a red `ci-success` that a rerun would fix** (oxiguitar 0.21.8, 24 Nov 2026: a slow Ubuntu mirror failed the NET-5 job, and its rerun passed). The Release workflow's waits for CI, on develop and on the release commit, now run the failed jobs again when `ci-success` fails, twice at most, and go on waiting (`scripts/release/wait-for-ci.sh`, tested by `tests/test-wait-for-ci.sh`). This needs the release App's **Actions: Read and write** permission: RELEASING.md, "When CI fails during a release".
- **A slow or stalled Ubuntu mirror no longer fails a job** (24 Nov 2026: the v0.21.8 packages' AppImage job failed three times on a 185 kB/s mirror although each try had downloaded more). CI, the Site workflow, the plugin release workflow and its trial install packages with `scripts/apt-install.sh` (the same file as OxiGuitar's). It watches the bytes in apt's download folders and stops apt only when they have not grown for 2 minutes (`APT_STALL_SECONDS`), then tries again on the next mirror, up to 5 times (`APT_TRIES`); while they grow, it lets apt finish however long that takes. It keeps what it downloaded and never stops dpkg half way. Its steps' timeouts are 60 minutes, as a last resort. Tested by `tests/test-apt-install.sh`.

- **Running Release again after a stopped run failed when anything had been merged into develop since** (oxiguitar-alsa 0.1.2, 23 Nov 2026: three Dependabot merges after `Release 0.1.2`, so the workflow tried to bump the same version again and `bump.sh` refused). It now finds the release commit anywhere since the latest tag, waits for that commit's CI and merges and tags exactly it.
- Four checks piped into `grep -q` under `pipefail` (test-bump.sh, test-flatpak.sh, test-release-checks.sh, test-site.sh), so they could fail when grep stopped reading early; each now reads a here-string. ShellCheck is clean at info level.

### Security

- **serde 1.0.230**: the version we used (serde 1.0.229, with serde_core and serde_derive) was yanked from crates.io.

### Changed

- RELEASING.md says how `oxiguitar-audio-cpal` is released (its tag is the release) and the order of an SDK or cpal bump: that repository first, then the four audio plugins, tags and `Cargo.lock` together.

### Added

- `oxiguitar-audio-cpal` in `other-repositories.txt`: the library the four audio output plugins share, moved out of OxiGuitar's repository (mateusrdp/oxiguitar#331), is released with the Release button like the plugins; its release is the tag.
- **Every test with one command** (mateusrdp/oxiguitar#273): `scripts/test-all.py` builds and runs all of this repository's tests, with a progress bar, a summary to paste into an issue and a log to diagnose from. The manual has a Features page naming the tests of every feature (CI checks it) and a Testing page.
- `tests/test-site.sh [--install]` does what CI's Repositories job does, on your machine, with nothing installed on it; `tests/test-release-checks.sh` tries `check-assets.sh` and `check-glibc.sh` on made-up files, in CI too.

### Fixed

- A plugin release with a dash in its version (`1.2.0-rc.1`) failed: bash 5.2 turned the `~` that `rpm.sh` and `check-assets.sh` put in place of the dash into the home folder's path.
- The trial plugins' `Cargo.lock` named SDK tag v0.19.1 while their `Cargo.toml` asks for v0.11.0, so `build-oxp.sh`'s `--locked` build refused to start; the lock now agrees.

### Changed

- **oxiguitar-wav is now oxiguitar-export** (OxiGuitar #313): `repositories.txt`, the winget id (`mateusrdp.OxiGuitar.Export`, "Audio export"; never submitted), the CI's sample winget manifests, and the Flatpak names on the site and in the README. Until the renamed plugin's first release is published, the site keeps taking wav 0.1.2 through GitHub's redirect; from then on the repositories hold `oxiguitar-export` (`io.github.mateusrdp.OxiGuitar.Plugin.export`) and no longer `oxiguitar-wav`. The package doesn't replace the old one: users remove `oxiguitar-wav` by hand (OxiGuitar uses the new plugin either way, since its manifest replaces `oxiguitar.wav`).
- **The manual explains the ideas behind the plugin** (its overview, with pictures), shows how to use it with screenshots, says in Architecture and strategy what it can't do yet, what is left out on purpose and where help is wanted, and has a Credits page listing every project it uses, with links and thanks. The README has a plain-words introduction and a Credits section.

### Added

- **oxiguitar-musicxml** in `repositories.txt` (OxiGuitar #223): the MusicXML plugin can be released with the Release button, and its `.deb` and `.rpm` join the apt and dnf repositories once its first release is published (until then the site skips it).
- **oxiguitar-tuxguitar** in `repositories.txt` (OxiGuitar #223, #171): the TuxGuitar plugin can be released with the Release button, its packages joining apt and dnf once its first release is published and this line has reached `main`.
- **oxiguitar-wah** in `repositories.txt` (OxiGuitar #250, #293): the wah-wah plugin can be released with the Release button (its first release, 0.1.0, needs OxiGuitar 0.20.0), its `.deb`, `.rpm` and Flatpak joining the repositories once that release is published and this line has reached `main`.

- **oxiguitar-temperament** in `repositories.txt` (OxiGuitar #294): the temperament plugin can be released with the Release button (its first release, 0.1.0, needs the OxiGuitar release with plugin interface 1.12), its `.deb`, `.rpm` and Flatpak (`io.github.mateusrdp.OxiGuitar.Plugin.temperament`) joining the repositories once that release is published and this line has reached `main`.

- **oxiguitar-ai** in `repositories.txt` (OxiGuitar #227): the AI plugin (a chat with a language model) can be released with the Release button (its first release, 0.1.0, needs the OxiGuitar release with plugin interface 1.14), its `.deb`, `.rpm` and Flatpak (`io.github.mateusrdp.OxiGuitar.Plugin.ai`) joining the repositories once that release is published and this line has reached `main`. Like clips and temperament, no package suggests it.
- **oxiguitar-clips** in `repositories.txt` (OxiGuitar #240): the audio-clips plugin can be released with the Release button (its first release, 0.1.0, needs the OxiGuitar release with plugin interface 1.13, 0.21.4), its `.deb`, `.rpm` and Flatpak (`io.github.mateusrdp.OxiGuitar.Plugin.clips`) joining the repositories once that release is published and this line has reached `main`.

### Fixed

- **The Flatpak instructions** in the README and on the site add Flathub before this repository: `flatpak install` from this repository alone stops with "requires the runtime org.freedesktop.Platform … which was not found" where Flathub isn't set up (a `.flatpakrepo`, unlike the `.flatpakref`, can't name a runtime repository). They also list every plugin's Flatpak name, the plugins `oxiguitar` suggests now, and say that the sound-set package's question defaults to yes.
- **A release no longer stops half way when CI is slow**: the Release workflow made one GitHub App token at the start, which lasts an hour, and used it for the waits for CI and for every push; with macOS runners queuing, oxiguitar-midi-file's 0.1.1 run on 16 Nov 2026 pushed its release commit, then failed with `Bad credentials (HTTP 401)` before merging and tagging. The waits now read the public repository with the workflow's own token, the release commit and the merge and tag each get a fresh app token, and a run started again with the same version finds a release commit already on develop and finishes it (RELEASING.md, "When a run stops half way").
- **Dependabot's weekly Rust update** looks in `plugins/trial`, where the trial plugins' crates are; it looked for a `Cargo.toml` at the root, which has none, and failed every week.

