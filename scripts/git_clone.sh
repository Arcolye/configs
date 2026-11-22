# Route GitHub shorthand clones through gh:
#   git clone lander [dir] [git flags]       -> gh repo clone lander [dir] -- [git flags]
#   git clone rails/rails [dir] [git flags]  -> gh repo clone rails/rails [dir] -- [git flags]
# URLs, scp-style remotes (git@host:path), local paths, and clones with
# leading flags fall through to plain git clone.
git() {
  if [[ "$1" == clone && $# -ge 2 ]]; then
    local repo="$2"
    if [[ "$repo" =~ ^[A-Za-z0-9_.-]+(/[A-Za-z0-9_.-]+)?$ && "$repo" != [-.]* && ! -e "$repo" ]]; then
      shift 2
      local args=()
      if [[ $# -gt 0 && "$1" != -* ]]; then
        args+=("$1")
        shift
      fi
      [[ $# -gt 0 ]] && args+=(-- "$@")
      gh repo clone "$repo" "${args[@]}"
      return
    fi
  fi
  command git "$@"
}
