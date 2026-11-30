# Linux

What goes where on the Linux side, and why. The reasoning behind the layout — and
the vimrc migration still to come — is in
[`docs/dotfiles-consolidation-design.md`](../docs/dotfiles-consolidation-design.md).

Run `./install.sh` from the repo root to link all of it; see the root
[`README.md`](../README.md) for the install steps.

```
linux/
├── shell/
│   ├── zshrc            -> the ~/.zshrc stub sources this
│   ├── local.zsh        (gitignored) private values the repo's functions read
│   ├── local.zsh.example
│   └── omz-custom/      ZSH_CUSTOM points here; oh-my-zsh loads it
│       ├── aliases.zsh
│       ├── functions.zsh  autoloads everything in functions/
│       ├── functions/   one file per function, same convention as
│       │                windows/powershell (ssm-db, ghostty-profile)
│       ├── ghostty.zsh  tab completion for ghostty-profile
│       └── plugins/     third-party zsh plugins, as submodules
├── ghostty/             ~/.config/ghostty links here
│   ├── config.ghostty   shared settings; includes the active profile
│   ├── active-profile.local  (gitignored) which profile this machine uses
│   ├── profiles/        one look each: windows, ubuntu
│   └── themes/          color schemes Ghostty does not ship (Campbell, Ptyxis')
├── ptyxis/              Ubuntu's default terminal, same two looks
│   ├── ptyxis.dconf     its profiles; install.sh loads them with dconf load
│   └── palettes/        ~/.local/share/org.gnome.Ptyxis/palettes links here
├── tmux/
│   ├── upstream/        gpakosz/.tmux as a submodule — never edited
│   └── tmux.conf.local  our customization
└── packages/
    ├── apt.txt          reference list: what the config expects (apt spelling)
    └── brew.txt         reference list: what apt cannot provide (lazydocker)
```

`install.sh` lives at the repo root, next to `install.ps1`, because it bootstraps
the whole repo rather than this directory. It links configuration and installs
nothing: packages, oh-my-zsh and the login shell are the machine owner's to set
up, from whatever source they prefer — the lists above are reference, not input.
`install.sh` warns when zsh or oh-my-zsh is missing, with the exact command for
oh-my-zsh, where it is dangerous to get wrong (`KEEP_ZSHRC=yes`).

## Ghostty profiles

Ghostty has no profiles like Windows Terminal, so `ghostty/` emulates them. Each
file in `profiles/` is one complete look, and `active-profile.local` includes
exactly one of them:

| Profile | Looks like | Prompt |
| --- | --- | --- |
| `windows` | Windows Terminal as `windows/terminal/settings.json` sets it: Campbell, CaskaydiaCove Nerd Font Mono 12, a bar cursor, a translucent background | oh-my-posh with `kushal`, the theme `windows/powershell/10-prompt.ps1` uses |
| `ubuntu` | Ubuntu's default terminal (Ptyxis) as configured here: the GNOME palette, Ubuntu Mono 13 | oh-my-zsh's `ys` |

```
ghostty-profile            # list them; * marks the active one
ghostty-profile windows    # switch, live, in every open window
```

Colors, font and transparency change at once in every window: the function
writes `active-profile.local` and fires Ghostty's `reload-config` action over
D-Bus. The prompt belongs to the shell, so it follows in shells started after
the switch — the profile sets `DOTFILES_PROMPT` through Ghostty's `env`, and
`zshrc` picks oh-my-posh or `ys` from it. In the current shell, `exec zsh`.

Windows Terminal's 45% opacity becomes 85% here: Windows blurs the desktop behind
the window (acrylic) and GNOME gives Ghostty no blur, so 45% leaves the text
unreadable. A new look is a new file in `profiles/`; `ghostty-profile` and its
tab completion find it by name.

`install.sh` links the whole directory, not `config.ghostty` alone, because Ghostty
reads custom themes from `themes/` next to its config. It creates
`active-profile.local` once, with the `ubuntu` profile, and never touches it again.

Windows are 95x28 cells (`window-width`/`window-height` in `config.ghostty`).
Ptyxis opens at 86x24, set in `ptyxis.dconf`.

### The same profiles in Ptyxis

Ptyxis, Ubuntu's default terminal, has real profiles, so `ptyxis/` needs no
switching function: pick **Windows** or **Ubuntu** from its new-tab menu, or
change the default in Preferences. `ptyxis.dconf` defines both, with the
Campbell palette from `ptyxis/palettes/` and the same `DOTFILES_PROMPT` trick
(the Windows profile starts `env DOTFILES_PROMPT=oh-my-posh zsh`).

Two differences from Ghostty, both Ptyxis' limits: font and cursor shape are
global there, not per profile, so both profiles share the system monospace font
and a block cursor. And the profiles live in dconf, not in a file, so
`install.sh` loads them (`dconf load`) rather than linking them — which means a
re-run resets the keys `ptyxis.dconf` names. Change them in that file, not in
the Preferences window.

## zsh only, for now

Bash was in the original plan and is deferred: there is no machine here to test a
bash configuration on, and an untested rc file is worse than none. `install.sh`
therefore **does not touch `~/.bashrc`**, which also means it cannot break the nvm
and `cargo env` lines that live there today.

Adding bash later means extracting the POSIX-compatible part of `zshrc` into a
`common.sh` that both source. Doing that now would be designing an abstraction
around a single consumer.

## Why not a folder per distro

Two different things get conflated here, and only one of them actually varies:

| | Varies by distro |
| --- | --- |
| zshrc, aliases, functions, prompt, keybindings | almost never |
| package manager and package names | always |

zsh is zsh on Ubuntu, Arch and Fedora. What differs is `apt` vs `pacman` vs `dnf`,
and that the same tool is packaged under different names — `fd-find` on Debian, `fd` on
Arch; `bat`'s binary is `batcat` on Ubuntu.

So a `linux/ubuntu/zshrc` next to a `linux/arch/zshrc` means two copies of one file.
Fix an alias in one, forget the other, and months later two shells behave differently
for no discoverable reason. That is the same drift that makes two separate repos a bad
idea, just at a smaller scale.

Split by what actually varies. `windows/packages/` already does this: three package
managers (scoop, winget, PSGallery), one configuration. Only `apt.txt` exists because
Ubuntu is the only distro in play; a `distro/` directory can appear when there is real
divergence to hold, and it holds only the delta — never a full copy.

## Where things go

`plugins=(…)` must be assigned before `source $ZSH/oh-my-zsh.sh`, so it lives in
`zshrc` and nowhere else — oh-my-zsh sources `$ZSH_CUSTOM/*.zsh` only *after* the
plugin list has been resolved. Everything that is not the plugin list has a home
outside `zshrc`:

| What | Where |
| --- | --- |
| Aliases | `omz-custom/aliases.zsh` — loaded automatically |
| A new function | `omz-custom/functions/name` — `functions.zsh` autoloads every file there; nothing else changes |
| A third-party plugin | submodule under `omz-custom/plugins/`, then add its name to `plugins=()` |
| A private value a repo function reads | `local.zsh` — gitignored, sourced last by `zshrc`, shape in `local.zsh.example`. The mirror of Windows' `local.ps1`; `install.sh` creates it from the example |
| Tool bootstrapping | `~/.zshrc`, below the stub's `source` line — outside the repo entirely. Tool installers (nvm, pyenv, cargo) append there on their own, and `install.sh` never touches anything below that line |

`ZSH_CUSTOM` pointing into this repo is what makes the first three work without a
symlink each, and it keeps them out of `~/.oh-my-zsh/`, which a reinstall discards.

## What `shared/` gives you for free

`shared/git/gitconfig` is consumed unchanged from Linux: `install.sh` wires it into
`~/.gitconfig` via `include.path`, the same content Windows uses. That is the whole
reason this is one repo instead of two. `shared/vim/` does not exist yet — it
arrives with the vimrc absorption (see the design doc above) — but `install.sh`
already has the `~/.vim` symlink step waiting on that source directory.

`shared/nvim/` is the exception today: Neovim is not installed on this machine, so
`install.sh` does not link `~/.config/nvim`. The configuration stays in the repo
because Windows uses it.

## What the configuration expects

Nothing is installed by `install.sh`. Which tools a machine gets, and from
where (apt, brew, a vendor repo, a version manager), is its owner's choice; the
configuration is ready for each one and silent about the ones that are absent.
[`packages/apt.txt`](packages/apt.txt) and [`brew.txt`](packages/brew.txt) list
the package names as a convenience, not as input.

**Required**

| Tool | What it enables | Without it |
| --- | --- | --- |
| `zsh` ≥ 5.8 | the shell all of `shell/` configures (`ssm-db` needs 5.8) | nothing to configure |
| oh-my-zsh | theme, plugins, everything in `omz-custom/` | the shell starts bare, with a one-line notice |
| `git` ≥ 2.30 | clone, submodules, the `include.path` wiring, the git aliases | `install.sh` skips its git steps |

**Optional — install what you use**

| Tool | What it enables | Without it |
| --- | --- | --- |
| `curl` | the oh-my-zsh install command | install oh-my-zsh some other way |
| `tmux` ≥ 2.6 | `tmux/` is its configuration | links exist, unused |
| `vim` | `zshrc` sets `EDITOR=vim` | `$EDITOR` points at nothing |
| `fzf` | the `fzf` plugin (Ctrl-R, Ctrl-T) | the plugin is not loaded |
| `bat`, `fd-find` | aliases `bat`→`batcat`, `fd`→`fdfind` (Debian's names) | the aliases are not defined |
| `lazydocker` | the `lzd` alias | the alias errors when used |
| `docker`, docker compose | the `dps` alias, the `docker` and `docker-compose` plugins | `dps` errors when used; the plugins stay silent |
| `go` | the `golang` plugin | the plugin stays silent |
| `dotnet` | the `dotnet` plugin (completions) | the plugin stays silent |
| `git-extras` | the `git-extras` plugin (completions) | the plugin stays silent |
| `python3` | `als`, from the `aliases` plugin | `als` says python is missing |
| `aws` CLI v2, `session-manager-plugin` | `ssm-db` / `sdb` | `ssm-db` says which one is missing |
| `ghostty` | `ghostty/` is its configuration; `ghostty-profile` switches its looks | the link exists, unused |
| `ptyxis`, `dconf` | `ptyxis/` is its configuration; `install.sh` loads its profiles | the palette link exists, unused; the profile load is skipped |
| `oh-my-posh`, in `~/.local/bin` | the `windows` Ghostty profile's prompt (its installer's default location, with themes in `~/.cache/oh-my-posh/themes`) | that profile keeps `ys` |
| CaskaydiaCove Nerd Font | the `windows` profile's font, and the glyphs `kushal` draws | Ghostty falls back to another font |

`fzf` is checked against the PATH as it is when `zshrc` runs, before the
machine lines below the stub: a `fzf` that only brew's `shellenv` puts on PATH
is not seen. Install it where the system PATH finds it. The same holds for
`oh-my-posh`, which is why its own installer, into `~/.local/bin`, is the one to
use:

```
curl -s https://ohmyposh.dev/install.sh | bash -s
```

Anything else you use daily (node, ripgrep, jq, …) is yours: the configuration
neither needs it nor references it.

## WSL

Clone into the WSL filesystem (`~/.dotfiles` inside the distro), not into
`/mnt/c/Users/...`. Cross-filesystem access from WSL is slow and carries Windows file
permissions that confuse shell tooling. Two clones on one machine is the right answer
here; they share a remote, which is what keeps them in step.
