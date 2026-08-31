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
│   └── omz-custom/      ZSH_CUSTOM points here; oh-my-zsh loads it
│       ├── aliases.zsh
│       ├── functions/   (created on first use) one file per function, same
│       │                convention as windows/powershell
│       └── plugins/     third-party zsh plugins, as submodules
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
`install.sh` warns about anything missing, with the exact command where the
command is dangerous to get wrong (oh-my-zsh's `KEEP_ZSHRC=yes`).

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
| A new function | `omz-custom/functions/name` — the directory is already on `fpath`; add an `autoload -Uz` line |
| A third-party plugin | submodule under `omz-custom/plugins/`, then add its name to `plugins=()` |
| Machine-specific or private | `~/.zshrc`, below the stub's `source` line — outside the repo entirely. Tool installers (nvm, pyenv, cargo) append there on their own, and `install.sh` never touches anything below that line |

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

Nothing is installed by `install.sh`; this is the reference of what the
configuration references, so a new machine knows what to install and why.
The same list, machine-readable, lives in [`packages/apt.txt`](packages/apt.txt).

| Package | Why | Without it |
| --- | --- | --- |
| `zsh` | the shell all of `shell/` configures | nothing to configure |
| `git` | clone, submodules, the `include.path` wiring | `install.sh` skips its git steps |
| `curl` | the oh-my-zsh install command | you install oh-my-zsh some other way |
| `tmux` | `tmux/` is its configuration | links exist, unused |
| `vim` | `zshrc` sets `EDITOR=vim`; vimrc migration incoming | `$EDITOR` points at nothing |
| `fzf` | the `fzf` plugin in `zshrc` | a startup error on every shell |
| `bat`, `fd-find` | guarded aliases (`bat`→`batcat`, `fd`→`fdfind`) | aliases stay dormant |
| `lazydocker` (brew) | the `lzd` alias, guarded | alias stays dormant |
| `docker` | the `dps` alias and the docker plugins | alias errors when used; plugins are completions-only |

Anything else you use daily (ripgrep, jq, node, python, …) is yours: the
configuration neither needs it nor references it.

## WSL

Clone into the WSL filesystem (`~/.dotfiles` inside the distro), not into
`/mnt/c/Users/...`. Cross-filesystem access from WSL is slow and carries Windows file
permissions that confuse shell tooling. Two clones on one machine is the right answer
here; they share a remote, which is what keeps them in step.
