###### Alias
alias aliasg='alias | grep'
alias myip="curl https://ipinfo.io/json" # or /ip for plain-text ip
alias speedtest="curl -s https://raw.githubusercontent.com/sivel/speedtest-cli/master/speedtest.py | python -"
alias rcdg="bundle exec rdbg --nonstop --open -- ./bin/rails console"
alias rsdg="bundle exec rdbg --nonstop --open -- ./bin/rails server"
###### Alias

###### Functions
# Delete local branches already merged into the main branch, skipping any
# branch checked out in a worktree, then prune stale remote-tracking refs.
gsweep() {
  local main
  main=$(git_main_branch) || return 1

  local -a branches
  branches=(${(f)"$(
    git for-each-ref refs/heads --merged "$main" --format='%(refname:short) %(worktreepath)' \
      | awk -v main="$main" 'NF == 1 && $1 != main { print $1 }'
  )"})

  if (( $#branches )); then
    git branch -d "${branches[@]}"
  else
    echo "No merged branches to delete"
  fi
  echo
  git remote prune origin
}

# Claude Code profiles: the personal account by default, LegalNature with claude-ln.
# ~/.claude links to ~/.config/claude-ln, so tools that write to ~/.claude (LegalNature
# devtools, their update job) keep landing in the LegalNature profile. Inside a Claude Code
# session (CLAUDECODE is set) `claude` keeps that session's profile.
claude() {
  if [[ -n $CLAUDECODE ]]; then command claude "$@"; return; fi
  CLAUDE_CONFIG_DIR="$XDG_CONFIG_HOME/claude-personal" command claude "$@"
}
claude-ln() { (unset CLAUDE_CONFIG_DIR; command claude "$@") }
###### Functions

###### PATH
# path=("/opt/homebrew/opt/coreutils/libexec/gnubin" $path)
# path=("/opt/homebrew/opt/grep/libexec/gnubin" $path)
# path=("/opt/homebrew/opt/make/libexec/gnubin" $path)
# path=("/opt/homebrew/opt/llvm/bin" $path)
# Appended, not prepended: a repo's bin/ may add commands but must not shadow installed ones.
path+=("./bin")
###### PATH

###### Ngrok completions
if command -v /opt/homebrew/bin/ngrok &>/dev/null; then
  eval "$(/opt/homebrew/bin/ngrok completion)"
fi
###### Ngrok completions
