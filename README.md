# dotfiles

Shell and tooling configuration for Windows and Linux. Each side has its own
bootstrap — `install.ps1` and `install.sh` — over one shared configuration.

## Install on Windows

Prerequisites that cannot be automated (they are what install everything else):
[Git](https://git-scm.com/download/win), [PowerShell 7+](https://aka.ms/powershell),
[Windows Terminal](https://aka.ms/terminal) and [scoop](https://scoop.sh).

```powershell
git clone https://github.com/<user>/dotfiles.git "$HOME\.dotfiles"
cd "$HOME\.dotfiles"
.\install.ps1 -WhatIf        # review what it will do
.\install.ps1 -Packages      # install dependencies and create the links
```

Then edit `windows/powershell/local.ps1` with that machine's values
(see `local.ps1.example`) and open a new terminal.

## Install on Linux

Required: `zsh` ≥ 5.8, `git` ≥ 2.30 and [oh-my-zsh](https://ohmyz.sh). Everything
else (tmux, vim, fzf, docker, aws, …) is optional: install what you use, from
whatever source you prefer — [`linux/README.md`](linux/README.md) says what each
one enables. One caveat with oh-my-zsh: once `~/.zshrc` exists,
install oh-my-zsh with `KEEP_ZSHRC=yes` or its installer replaces the file —
`install.sh` warns with the exact command if it is missing.

```sh
git clone --recurse-submodules https://github.com/<user>/dotfiles.git "$HOME/.dotfiles"
cd "$HOME/.dotfiles" && ./install.sh
```

`install.sh` links the configuration into place and installs nothing — what runs
on the machine is yours to install, from whatever source you prefer. `--what-if`
previews every action; a missing zsh or oh-my-zsh produces a warning, not a
failure. Then edit `linux/shell/local.zsh` with that machine's values
(`install.sh` creates it from `local.zsh.example`). Machine-specific lines (nvm,
pyenv, work variables) live in `~/.zshrc` **below** the stub's `source` line,
where tool installers append them on their own; `install.sh` never touches
anything below that line, and if the repo moves it repoints only that line. See
[`linux/README.md`](linux/README.md) for what goes where.

## How it works

`install.ps1` copies nothing. It bridges the fixed paths programs read from to this
repo:

| Source (repo) | Target (fixed path) | Method |
| --- | --- | --- |
| `windows/powershell/profile.ps1` | `$PROFILE` | one-line stub |
| `shared/git/gitconfig` | `~/.gitconfig` | `[include] path` |
| `shared/nvim/` | `%LOCALAPPDATA%\nvim` | junction |
| `windows/terminal/settings.json` | WT `LocalState\settings.json` | symlink |

**That is why this repo's working tree is your live configuration.** Edit a file here,
open a new shell, and the change is active. There is no deploy step. Corollary: do not
delete this directory, or your shell loses its config.

The repo can live at any path because `install.ps1` locates itself through
`$PSScriptRoot`. `~/.dotfiles` is just the convention used here.

### Privileges

Directory junctions (nvim) do **not** require admin. File symlinks (Windows Terminal's
`settings.json`) **do**, unless Developer Mode is on. Without those rights
`install.ps1` copies the file instead of linking it, and says so. To link it for real:

```powershell
gsudo pwsh -File .\install.ps1
```

### Linux

`install.sh` bridges the same kind of fixed paths. There is no privileges wrinkle to
match the one above: Linux symlinks never need elevation.

| Source (repo) | Target (fixed path) | Method |
| --- | --- | --- |
| `linux/shell/zshrc` | `~/.zshrc` | stub |
| `linux/tmux/upstream/.tmux.conf` | `~/.tmux.conf` | symlink |
| `linux/tmux/tmux.conf.local` | `~/.tmux.conf.local` | symlink |
| `shared/git/gitconfig` | `~/.gitconfig` | `include.path` |
| `shared/git/ignore` | `~/.gitconfig` | `core.excludesFile` |

## Layout

```
.dotfiles/
├── install.ps1                  Windows bootstrap (self-locating, supports -WhatIf)
├── install.sh                   Linux bootstrap (self-locating, supports --what-if)
├── shared/                      identical on Windows and Linux
│   ├── git/gitconfig            git aliases
│   └── nvim/                    LazyVim configuration
├── windows/
│   ├── powershell/
│   │   ├── profile.ps1          loader ONLY
│   │   ├── 10-prompt.ps1        oh-my-posh, posh-git, Terminal-Icons
│   │   ├── 20-psreadline.ps1
│   │   ├── 30-navigation.ps1    fzf, zoxide
│   │   ├── 40-aliases.ps1
│   │   ├── functions/           one function per file, auto-loaded
│   │   ├── local.ps1            this machine's values (untracked)
│   │   └── local.ps1.example
│   ├── terminal/settings.json
│   └── packages/                scoop, winget, PowerShell modules
└── linux/
    ├── shell/               zshrc, local.zsh(.example), omz-custom/ (ZSH_CUSTOM)
    ├── tmux/                oh-my-tmux submodule + our tmux.conf.local
    └── packages/            reference lists (apt.txt, brew.txt) — not installed by install.sh
```

### Adding configuration

- **A new function:** create `windows/powershell/functions/my-function.ps1`. It loads
  itself; no other file needs to change.
- **A new topic:** create `windows/powershell/50-topic.ps1`. The numeric prefixes
  define load order.
- **Machine-specific or private:** put it in `local.ps1`, which is gitignored. It loads
  last, so it can override anything.
- **A function that must not be published:** put it in `functions.local/`, which is
  gitignored and follows the same one-file-per-function convention.

Every config block checks whether its tool exists before using it, so the profile does
not break on a machine where `-Packages` has not run yet.

## Startup cost

Measured on this machine, median of 7 runs, wall clock for `pwsh -Command exit`:

| | |
| --- | --- |
| `pwsh -NoProfile` (floor) | 191 ms |
| with this profile | **1,066 ms** |
| with the previous monolithic profile | 2,713 ms |

The three expensive modules are not imported at startup. They are loaded the first time
you actually use them, which is where the 1.6 s came from:

| Module | Import cost | Loaded on |
| --- | --- | --- |
| Terminal-Icons | ~765 ms | first `ls` / `dir` / `ll` |
| posh-git | ~727 ms | first Tab on a `git` command |
| PSFzf | ~434 ms | first `Ctrl+f` / `Ctrl+r` |

What remains is mostly oh-my-posh (~400 ms). Its generated init script builds a 16 KB
dynamic module and spawns the binary a second time for a session UUID, so that cost is
internal to oh-my-posh and cannot be trimmed without patching a file it regenerates on
every upgrade. A different prompt engine is the only way lower.

**Scaling note:** each file under `functions/` costs about 24 ms to dot-source, measured
at 1, 5, 20 and 50 files. Fine at three; past roughly ten it is worth concatenating them
into one generated file at install time and dot-sourcing that instead.

## What is not tracked

`local.ps1` and `local.zsh` hold internal hostnames, instance IDs and
machine paths. Both are in `.gitignore` on purpose. Before making this repo public,
confirm neither leaked:

```sh
git log -p -- windows/powershell/local.ps1 linux/shell/local.zsh   # must print nothing
```

## Portability notes

- **Font:** Windows Terminal uses `CaskaydiaMono Nerd Font Mono`, which carries the
  glyphs the oh-my-posh prompt draws with. Without it the prompt renders as boxes.
  `install.ps1 -Packages` installs it with `oh-my-posh font install CascadiaCode` —
  per-user, no admin needed. Note that GDI tools (including
  `[System.Drawing.Text.InstalledFontCollection]`) report the abbreviated legacy family
  names `CaskaydiaMono NF` / `NFM` / `NFP` and will not show the configured face name;
  Windows Terminal resolves the full typographic name through DirectWrite, so that
  mismatch is expected and not a problem.
- **Windows Terminal settings:** file symlinks need administrator rights on Windows, so
  an unelevated `install.ps1` leaves `settings.json` as a copy, and changes made in the
  Terminal UI never reach the repo. Fix it once with
  `gsudo pwsh -File install.ps1`; from then on Terminal writes straight into the repo.
  Until then, `Sync-TerminalSettings` copies the live file back. `install.ps1` warns
  before replacing a file whose contents differ, and always leaves a backup.
- **Windows Terminal profiles:** GUIDs for the standard dynamic profiles (Windows
  PowerShell, cmd, PowerShell 7, WSL) are deterministic and transfer cleanly. The
  Visual Studio and `VSDebugConsole` ones depend on what is installed, so on a new
  machine they may show up orphaned. They can be deleted from `profiles.list`. What
  actually matters lives in `profiles.defaults`, `keybindings` and `schemes`.
- **OneDrive-redirected `$PROFILE`:** `install.ps1` resolves Documents through
  `GetFolderPath('MyDocuments')`, so it works either way.
