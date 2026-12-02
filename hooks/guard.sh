#!/usr/bin/env bash
# Charness guard: a PreToolUse hook for Claude Code.
#
# Claude Code runs this script before each Bash, Read, Edit, MultiEdit, Write
# and Grep tool call and sends the call as JSON on stdin. The script blocks
# two kinds of call:
#
#   1. Opening or changing obvious secret files: .env files (but not
#      .env.example and similar), SSH private keys and anything under .ssh/,
#      .aws/credentials, and .netrc.
#   2. Shell commands that are clearly destructive: recursive rm on /, your
#      home folder, the current folder, or a top-level system folder; a force
#      push to main or master; formatting or overwriting a disk; recursive
#      chmod or chown on /; and the classic fork bomb.
#
# It is deliberately narrow. It does not try to catch every risky command,
# and anything it does not recognise goes through Claude Code's normal
# permission flow.
#
# Exit codes, per the Claude Code hooks documentation:
#   0  no objection; the normal permission flow continues
#   2  block the tool call; the message on stderr is shown to Claude
# Any other code counts as a non-blocking error, so this script never uses one.
#
# JSON parsing uses jq, then python3, then a plain-text fallback, in that
# order. Set CHARNESS_JSON_PARSER=jq|python|raw to force one (the tests do).
# Works with the bash 3.2 that ships with macOS.

set -u

input="$(cat)"

parser="${CHARNESS_JSON_PARSER:-auto}"
if [ "$parser" = "auto" ]; then
  if command -v jq >/dev/null 2>&1; then
    parser="jq"
  elif command -v python3 >/dev/null 2>&1; then
    parser="python"
  else
    parser="raw"
  fi
fi

# get_field SCOPE KEY: print a string field. SCOPE is "top" for top-level
# fields (tool_name, cwd) or "input" for fields inside tool_input.
get_field() {
  scope="$1"
  key="$2"
  case "$parser" in
    jq)
      if [ "$scope" = "top" ]; then
        printf '%s' "$input" | jq -r --arg k "$key" '(.[$k] // empty) | strings' 2>/dev/null
      else
        printf '%s' "$input" | jq -r --arg k "$key" '(.tool_input[$k] // empty) | strings' 2>/dev/null
      fi
      ;;
    python)
      printf '%s' "$input" | python3 -I -c '
import json, sys
scope, key = sys.argv[1], sys.argv[2]
try:
    data = json.load(sys.stdin)
except Exception:
    sys.exit(0)
if scope == "input":
    data = data.get("tool_input") or {}
value = data.get(key)
if isinstance(value, str):
    sys.stdout.write(value)
' "$scope" "$key" 2>/dev/null
      ;;
    *)
      # Plain-text fallback: take the first "key": "value" pair and undo the
      # two most common JSON escapes. Good enough for a safety net.
      printf '%s' "$input" | tr '\n' ' ' |
        sed -nE 's/.*"'"$key"'"[[:space:]]*:[[:space:]]*"(([^"\\]|\\.)*)".*/\1/p' |
        sed -e 's/\\"/"/g' -e 's/\\\\/\\/g'
      ;;
  esac
}

block() {
  printf 'Blocked by the Charness guard: %s\n' "$1" >&2
  printf 'If this is really what you want, run it yourself in a terminal.\n' >&2
  exit 2
}

# strip_quotes WORD: drop single and double quotes from a shell word.
strip_quotes() {
  w="$1"
  w="${w//\"/}"
  w="${w//\'/}"
  printf '%s' "$w"
}

# is_secret_path PATH: succeed when PATH looks like a secret file.
is_secret_path() {
  p="$1"
  p="${p#@}"          # curl -d @file
  p="${p#<}"          # <file redirect written without a space
  base="${p##*/}"
  case "$base" in
    .env.example|.env.sample|.env.template|.env.dist|.env.defaults) return 1 ;;
    .env|.env.*) return 0 ;;
    id_rsa|id_dsa|id_ecdsa|id_ed25519|id_ecdsa_sk|id_ed25519_sk) return 0 ;;
    .netrc|_netrc) return 0 ;;
  esac
  case "$p" in
    .ssh|.ssh/*|*/.ssh|*/.ssh/*) return 0 ;;
    .aws/credentials|*/.aws/credentials) return 0 ;;
  esac
  return 1
}

# is_dangerous_target PATH: succeed when recursive deletion of PATH would be
# catastrophic.
is_dangerous_target() {
  t="$1"
  # Drop one trailing slash so "~/" and "~" compare the same ("/" stays "/").
  if [ "$t" != "/" ]; then
    t="${t%/}"
  fi
  case "$t" in
    '/'|'/*'|'~'|'~/*'|'$HOME'|'$HOME/*'|'${HOME}'|'${HOME}/*'|'.'|'./*'|'..'|'*') return 0 ;;
    '/etc'|'/usr'|'/bin'|'/sbin'|'/var'|'/opt'|'/System'|'/Library'|'/Applications'|'/Users'|'/home'|'/root') return 0 ;;
  esac
  return 1
}

# is_reader COMMAND: succeed for commands that print or send a file's contents.
is_reader() {
  case "$1" in
    cat|less|more|head|tail|bat|nl|strings|xxd|od|hexdump|base64|grep|egrep|fgrep|rg|awk|sed|source|.|curl|scp|rsync|nc|open) return 0 ;;
  esac
  return 1
}

# File tools (Read, Edit, Write, Grep) carry the path in file_path or path.
check_secret_file_tool() {
  for key in file_path path; do
    value="$(get_field input "$key")"
    if [ -n "$value" ] && is_secret_path "$value"; then
      block "$value looks like a secret file (keys, passwords or tokens). Claude should not open or change it. Edit it yourself if you need to."
    fi
  done
}

# check_segment WORDS...: inspect one simple command.
check_segment() {
  # Skip leading VAR=value assignments and wrappers like sudo.
  while [ "$#" -gt 0 ]; do
    case "$1" in
      sudo|command|exec|nohup|time|env) shift ;;
      [A-Za-z_]*=*) shift ;;
      *) break ;;
    esac
  done
  [ "$#" -gt 0 ] || return 0

  cmd="$(strip_quotes "$1")"
  cmd="${cmd##*/}"
  shift

  # Secret files read or sent by a command, or fed in with "<".
  prev=""
  for raw in "$@"; do
    tok="$(strip_quotes "$raw")"
    candidate="$tok"
    case "$tok" in
      --*=*|-*=*) candidate="${tok#*=}" ;;
    esac
    if is_secret_path "$candidate"; then
      case "$tok" in
        '<'*) block "reading $candidate, which looks like a secret file." ;;
      esac
      if [ "$prev" = "<" ] || is_reader "$cmd"; then
        block "$cmd on $candidate, which looks like a secret file. Claude should not read or send it."
      fi
    fi
    prev="$tok"
  done

  case "$cmd" in
    rm)
      recursive=0
      targets=""
      for raw in "$@"; do
        tok="$(strip_quotes "$raw")"
        case "$tok" in
          --recursive) recursive=1 ;;
          --*) ;;
          -*[rR]*) recursive=1 ;;
          -*) ;;
          *) if is_dangerous_target "$tok"; then targets="$targets $tok"; fi ;;
        esac
      done
      if [ "$recursive" = 1 ] && [ -n "$targets" ]; then
        block "recursive rm on${targets}. That would delete far more than one project."
      fi
      ;;
    git)
      # Find the "push" subcommand, skipping global options like -C <dir>.
      saw_push=0
      force=0
      protected=0
      positional=0
      skip_next=0
      for raw in "$@"; do
        tok="$(strip_quotes "$raw")"
        if [ "$saw_push" = 0 ]; then
          if [ "$skip_next" = 1 ]; then skip_next=0; continue; fi
          case "$tok" in
            -C|-c|--git-dir|--work-tree) skip_next=1 ;;
            push) saw_push=1 ;;
            -*) ;;
            *) return 0 ;;   # some other git subcommand
          esac
          continue
        fi
        case "$tok" in
          --force|--force-with-lease|--force-with-lease=*|--force-if-includes) force=1 ;;
          --*) ;;
          -*f*) force=1 ;;
          -*) ;;
          *)
            positional=$((positional + 1))
            case "$tok" in +*) force=1 ;; esac
            case "$tok" in
              main|master|+main|+master|*:main|*:master|refs/heads/main|refs/heads/master|*:refs/heads/main|*:refs/heads/master) protected=1 ;;
            esac
            ;;
        esac
      done
      if [ "$saw_push" = 1 ] && [ "$force" = 1 ]; then
        if [ "$protected" = 0 ] && [ "$positional" -le 1 ]; then
          # No branch named, so git pushes the current branch. Check it.
          cwd="$(get_field top cwd)"
          [ -n "$cwd" ] || cwd="."
          branch="$(git -C "$cwd" symbolic-ref --short HEAD 2>/dev/null || true)"
          case "$branch" in main|master) protected=1 ;; esac
        fi
        if [ "$protected" = 1 ]; then
          block "force push to main or master. That can erase other people's work on the shared branch."
        fi
      fi
      ;;
    mkfs|mkfs.*|newfs|newfs_*)
      block "$cmd formats a disk."
      ;;
    diskutil)
      for raw in "$@"; do
        tok="$(strip_quotes "$raw")"
        case "$tok" in
          erase*|zeroDisk|randomDisk|secureErase|partitionDisk) block "diskutil $tok erases a disk." ;;
        esac
      done
      ;;
    dd)
      for raw in "$@"; do
        tok="$(strip_quotes "$raw")"
        case "$tok" in
          of=/dev/null|of=/dev/zero|of=/dev/stdout|of=/dev/stderr) ;;
          of=/dev/*) block "dd writing straight to a disk device ($tok)." ;;
        esac
      done
      ;;
    chmod|chown|chgrp)
      recursive=0
      root=0
      for raw in "$@"; do
        tok="$(strip_quotes "$raw")"
        case "$tok" in
          --recursive|-*R*) recursive=1 ;;
          '/'|'/*'|'~'|'~/'|'$HOME'|'${HOME}') root=1 ;;
        esac
      done
      if [ "$recursive" = 1 ] && [ "$root" = 1 ]; then
        block "recursive $cmd on / or your home folder."
      fi
      ;;
  esac
  return 0
}

check_bash_command() {
  command_text="$(get_field input command)"
  [ -n "$command_text" ] || return 0

  # Fork bomb, in its usual spelling.
  squashed="$(printf '%s' "$command_text" | tr -d '[:space:]')"
  case "$squashed" in
    *':(){:|:&};:'*) block "this is a fork bomb." ;;
  esac

  # Shell redirection straight onto a disk device.
  if printf '%s' "$command_text" | grep -Eq '>[[:space:]]*/dev/(disk|rdisk|sd|nvme|hd)[a-z0-9]*'; then
    block "writing straight to a disk device."
  fi

  # Split into simple commands on ; & | newlines, $( ) and backticks, then
  # check each one on its own. set -f stops the shell expanding * while it
  # splits words.
  segments="$(printf '%s\n' "$command_text" | awk '{ gsub(/\$\(|[()`;&|]/, "\n"); print }')"
  while IFS= read -r segment; do
    [ -n "$segment" ] || continue
    set -f
    read -r -a words <<< "$segment"
    set +f
    [ "${#words[@]}" -gt 0 ] || continue
    check_segment "${words[@]}"
  done <<< "$segments"
}

tool_name="$(get_field top tool_name)"

case "$tool_name" in
  Bash) check_bash_command ;;
  Read|Edit|MultiEdit|Write|Grep) check_secret_file_tool ;;
esac

exit 0
