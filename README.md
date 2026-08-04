# dotfiles

Shell and tooling configuration. Windows is complete today; the layout already
accounts for Linux.

## Install on a new machine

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

## Layout

```
.dotfiles/
├── install.ps1                  Windows bootstrap (self-locating, supports -WhatIf)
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
└── linux/                       not written yet
```

### Adding configuration

- **A new function:** create `windows/powershell/functions/my-function.ps1`. It loads
  itself; no other file needs to change.
- **A new topic:** create `windows/powershell/50-topic.ps1`. The numeric prefixes
  define load order.
- **Machine-specific or private:** put it in `local.ps1`, which is gitignored. It loads
  last, so it can override anything.

Every config block checks whether its tool exists before using it, so the profile does
not break on a machine where `-Packages` has not run yet.

## What is not tracked

`local.ps1` holds internal hostnames, instance IDs and machine paths. It is in
`.gitignore` on purpose. Before making this repo public, confirm none of that leaked:

```powershell
git log -p -- windows/powershell/local.ps1   # must print nothing
```

## Portability notes

- **Font:** Windows Terminal uses `CaskaydiaMono Nerd Font Mono`. It is not on winget;
  it comes from scoop's `nerd-fonts` bucket and is listed in `packages/scoop.txt`.
  Without that font, oh-my-posh glyphs render as boxes.
- **Windows Terminal profiles:** GUIDs for the standard dynamic profiles (Windows
  PowerShell, cmd, PowerShell 7, WSL) are deterministic and transfer cleanly. The
  Visual Studio and `VSDebugConsole` ones depend on what is installed, so on a new
  machine they may show up orphaned. They can be deleted from `profiles.list`. What
  actually matters lives in `profiles.defaults`, `keybindings` and `schemes`.
- **OneDrive-redirected `$PROFILE`:** `install.ps1` resolves Documents through
  `GetFolderPath('MyDocuments')`, so it works either way.
