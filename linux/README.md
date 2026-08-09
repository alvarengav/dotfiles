# Linux

Not written yet. This file records the intended layout so it does not get invented
twice.

```
linux/
├── shell/
│   ├── bashrc          -> ~/.bashrc sources this
│   ├── aliases.sh
│   ├── functions/      one file per function, same convention as windows/powershell
│   └── distro/         ONLY the differences, loaded by ID from /etc/os-release
│       ├── ubuntu.sh
│       └── arch.sh
├── packages/
│   ├── apt.txt
│   ├── pacman.txt
│   └── dnf.txt
└── install.sh          bootstrap; picks the package list from /etc/os-release
```

## Why not a folder per distro

Two different things get conflated here, and only one of them actually varies:

| | Varies by distro |
| --- | --- |
| bashrc, aliases, functions, prompt, keybindings | almost never |
| package manager and package names | always |

Bash is bash on Ubuntu, Arch and Fedora. What differs is `apt` vs `pacman` vs `dnf`,
and that the same tool is packaged under different names — `fd-find` on Debian, `fd` on
Arch; `bat`'s binary is `batcat` on Ubuntu.

So a `linux/ubuntu/bashrc` next to a `linux/arch/bashrc` means two copies of one file.
Fix an alias in one, forget the other, and months later two shells behave differently
for no discoverable reason. That is the same drift that makes two separate repos a bad
idea, just at a smaller scale.

Split by what actually varies. `windows/packages/` already does this: three package
managers (scoop, winget, PSGallery), one configuration. `distro/` exists for real
divergence when it shows up, and holds only the delta — never a full copy.

## What `shared/` gives you for free

`shared/git/gitconfig` and `shared/nvim/` are consumed unchanged from Linux.
`install.sh` links `~/.gitconfig` and `~/.config/nvim` at the same content Windows uses.
That is the whole reason this is one repo instead of two.

## WSL

Clone into the WSL filesystem (`~/.dotfiles` inside the distro), not into
`/mnt/c/Users/...`. Cross-filesystem access from WSL is slow and carries Windows file
permissions that confuse shell tooling. Two clones on one machine is the right answer
here; they share a remote, which is what keeps them in step.
