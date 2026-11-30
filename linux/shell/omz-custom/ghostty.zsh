# Tab completion for ghostty-profile: the profile names in linux/ghostty/profiles/.
# Loaded automatically by oh-my-zsh from $ZSH_CUSTOM, after compinit.
_ghostty-profile() {
  local -a names=(${XDG_CONFIG_HOME:-$HOME/.config}/ghostty/profiles/*.ghostty(N:t:r))
  _describe 'Ghostty profile' names
}
compdef _ghostty-profile ghostty-profile
