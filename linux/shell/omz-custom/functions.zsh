# Loaded automatically by oh-my-zsh from $ZSH_CUSTOM.
#
# Autoloads every file in functions/: one function per file, named after the
# file -- the same convention as windows/powershell/functions/. To add one,
# create functions/<name>; nothing else changes. oh-my-zsh.sh has already put
# $ZSH_CUSTOM/functions on fpath by the time this file runs.
() {
  local -a names=($ZSH_CUSTOM/functions/*(N.:t))
  # Only plain names: a README.md or an editor backup (ssm-db~) is not a function.
  names=(${names:#*[.~]*})
  # Never call autoload with no names: it would print every autoloaded
  # function in the shell instead of doing nothing.
  if (( $#names )); then
    autoload -Uz -- $names
  fi
}
