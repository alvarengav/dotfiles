# Loaded automatically by oh-my-zsh from $ZSH_CUSTOM.

alias lzd=lazydocker
alias dps='docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"'
alias sdb=ssm-db

# Debian renames these two binaries; upstream names everywhere else.
(( $+commands[fdfind] )) && alias fd=fdfind
(( $+commands[batcat] )) && alias bat=batcat
