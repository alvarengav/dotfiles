# Consolidating `~/.vim` and the Linux shell into the dotfiles repository

Date: 2026-08-10
Status: implemented on the Linux side (zsh, tmux, git, `install.sh`); the vimrc
absorption (`shared/vim/`) remains outstanding.

## Goal

Stop maintaining the shell and editor configuration as separate repositories.
`<user>/dotfiles` becomes the single home for it; `<user>/vimrc` is
absorbed into it and archived. The Linux side of the repo — empty today — gets
the pieces this machine actually runs on.

## Scope

This is deliberately narrow. The repo tracks what a fresh Ubuntu install needs
recreated by hand, not every file under `$HOME` that happens to be
configuration.

| In | Out |
| --- | --- |
| Vim (`~/.vim`, absorbed from `vimrc`) | bash — `~/.bashrc` is never touched |
| zsh + oh-my-zsh (`.zshrc`, plugin list, aliases) | Neovim on Linux (not installed here) |
| tmux + oh-my-tmux | `~/.config/{Code,gh,htop,lazydocker,…}` |
| git (already present, gains a global ignore) | anything machine- or work-specific |

Machine-specific tool bootstrapping — pyenv, linuxbrew, uv, openclaw, the
work dev certificates — is **not** versioned. It moves to `local.sh`, which
`.gitignore` already covers. That is the point of splitting the file: the repo
owns the skeleton, the machine owns its own paths.

## Starting point

`<user>/dotfiles` is not a blank slate:

- Windows is complete: a PowerShell profile split into numbered fragments, a
  `functions/` directory that auto-loads one function per file, package lists
  for scoop/winget/PSGallery, and `install.ps1`.
- `shared/` holds what is identical on both operating systems: `git/gitconfig`
  and `nvim/` (a LazyVim configuration).
- `linux/README.md` documented an intended layout but no Linux code existed yet
  at the time this section was written. It was designed around bash until this
  revision; it now describes the zsh-only layout decided below — since
  implemented, see Status above.
- `.gitignore` already anticipates Linux (`local.sh`).

The governing principle, stated in its README: **`install.ps1` copies nothing.**
It links fixed paths to the repository, so the working tree *is* the live
configuration and there is no deploy step. Everything below preserves that.

### What is actually on the Linux machine

Ubuntu 26.04, Vim 9.1, no Neovim.

| Thing | State |
| --- | --- |
| `~/.dotfiles` | cloned, Windows content only |
| `~/.vim` | clone of `<user>/vimrc`, 27 plugin submodules |
| Shell | zsh + oh-my-zsh; `.zshrc` is 135 lines |
| `~/.oh-my-zsh/custom/aliases.zsh` | two aliases (`lzd`, `dps`), unversioned |
| `~/.oh-my-zsh/custom/plugins/zsh-autosuggestions` | separate clone, at `85919cd` |
| `.bashrc` | **not** the Ubuntu default — carries nvm, `~/.local/bin`, `cargo env` |
| `~/.config/nvim` | does not exist; `nvim` is not installed |
| `~/.tmux` | clone of gpakosz/.tmux at `23f6e11` |
| `~/.tmux.conf` | symlink to `~/.tmux/.tmux.conf` |
| `~/.tmux.conf.local` | 508 lines, **byte-identical to the upstream template** |
| `~/.gitconfig` | identity, gh credential helpers, 12 generated aliases, 2 hand-added |
| `~/.config/git/ignore` | one line: `**/.claude/settings.local.json` |
| `~/.zshenv`, `~/.zprofile` | overlapping `PATH` work, plus work-specific cert paths |

Three things this table corrects from the previous revision of this document:
`.bashrc` is not untouched, `.tmux.conf.local` contains nothing of ours yet,
and `~/.dotfiles` is already cloned.

`~/.vim` is a 236 MB working tree, but that number is misleading for the merge.
The parent repository's own history is **41.66 KiB** across 72 objects; the
146 MB is `.git/modules/`, the histories of the 27 submodules, which are not
merged — they are re-cloned from GitHub. Absorbing the repository is cheap.

`.zshrc` was checked for secrets: it contains none, only tool bootstrapping.
It does **not** consistently use the `[[ -d … ]] &&` guard the dotfiles README
prescribes: `pyenv init`, `brew shellenv` (with an absolute path) and
`uv generate-shell-completion` all run unguarded, and the openclaw source line
hardcodes `/home/<user>` instead of `$HOME`. Those lines are exactly the
ones moving to `local.sh`, so the guard problem disappears with them.

## Decisions

### `vimrc` is absorbed, not nested

Rejected alternatives:

- **As a submodule of dotfiles.** Three levels of nesting, and every config
  tweak costs two commits and two pushes, with dotfiles permanently reporting a
  moved pointer.
- **Left outside, cloned by `install.sh`.** Contradicts the argument
  `linux/README.md` makes for one repository, and takes `~/.vim` out of the
  "working tree is your live config" model.

Absorbing gives one commit per change and two levels of nesting. The cost is a
one-time migration and archiving `<user>/vimrc`.

### History is rewritten before merging

Two mechanics were tested end to end on throwaway repositories (git 2.54.0).
Both produce an identical working tree and both survive
`git clone --recurse-submodules`. They differ in one respect:

| | `git subtree add` | path rewrite, then merge |
| --- | --- | --- |
| History present in the graph | yes | yes |
| `git log -- shared/vim/vimrc` | empty | shows the original commit |
| `git blame` on pre-migration lines | points at the merge commit | points at the real author |

`subtree` keeps commits that recorded files at their old paths, so a
path-filtered log never reaches them. Rewriting the paths first makes `blame`
keep working. That matters in a configuration repository, where the question
being asked years later is usually "why did I set this?".

`git filter-repo` is not installed; the built-in `filter-branch --index-filter`
does the job and runs against a throwaway clone, so `<user>/vimrc` is never
modified.

### zsh only — no `bashrc`, no `common.sh`

The previous revision proposed a POSIX `common.sh` sourced by both a tracked
`zshrc` and a tracked `bashrc`. Dropped. This machine runs zsh; bash is the
fallback shell that gets used when something else invokes it.

Tracking `bashrc` would have cost more than the abstraction is worth. The plan
was to replace `~/.bashrc` with a one-line stub, and the real `~/.bashrc` here
carries an nvm block and `. "$HOME/.cargo/env"` that the stub would have
silently dropped. Narrowing the scope removes both the machinery and the
failure mode: **`install.sh` does not touch `~/.bashrc` at all.**

If a second shell ever needs the same aliases, `linux/shell/` grows a
`common.sh` then, with a real second consumer to shape it.

### The repo owns `.zshrc`, because `plugins=()` has no extension point

Reading `oh-my-zsh.sh` settles the question of whether the plugin list can be
extended from outside `.zshrc`:

| line | what happens |
| --- | --- |
| 55 | `ZSH_CUSTOM` defaults to `$ZSH/custom` if unset |
| 90 | iterates `$plugins` to build `fpath` |
| 203 | iterates `$plugins` and sources each plugin |
| 209 | sources `$ZSH_CUSTOM/*.zsh` |

Custom files load *after* the plugin list has already been resolved, so
`plugins+=(…)` in one of them does nothing. `plugins` must be assigned before
`source $ZSH/oh-my-zsh.sh` — that is, inside `.zshrc`.

So `.zshrc` is not a generated file to be patched. It is ours, and the
installer merely offers a template when none exists. The order is therefore
inverted: **`install.sh` installs oh-my-zsh without letting it write a
`.zshrc`, then links ours.** No conflict is ever created, so none has to be
resolved.

```sh
KEEP_ZSHRC=yes RUNZSH=no CHSH=no sh -c "$(curl -fsSL \
  https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"
```

`KEEP_ZSHRC=yes` is mandatory, not a nicety. `setup_zshrc()` tests
`[ -f "$zdot/.zshrc" ] || [ -h "$zdot/.zshrc" ]` — the `-h` is there
specifically for symlinks, and without the flag it *moves the symlink aside*
to `~/.zshrc.pre-oh-my-zsh` and writes a real file from the template. Note also
that `--unattended` sets `OVERWRITE_CONFIRMATION=no`, which skips the
interactive "overwrite? [Y/n]" prompt; `--unattended` alone therefore clobbers
silently. Use `--unattended --keep-zshrc` together, or the environment
variables above.

### `ZSH_CUSTOM` points into the repo

`ZSH_CUSTOM` is oh-my-zsh's supported extension point and it is read from the
environment (line 55), so pointing it at the repo puts custom aliases, custom
plugins and themes under version control without a symlink each:

```zsh
ZSH_CUSTOM="$DOTFILES/linux/shell/omz-custom"
```

This also gives `zsh-autosuggestions` a home. It is a separate clone today,
living inside `~/.oh-my-zsh/` — a directory that a reinstall discards. As a
submodule at `omz-custom/plugins/zsh-autosuggestions` it is pinned and restored
by `git submodule update --init`, the same treatment the 27 Vim plugins and
oh-my-tmux get. `install.sh` then clones nothing for zsh beyond oh-my-zsh
itself.

`$DOTFILES` is derived by the file itself, so the repo can still live anywhere:
in zsh, `${${(%):-%x}:A:h}` is the absolute directory of the file currently
being sourced.

### `local.zsh` holds private values the repo's own functions read (2026-11-18)

**Narrows the ruling below.** Its reasoning holds for what it was about: tool
bootstrapping (nvm, pyenv, certs) is written by each tool's installer, so it
stays in `~/.zshrc` below the stub's `source` line. But its last sentence —
nothing machine-specific in the repo, not even gitignored — also caught a
different kind of value, and `ssm-db` exposed it.

The test is **who reads the value**. An external tool's variables belong to
the machine. A value read by a function *this repo* ships — `ssm-db`'s
hostnames, instance ID and AWS profile — is part of the repo's contract: its
shape belongs in the repo, documented by an example, exactly as Windows does
with `local.ps1` / `local.ps1.example`.

So Linux mirrors Windows for that category only:

- `linux/shell/local.zsh`, gitignored, sourced last by `zshrc` when present —
  the same position `local.ps1` has in `profile.ps1`.
- `linux/shell/local.zsh.example`, tracked, shows the expected shape.
- `install.sh` creates `local.zsh` from the example when missing and warns that
  it holds placeholders, as `install.ps1` does.

Tool bootstrapping must not drift into `local.zsh`; that is the failure that
removed `local.sh`. If a line is written by an installer, it goes in `~/.zshrc`.

Rejected: keeping these values in `~/.zshrc` too. It works, but the shape of the
configuration a tracked function needs would live only in a comment, a new
machine would rebuild it from memory, and the two operating systems would
follow different models for the same function.

### `local.sh` removed — machine bootstrapping is not terminal configuration (2026-08-30; narrowed, see above)

**Reversed.** The section below describes the original `local.sh` design; it
was built and then removed by the owner's ruling. The line it drew was wrong:
tool bootstrapping (nvm, pyenv, .NET, brew, work variables) is day-to-day
machine state that each tool's own installer writes the day it is installed —
not terminal configuration for a dotfiles repo to prescribe via a template.

What replaced it: the `~/.zshrc` stub's contract. Its `source` line loads the
repo's terminal configuration; everything **below** that line belongs to the
machine, which is where tool installers append their init lines anyway.
`install.sh` checks for the presence of the source line instead of comparing
the whole file, so re-runs never touch the machine's additions. Nothing
machine-specific lives inside the repo at all — not even gitignored.

### Machine-local bootstrapping goes to `local.sh` (superseded, see above)

pyenv, linuxbrew, uv, openclaw, `DOTNET_ROOT`, and the
`ASPNETCORE_Kestrel__Certificates__*` variables that point at
`~/<certs-dir>/` are this machine's, not the repo's. They move to
`linux/shell/local.sh`, gitignored, sourced last so it can override anything —
the exact mirror of `local.ps1` on Windows.

What stays in the tracked `zshrc` is the skeleton: `ZSH`, `ZSH_CUSTOM`,
`ZSH_THEME`, the plugin list, `EDITOR`, `source $ZSH/oh-my-zsh.sh`, and the
`source local.sh` at the end.

### tmux is vendored upstream, and only the local file is tracked

gpakosz's `.tmux.conf` says not to modify it, and the project is built around
that: `.tmux.conf` resolves which config it was loaded from and then
`source-file`s the matching `.local`. Customization has an official home, so
there is no conflict to design around — the upstream install instructions are
`ln -s .tmux/.tmux.conf` plus `cp .tmux/.tmux.conf.local .`, and the only
change here is that the `cp` becomes a symlink into the repo.

gpakosz/.tmux therefore goes in as a submodule at `linux/tmux/upstream/`, and
`linux/tmux/tmux.conf.local` holds our customization.

One correction: `~/.tmux.conf.local` is currently byte-identical to the
upstream template — there is no customization yet. Tracking it is still right,
because it is the slot future changes go into, but it starts as the stock file.

It goes under `linux/` rather than `shared/`, because tmux does not run on
native Windows; only WSL would use it, and a WSL clone is a Linux clone.

### Conventional-commit git aliases stay generated on Linux

**Reversed from the previous revision.** It proposed moving the 12
conventional-commit aliases (`git feat`, `git fix`, `git chore`, …) into
`shared/git/gitconfig` and removing the plugin. Two things were wrong with it:

- The plugin is named `git-commit`, not `git-commit-alias`. The latter is the
  key it writes into `~/.gitconfig` as a hash marker. Removing
  "`git-commit-alias` from the plugin list" would have found nothing.
- The stated reason — that an alias working on Linux but not in PowerShell
  breaks the meaning of `shared/` — is false. `!a() { … }` aliases are not run
  by PowerShell; git runs them through the `sh` that ships with Git for
  Windows, so they would have worked on both.

There is also no conflict to resolve. The plugin's 12 aliases and the 9 in
`shared/git/gitconfig` (`st, s, co, sw, swc, rs, rss, last, undo`) are disjoint
sets, and the shell aliases from the oh-my-zsh `git` plugin (`gst`, `gsw`,
`gco`) live in a different namespace entirely — they are shell aliases, not git
aliases, and never interact.

So this is a preference, and the preference is: these are not wanted on Windows
for now. The plugin stays in the list, `~/.gitconfig` stays untracked, and
nothing is done. Revisit if they are ever wanted in PowerShell.

One cleanup does apply: `~/.gitconfig` has hand-added `st = status` and
`sw = switch`, which duplicate two entries in `shared/git/gitconfig`. Delete
the local pair when adding the `[include]`. Note the ordering — `git config
--global --add include.path` appends the directive at the end of the file, and
the last definition of a key wins, so the included values would override the
local ones. Identical values today, a silent surprise later.

### install.sh installs nothing — reversed from `--packages` (2026-08-23)

The sections below describe a `--packages` mode; it was built, reviewed, and
then **removed**. The owner's ruling: a dotfiles repository is configuration —
the thing worth never redoing by hand — while packages are the machine owner's
to install, from whatever source they prefer. This machine proves the point:
ripgrep comes from linuxbrew, node from nvm, python from pyenv, go from goup.
A script that presumes apt owns the tools contradicts how the machine is
actually run.

What replaced it:

- The package lists under `linux/packages/` remain as **reference
  documentation** of what the configuration expects. Every config block guards
  on its tool, so a missing one stays dormant.
- The submodule checkout moved into the default flow: submodules are repo
  content, not packages, and checking them out before the link phase is also
  the recovery for a clone made without `--recurse-submodules`.
- oh-my-zsh became a documented prerequisite. `install.sh` warns when it is
  missing, quoting the exact `KEEP_ZSHRC=yes RUNZSH=no CHSH=no` command —
  mandatory once the stub exists, because the installer moves an existing
  `~/.zshrc` aside without it.
- `install.ps1 -Packages` on Windows is untouched; whether the same philosophy
  applies there is a separate decision.

## Target layout

```
.dotfiles/
├── install.ps1                  (existing)
├── install.sh                   new — links; copies only local.zsh from its example
├── shared/
│   ├── git/
│   │   ├── gitconfig            (existing)
│   │   └── ignore               new — global gitignore, both OSes
│   ├── nvim/                    (existing, LazyVim; Windows only for now)
│   └── vim/                     absorbed from <user>/vimrc
│       ├── vimrc  plugin/  ftplugin/
│       └── pack/vendor/start/…  27 submodules, now dotfiles' own
├── linux/
│   ├── shell/
│   │   ├── zshrc                skeleton: theme, plugins, EDITOR, sources below
│   │   ├── local.zsh            (gitignored) private values repo functions read
│   │   ├── local.zsh.example
│   │   └── omz-custom/          ZSH_CUSTOM points here
│   │       ├── aliases.zsh      from ~/.oh-my-zsh/custom/aliases.zsh
│   │       ├── functions.zsh    autoloads everything in functions/
│   │       ├── functions/       one file per function (ssm-db)
│   │       └── plugins/zsh-autosuggestions/   submodule
│   ├── tmux/
│   │   ├── upstream/            gpakosz/.tmux as a submodule
│   │   └── tmux.conf.local      our customization (stock template today)
│   └── packages/apt.txt
```

### Links created by `install.sh`

| Source (repo) | Target (fixed path) | Method |
| --- | --- | --- |
| `shared/vim/` | `~/.vim` | symlink |
| `shared/git/gitconfig` | `~/.gitconfig` | `[include] path` |
| `shared/git/ignore` | — | `core.excludesFile` |
| `linux/shell/zshrc` | `~/.zshrc` | one-line stub |
| `linux/tmux/tmux.conf.local` | `~/.tmux.conf.local` | symlink |
| `linux/tmux/upstream/.tmux.conf` | `~/.tmux.conf` | symlink |

`~/.bashrc` and `~/.config/nvim` are absent from this table on purpose.

### `install.sh` contract

Mirrors `install.ps1`: self-locating, `--what-if` to preview, `--packages` to
install dependencies, a backup before replacing anything whose contents differ,
and a warning rather than a silent overwrite. The `~/.zshrc` stub matches the
shape `Install-Profile` writes on Windows — a generated header comment plus a
single `source` line — and is skipped when it already has the right contents.

`--packages` must handle three things no package list covers:

1. oh-my-zsh, with `KEEP_ZSHRC=yes RUNZSH=no CHSH=no`.
2. `git submodule update --init --recursive`, which brings the 27 Vim plugins,
   oh-my-tmux and zsh-autosuggestions.
3. `apt.txt`. Note that `rg` currently comes from linuxbrew, not apt — decide
   whether linuxbrew stays as a second package manager or those tools move to
   apt. `fd`, `bat` and `zoxide` are not installed at all, and Debian renames
   two of them (`fd-find`, `batcat`), which `linux/README.md` already flags.

Without step 1 the linked `zshrc` dies on its first `source $ZSH/oh-my-zsh.sh`.

## Migration mechanics

The prerequisite in the previous revision — merge `fix/vim-format-lint` into
`master` first, "10 commits ahead" — **is already satisfied.** Both refs point
at `9ecef44` and `origin` carries only `master`; the ALE/vim-lsp split and the
Copilot submodule are in `master`.

1. Clone `vimrc` to a throwaway directory.
2. Rewrite every path in its history to `shared/vim/…`:
   ```sh
   FILTER_BRANCH_SQUELCH_WARNING=1 git filter-branch -f --index-filter '
     git ls-files -s | sed "s|\t|\tshared/vim/|" |
       GIT_INDEX_FILE=$GIT_INDEX_FILE.new git update-index --index-info &&
     mv "$GIT_INDEX_FILE.new" "$GIT_INDEX_FILE"' --tag-name-filter cat -- --all
   ```
3. In dotfiles: add it as a remote, fetch, and
   `git merge --allow-unrelated-histories`.
4. **Rebuild the root `.gitmodules`** with all 27 paths prefixed by
   `shared/vim/`, then delete the `.gitmodules` that landed in `shared/vim/`.
   Git only reads the root file; skipping this leaves every plugin orphaned with
   `fatal: no submodule mapping found`. This is the single step that breaks the
   migration if missed.
5. Add the remaining submodules: gpakosz/.tmux at `linux/tmux/upstream/`,
   zsh-autosuggestions at `linux/shell/omz-custom/plugins/`.
6. Verify (see below).
7. Archive `<user>/vimrc` on GitHub. Do not delete it: existing clones and
   any link to it keep working.

## Verification

Evidence required before calling the migration done:

1. `git clone --recurse-submodules` of dotfiles into a scratch directory
   produces `shared/vim/pack/vendor/start/*` with plugin files actually checked
   out — not empty directories.
2. `git log -- shared/vim/vimrc` shows pre-migration commits.
3. `git submodule status` lists 29 entries: 27 with `shared/vim/` paths, plus
   oh-my-tmux and zsh-autosuggestions.
4. With `~/.vim` pointed at the clone, Vim opens a real file with no errors in
   `:messages`, `:Copilot status` reports `Ready`, and `g:ale_fixers` is
   populated. Run this in a real terminal, not `vim -es`: batch mode starts with
   `'compatible'` set, which breaks line continuations and produces `E723`/`E10`
   errors that do not occur in normal use.
5. A fresh `zsh -i -c exit` prints no errors with `local.zsh` absent — the proof
   that nothing machine-specific leaked into the tracked `zshrc`.
6. `tmux new -d && tmux list-keys | head` works against the linked config.

## Also worth adopting

Found while reviewing the machine. Small, and each one is something a fresh
install would otherwise lose:

- **`~/.oh-my-zsh/custom/aliases.zsh`** (`lzd`, `dps`). It lives inside the
  oh-my-zsh clone, which a reinstall discards. Handled by the `ZSH_CUSTOM`
  decision above.
- **`~/.config/git/ignore`** — one line, applies identically on Windows,
  tracked in neither repo today. Becomes `shared/git/ignore`.
- **`EDITOR='nvim'` in `.zshrc` points at a binary that is not installed.**
  Git escapes it because `core.editor = vim` is set, but `crontab -e` and
  `systemctl edit` do not. Fix it while the file is being rewritten.
- **`~/.zshenv`, `~/.zprofile` and `.zshrc` all do overlapping `PATH` work** —
  `DOTNET_ROOT` is exported twice, `~/.local/bin` is added twice.
  `typeset -U path` hides it. `~/.zprofile` is a single hardcoded
  `/home/<user>/.local/bin` and is a deletion candidate, not a tracking one.

Explicitly deferred: `~/.config/gh/config.yml` (only the `co: pr checkout`
alias is ours), `~/.config/htop/htoprc`, `~/.config/lazydocker/config.yml`.

## Out of scope

`~/.bashrc`, Neovim on Linux, and the rest of the XDG directories. Nothing
about the Windows side changes beyond `shared/git/ignore` being added and
`install.ps1` learning to link `shared/vim/` to `~/vimfiles`.

## Open risks

- The 27 submodule URLs are absolute HTTPS, so no URL rewriting is needed —
  only paths. Verified by reading the current `.gitmodules`.
- `~/.vim/.gitignore` (`colors`, `plugged`, `doc`, `undodir`, `view`,
  `.claude/settings.local.json`) needs its rules re-rooted when the directory
  moves under `shared/vim/`. Drop `colors` while doing it: the `aldmeris`
  colorscheme comes from the `vim-aldmeris` submodule and no `colors/`
  directory exists.
- `vimrc` hardcodes `set undodir=~/.vim/undodir`. Fine on Linux through the
  symlink; on Windows, where `install.ps1` would link `shared/vim/` to
  `~/vimfiles`, `~/.vim/undodir` will not exist and `set undofile` fails on
  every write. Needs a `has('win32')` branch before Vim is linked on Windows.
- `~/.vim` holds a `.claude/` directory and is a Claude Code project. Moving the
  repository changes that project's identity and detaches its stored memory.
