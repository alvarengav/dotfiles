#!/usr/bin/env bash
# Runs install.sh's primitives, and install.sh itself, against a throwaway HOME.
# Never point this at the real one.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FAILED=0
TEMPDIRS=()

check() { # check <description> <condition-exit-code>
  if [ "$2" -eq 0 ]; then echo "  ok   - $1"; else echo "  FAIL - $1"; FAILED=1; fi
}

cleanup() { [ "${#TEMPDIRS[@]}" -eq 0 ] || rm -rf "${TEMPDIRS[@]}"; }
trap cleanup EXIT

# Isolates HOME *and* every variable a target could be derived from. HOME alone
# is not enough: ZSH, ZDOTDIR and the XDG vars are exported in real shells, so a
# target computed from one of them would escape into the real home from inside a
# harness that claims to be safe. GIT_CONFIG_GLOBAL/GIT_CONFIG_SYSTEM are the
# same class of escape: install.sh writes through `git config --global`, which
# honours GIT_CONFIG_GLOBAL over HOME, so an exported one would send every git
# config call in this suite into the real global config.
fresh_home() {
  FAKE=$(mktemp -d) || {
    echo "FATAL: mktemp -d failed; aborting rather than risk operating on a real path" >&2
    exit 1
  }
  [ -n "$FAKE" ] && [ -d "$FAKE" ] || {
    echo "FATAL: mktemp -d returned an unusable path: '$FAKE'" >&2
    exit 1
  }
  TEMPDIRS+=("$FAKE")
  export HOME="$FAKE"
  unset ZSH ZDOTDIR XDG_CONFIG_HOME XDG_DATA_HOME XDG_CACHE_HOME XDG_STATE_HOME \
    GIT_CONFIG_GLOBAL GIT_CONFIG_SYSTEM
}

# Backups are named .<something>.dotfiles-backup.<stamp> -- they are dotfiles, so
# plain `ls` does not list them and `ls | grep` silently never matches.
backups() { ls -A "$1" 2>/dev/null | grep dotfiles-backup; }

# Runs a body with install.sh's functions loaded but the installer itself not
# executed. Each call is a subshell, so `set -e` from install.sh cannot abort the
# harness and WHATIF cannot leak between cases.
with_lib() { # with_lib <bash source to eval>
  local body="$1"
  (
    # `source` inside a function inherits that function's positional parameters.
    # Without this, install.sh's argument parser receives $body as $1, rejects it
    # as an unknown option and exits 2 before defining a single primitive --
    # which reads as "all primitives broken" while nothing is wrong with them.
    set --
    export DOTFILES_INSTALL_LIB_ONLY=1
    . "$ROOT/install.sh"
    set +eu
    eval "$body"
  )
}

echo "== primitives: backup_item =="

fresh_home
with_lib 'backup_item "$HOME/.absent"; [ -z "$(ls -A "$HOME")" ]'
check "absent target: nothing created" $?

fresh_home
echo ORIGINAL > "$FAKE/.zshrc"
with_lib '
  backup_item "$HOME/.zshrc"
  [ ! -e "$HOME/.zshrc" ] || exit 1
  b=$(ls -A "$HOME" | grep dotfiles-backup) || exit 1
  [ "$(cat "$HOME/$b")" = ORIGINAL ]'
check "regular file: moved aside with its content intact" $?

fresh_home
ln -s /nonexistent/target "$FAKE/.zshrc"
with_lib '
  backup_item "$HOME/.zshrc"
  [ ! -L "$HOME/.zshrc" ] || exit 1
  ls -A "$HOME" | grep -q dotfiles-backup'
check "dangling symlink: backed up, not left in place" $?

fresh_home
echo FIRST > "$FAKE/.zshrc"
with_lib '
  backup_item "$HOME/.zshrc"
  echo SECOND > "$HOME/.zshrc"
  backup_item "$HOME/.zshrc"
  [ "$(ls -A "$HOME" | grep -c dotfiles-backup)" -eq 2 ] || exit 1
  grep -rqx FIRST "$HOME"'
check "two backups in the same second: neither overwrites the other" $?

echo "== primitives: install_link and install_stub =="

fresh_home
# Tests -L as well as -e. If the missing-source guard regressed, `ln -s` would
# still run and leave a dangling symlink -- and -e on a dangling symlink is
# false, so `! -e` alone reports ok for exactly the failure it is named after.
with_lib '
  install_link "$ROOT/does-not-exist" "$HOME/.vim"
  [ ! -e "$HOME/.vim" ] && [ ! -L "$HOME/.vim" ]'
check "missing source: skipped, no broken link left behind" $?

fresh_home
with_lib '
  install_link "$ROOT/linux/shell/zshrc" "$HOME/deep/nested/rc"
  [ -L "$HOME/deep/nested/rc" ]'
check "install_link creates missing parent directories" $?

fresh_home
with_lib '
  install_stub "$ROOT/linux/shell/zshrc" "$HOME/deep/nested/rc"
  [ -f "$HOME/deep/nested/rc" ] && grep -q "$ROOT" "$HOME/deep/nested/rc"'
check "install_stub creates missing parent directories" $?

fresh_home
with_lib '
  install_link "$ROOT/linux/shell/zshrc" "$HOME/.zshrc"
  before=$(readlink "$HOME/.zshrc")
  install_link "$ROOT/linux/shell/zshrc" "$HOME/.zshrc"
  [ "$(readlink "$HOME/.zshrc")" = "$before" ] || exit 1
  [ -z "$(ls -A "$HOME" | grep dotfiles-backup)" ]'
check "relinking an identical link: skipped, no backup churn" $?

fresh_home
ln -s /somewhere/else "$FAKE/.zshrc"
with_lib '
  install_link "$ROOT/linux/shell/zshrc" "$HOME/.zshrc"
  [ "$(readlink "$HOME/.zshrc")" = "$ROOT/linux/shell/zshrc" ] || exit 1
  ls -A "$HOME" | grep -q dotfiles-backup'
check "foreign symlink: replaced, and the old one is kept" $?

fresh_home
echo ORIGINAL > "$FAKE/.zshrc"
with_lib '
  WHATIF=1
  install_link "$ROOT/linux/shell/zshrc" "$HOME/.tmux.conf"
  install_stub "$ROOT/linux/shell/zshrc" "$HOME/.zshrc"
  [ "$(cat "$HOME/.zshrc")" = ORIGINAL ] || exit 1
  [ ! -e "$HOME/.tmux.conf" ] || exit 1
  [ -z "$(ls -A "$HOME" | grep dotfiles-backup)" ]'
check "what-if: writes nothing, moves nothing, on either primitive" $?

echo "== end to end =="

fresh_home
"$ROOT/install.sh" --what-if >/dev/null 2>&1
check "--what-if exits clean" $?
[ -z "$(ls -A "$FAKE")" ]; check "--what-if leaves the fake HOME empty" $?

fresh_home
"$ROOT/install.sh" >/dev/null 2>&1
check "a plain run exits clean" $?
[ -L "$FAKE/.zshrc" ] || [ -f "$FAKE/.zshrc" ]; check ".zshrc exists" $?
# Exact line, not a substring grep: a stub sourcing the wrong repo file would
# still contain "$ROOT" somewhere and pass a looser check.
{ [ -L "$FAKE/.zshrc" ] && readlink "$FAKE/.zshrc" | grep -q "$ROOT"; } ||
  grep -qxF "source \"$ROOT/linux/shell/zshrc\"" "$FAKE/.zshrc" 2>/dev/null
check ".zshrc points at the repo, as a link or as a stub" $?

# Nothing above asserts the tmux links or the git keys -- a typo in either tmux
# path would surface only as install_link's "source does not exist" skip, and
# the suite would still print all-green.
[ "$(readlink -f "$FAKE/.tmux.conf" 2>/dev/null)" = "$(readlink -f "$ROOT/linux/tmux/upstream/.tmux.conf")" ]
check ".tmux.conf resolves into the repo" $?
[ "$(readlink -f "$FAKE/.tmux.conf.local" 2>/dev/null)" = "$(readlink -f "$ROOT/linux/tmux/tmux.conf.local")" ]
check ".tmux.conf.local resolves into the repo" $?
git config --file "$FAKE/.gitconfig" --get-all include.path 2>/dev/null | grep -qxF "$ROOT/shared/git/gitconfig"
check "include.path gained the repo's gitconfig" $?
[ "$(git config --file "$FAKE/.gitconfig" --get core.excludesFile 2>/dev/null)" = "$ROOT/shared/git/ignore" ]
check "core.excludesFile gained the repo's ignore file" $?

fresh_home
echo "ORIGINAL CONTENT" > "$FAKE/.zshrc"
"$ROOT/install.sh" >/dev/null 2>&1
check "run over an existing file exits clean" $?
[ -n "$(backups "$FAKE")" ]; check "a backup was created" $?
# Read the backup by name. A recursive grep over the fake HOME would also match
# the original .zshrc if no backup was ever made, reporting ok for a run that
# lost the file -- the same vacuous-pass class as `ls | grep`.
b="$(backups "$FAKE" | head -1)"
[ -n "$b" ] && [ "$(cat "$FAKE/$b")" = "ORIGINAL CONTENT" ]
check "the backup holds the original content" $?

fresh_home
# Both runs are asserted. $? is overwritten by the second call, so a single
# assertion after the pair would miss a first run that crashed.
"$ROOT/install.sh" >/dev/null 2>&1
check "the first run exits clean" $?
"$ROOT/install.sh" >/dev/null 2>&1
check "the second run exits clean" $?
[ -z "$(backups "$FAKE")" ]; check "second run creates no backup" $?

fresh_home
echo "USER BASHRC" > "$FAKE/.bashrc"
"$ROOT/install.sh" >/dev/null 2>&1
check "run with a .bashrc present exits clean" $?
[ "$(cat "$FAKE/.bashrc")" = "USER BASHRC" ]; check ".bashrc is unchanged" $?

echo "== argument parsing =="

fresh_home
"$ROOT/install.sh" --bogus-flag >/dev/null 2>&1
rc=$?
[ "$rc" -eq 2 ]
check "unknown option exits 2" $?

fresh_home
"$ROOT/install.sh" -h >/dev/null 2>&1
check "-h exits 0" $?

fresh_home
"$ROOT/install.sh" --help >/dev/null 2>&1
check "--help exits 0" $?

echo "== what-if: the submodule checkout is previewed, not executed =="

fresh_home
out="$("$ROOT/install.sh" --what-if 2>&1)"
rc=$?
check "--what-if exits clean" "$rc"
[ -z "$(ls -A "$FAKE")" ]
check "--what-if leaves the fake HOME empty" $?
printf '%s\n' "$out" | grep -qF "[what-if] git -C $ROOT submodule update --init --recursive"
check "the submodule update is previewed" $?

# Ordering: compare the *commands* themselves, not the step headers. A mutant
# that moved the "submodules" header early while leaving the real `git
# submodule update` in its old late position (after the whole link phase) would
# still print "==> submodules" before "==> tmux" and pass a header-only check --
# which is exactly the bug this test exists to catch (tmux linked before the
# submodule that provides its config is checked out).
sub_cmd_line="$(printf '%s\n' "$out" | grep -nF "[what-if] git -C $ROOT submodule update --init --recursive" | head -1 | cut -d: -f1)"
tmux_link_line="$(printf '%s\n' "$out" | grep -nF "[what-if] ln -s $ROOT/linux/tmux/upstream/.tmux.conf $FAKE/.tmux.conf" | head -1 | cut -d: -f1)"
[ -n "$sub_cmd_line" ] && [ -n "$tmux_link_line" ] && [ "$sub_cmd_line" -lt "$tmux_link_line" ]
check "submodule checkout command runs before the tmux install_link command" $?

echo "== dependencies step: warns, installs nothing =="

# The fake HOME has no ~/.oh-my-zsh, so the warn must fire and must carry the
# exact install command. The KEEP_ZSHRC=yes token in it is what stops the
# oh-my-zsh installer from moving the user's real ~/.zshrc aside -- the most
# dangerous string to lose from this file.
#
# A bare substring grep is not enough: appending a conflicting assignment to
# the same simple command -- `KEEP_ZSHRC=yes ... KEEP_ZSHRC=no sh -c ...` --
# still contains the substring "KEEP_ZSHRC=yes", but sh applies the *last*
# assignment for a repeated variable on one simple command, so the effective
# value would be "no" and oh-my-zsh's setup_zshrc() would be free to move the
# stub aside. Assert on the effective value: KEEP_ZSHRC set exactly once, and
# that one setting is "yes".
printf '%s\n' "$out" | grep -qF 'oh-my-zsh is missing'
check "missing oh-my-zsh: the dependencies step warns" $?
kz_line="$(printf '%s\n' "$out" | grep -F 'KEEP_ZSHRC' | head -1)"
kz_count="$(printf '%s' "$kz_line" | grep -o 'KEEP_ZSHRC' | wc -l)"
[ "$kz_count" -eq 1 ] && printf '%s' "$kz_line" | grep -qF 'KEEP_ZSHRC=yes'
check "the suggested install command sets KEEP_ZSHRC=yes exactly once" $?

# Nothing in the dependencies step may execute an install. The what-if run
# above proves the empty-HOME half; this proves no network/install command is
# even previewed -- a step that printed "[what-if] sh -c ..." would mean the
# reversal regressed and install.sh is installing oh-my-zsh again.
! printf '%s\n' "$out" | grep -E '^\s*\[what-if\] (sudo|sh -c|curl|apt|brew)' >/dev/null
check "no install command is previewed anywhere" $?

echo "== git not installed: every git guard holds =="

# Isolate git from PATH without also hiding the coreutils install.sh needs even
# under --what-if (dirname, basename, readlink -- mkdir/ln/cp/date are never
# actually exec'd under --what-if, only printed). git and those coreutils
# commonly live in the same directory on a merged-/usr system, so removing
# "git's directory" from PATH would take dirname etc. with it and fail for the
# wrong reason. A dedicated shadow directory sidesteps that.
shadow_bin="$(mktemp -d)"
TEMPDIRS+=("$shadow_bin")
bash_bin="$(command -v bash)"
can_isolate_git=1
for tool in dirname basename readlink; do
  tool_path="$(command -v "$tool" 2>/dev/null)" || { can_isolate_git=0; break; }
  ln -s "$tool_path" "$shadow_bin/$tool"
done
if [ "$can_isolate_git" -eq 1 ] && PATH="$shadow_bin" command -v git >/dev/null 2>&1; then
  can_isolate_git=0
fi

if [ "$can_isolate_git" -eq 1 ]; then
  fresh_home
  # Invoked through the resolved absolute path to bash, not a bare "bash": a
  # PATH-prefixed assignment on a simple command is used to resolve the
  # command word too, so "PATH=$shadow_bin bash ..." would fail to find bash
  # itself with the shadow PATH in place, for a reason unrelated to this test.
  out="$(PATH="$shadow_bin" "$bash_bin" "$ROOT/install.sh" --what-if 2>&1)"
  check "install.sh runs clean with git absent from PATH" $?
  # Two distinct guards print this message: the submodule step and the git
  # config group. Both must fire -- a count of 1 means one of them lost its
  # guard, and outside --what-if that guard is what stands between a git-less
  # machine and set -e aborting mid-$HOME.
  [ "$(printf '%s\n' "$out" | grep -cF '[skip] git not installed')" -eq 2 ]
  check "missing git: both git guards (submodules, git config) skip cleanly" $?
  printf '%s\n' "$out" | grep -qF 'zsh is not installed'
  check "missing zsh: the dependencies step warns" $?
else
  echo "  skip - could not build a git-free PATH with the coreutils install.sh needs"
fi

echo "== not a git checkout: the submodule guard skips, not aborts =="

# A scratch copy of install.sh in a bare directory simulates a tarball-style
# download: no .git, so there is nothing to restore submodules from. The step
# must skip with a message rather than let set -e abort the install.
scratch2="$(mktemp -d)"
TEMPDIRS+=("$scratch2")
cp "$ROOT/install.sh" "$scratch2/install.sh"

fresh_home
out="$("$scratch2/install.sh" 2>&1)"
check "install from a non-checkout scratch copy exits clean" $?
printf '%s\n' "$out" | grep -qF 'not a git checkout'
check "submodule step skips cleanly outside a git checkout" $?

echo "== the stub preserves machine-local additions =="

# The contract that replaced local.sh: everything below the stub's source line
# in ~/.zshrc belongs to the machine (tool installers append there), and
# re-running install.sh must leave it alone. An exact-match implementation
# would see the file "differs", back it up, and rewrite it -- the additions
# would survive only in a backup nobody reads. That is the wrong
# implementation this block exists to reject.
fresh_home
"$ROOT/install.sh" >/dev/null 2>&1
check "first run exits clean" $?
printf '\n# appended by a tool installer\nexport MACHINE_LINE=1\n' >> "$FAKE/.zshrc"
"$ROOT/install.sh" >/dev/null 2>&1
check "re-run over an appended-to stub exits clean" $?
[ "$(backups "$FAKE" | wc -l)" -eq 0 ]
check "re-run creates no backup of the appended-to stub" $?
grep -qF 'export MACHINE_LINE=1' "$FAKE/.zshrc"
check "the machine-local addition survives the re-run" $?
[ "$(grep -cxF "source \"$ROOT/linux/shell/zshrc\"" "$FAKE/.zshrc")" -eq 1 ]
check "the stub's source line is present exactly once" $?

exit "$FAILED"
