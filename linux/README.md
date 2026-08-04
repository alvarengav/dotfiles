# Linux

Empty for now. When bash/zsh gets configured on Linux or WSL, it goes here:

```
linux/
├── shell/
│   ├── bashrc          -> ~/.bashrc sources this
│   ├── aliases.sh
│   └── functions/      same pattern as windows/powershell/functions
└── install.sh          bootstrap (the install.ps1 equivalent)
```

Whatever lives in `shared/` (git, nvim) is reused as-is from Linux: `install.sh` links
`~/.gitconfig` and `~/.config/nvim` to the same content Windows uses. That is why this
is one repo and not two.
