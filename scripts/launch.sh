#!/usr/bin/env bash
# Foreman launch builder. The coordinator runs it; workers never do. It writes
# and checks the run script for one Claude or Codex worker launch. It does not
# launch or supervise a worker. references/harnesses/shared.md ("A run script that
# `scripts/launch.sh write` writes takes `--capture DIR`") owns the capture.
# The recipes in references/harnesses/claude.md, codex.md, and shared.md
# ("Launch probe") are the specification: where this file differs, this file
# is wrong.
#
#   launch.sh write --kind K --worktree DIR --launch-file FILE --out RUN_SCRIPT
#       --capture DIR --events FILE --delivery OWNER/REPO#N --station S --attempt A
#       [--model M] [--effort E] [--add-dir DIR]... [--allow ENTRY]...
#       [--host-source FILE] [--result FILE] [--redact-env NAME]...
#     K: claude-write, claude-read, claude-write-probe, codex-write, codex-read,
#     codex-read-probe. Prints the Host grant: line for claude-write*.
#     Every kind requires --capture, --events, --delivery, --station and
#     --attempt; its run script ends in the capture block. --result is required
#     for a Codex kind; for a Claude kind it is only recorded. The capture DIR is
#     absolute and owner-only, and is not inside --worktree or work/; no capture
#     file in it is the launch file, the run script, or the result. FILE is an
#     absolute path ending in /events.jsonl; references/telemetry.md
#     ("appends each worker `tool-call` line when that call completes") owns
#     what the run script appends to it, its own worker events included. NAME is an environment variable name.
#     codex-read and codex-read-probe build the read recipe that
#     references/harnesses/codex.md ("The read recipe, for kinds") owns, and
#     refuse --add-dir and a --result that is a symlink or resolves into
#     work/. references/harnesses/codex.md ("owns the Codex read-station result
#     rule") governs the result file. They refuse
#     a --result directory that is, holds, or sits inside --worktree, or that is
#     $HOME or above it, compared by canonical path, or that is not owned by
#     the user or is writable by group or others.
#   launch.sh check RUN_SCRIPT [--worktree DIR]
#     --worktree is required for codex-read and codex-read-probe: their run
#     script does not name the worktree, and check applies the --result rule above.
#   launch.sh grant --source FILE --worktree DIR
#   launch.sh pack PACK --worktree DIR
#     The pack check; references/pack.md ("Pack check:") owns the rule.
#   launch.sh event --events FILE --delivery OWNER/REPO#N --station S --attempt A
#       --kind K [--time T] [NAME=VALUE | --file NAME=PATH]...
#       [--capture DIR [--log LOG]]
#     Appends one event line to FILE. references/telemetry.md ("Use these event
#     kinds when their trigger occurs") owns the kinds, their fields and when each is
#     written; ev_spec holds the same fields. A wrong call writes nothing.
#     --capture, for a check a worker ran, finds its start and end in that capture.
#   launch.sh ledger --events FILE --ledger FILE [--version HARNESS=VERSION]...
#     Rebuilds the "## Attempts" section of the ledger from FILE and the worker
#     captures, and leaves the rest as it is. references/telemetry.md ("This file
#     owns the attempt table.") owns what the cells mean; this script is the
#     specification of their format and arithmetic. It refuses to drop an attempt.
#   launch.sh run-check --dir DIR --events FILE --delivery OWNER/REPO#N
#       --station S --attempt A --command COMMAND
#     Runs COMMAND, one line, with bash in DIR and appends its two event lines to
#     FILE; references/telemetry.md ("The coordinator runs each such check with")
#     owns the rule. The output passes through and stdin is empty. INT, TERM and
#     HUP go to COMMAND and every process under it; run-check exits when they are
#     gone, and kills those still there after 10 seconds. KILL would leave COMMAND
#     running. COMMAND runs in the background, so it cannot use a terminal.
#
# Exit: 0 ok; 1 check violation (for write, no script was written; for pack, a cited rule file is not named; for
# event and ledger, nothing was written); 2 usage or
# input error. run-check exits with COMMAND's status once COMMAND starts. Every path input must be absolute.
set -u

MCP='{"mcpServers":{}}'
CLAUDE_WRITE_ALLOW=('Bash(git add *)' 'Bash(git commit *)' 'Bash(git status *)' 'Bash(git diff *)'
  'Bash(git log *)' 'Bash(git rev-parse *)' 'Bash(git show *)' 'Bash(git restore -- *)')
CLAUDE_WRITE_DENY=('Bash(git checkout *)' 'Bash(git reset --hard *)' 'Bash(git push *)' 'Bash(gh *)'
  'Bash(time *)' 'Bash(nice *)' 'Bash(timeout *)' 'Bash(nohup *)')
CLAUDE_READ_ALLOW=('Bash(git status *)' 'Bash(git rev-parse *)' 'Bash(git diff *)')
CLAUDE_READ_DENY=('Bash(grep -r*)' 'Bash(grep -R*)' 'Bash(grep --recursive*)'
  'Bash(grep --dereference-recursive*)' 'Bash(rg *)' 'Bash(find *)'
  'Bash(time *)' 'Bash(nice *)' 'Bash(timeout *)' 'Bash(nohup *)')
WRAP_RE='^Bash\((time|nice|timeout|nohup) '
FLOCK_RE='^Bash\(flock '
CLAUDE_FLAGS=' -p --verbose --disable-slash-commands --strict-mcp-config --permission-mode --output-format --model --effort --permission-prompts --add-dir --allowedTools --disallowedTools --mcp-config --tools '
KINDS=' claude-write claude-read claude-write-probe codex-write codex-read codex-read-probe '
ALLOW_RE='^Bash\(.+\)$'
READ_RE='^Read\(/(/.*)\)$'
SAFE_RE='^/[A-Za-z0-9._+@-]+(/[A-Za-z0-9._+@-]+)*$'
EFFORT_RE='^model_reasoning_effort="[^"]*"$'
PATHPOL_RE='^shell_environment_policy\.set\.PATH="([^"\\]*)"$'
HEAD_RE='^# Foreman launch \((claude-write|claude-read|claude-write-probe|codex-write|codex-read|codex-read-probe)\)\. Written by scripts/launch\.sh; verify with scripts/launch\.sh check\.$'
CD_RE="^cd -- '(/[^']*)'\$"
EXEC0='exec "${argv[@]}"'
NAME_RE='^[A-Za-z_][A-Za-z0-9_]*$'
NAMES_RE='^([A-Za-z_][A-Za-z0-9_]*( [A-Za-z_][A-Za-z0-9_]*)*)?$'
LF_RE="^lf='(/[^']*)'\$"
CAP_RE="^cap='(/[^']*)'\$"
RENV_RE="^redact_env='([^']*)'\$"
DELIV_RE="^[^/' ]+/[^#' ]+#[0-9]+\$"
EV_LINES=(events delivery station attempt result)
# The time, attempt and station of an event line.
EV_TIME_RE='^[0-9]{4}-(0[1-9]|1[0-2])-(0[1-9]|[12][0-9]|3[01])T([01][0-9]|2[0-3]):[0-5][0-9]:[0-5][0-9]([.][0-9]{1,6})?Z$'
EV_ATT_RE='^(—|[1-9][0-9]*|r[1-9][0-9]* · [1-9][0-9]*( · vote [1-9][0-9]*)?|probe (read|write)( [1-9][0-9]*)?|correction|CI wait [1-9][0-9]*|repair [1-9][0-9]*)$'
EV_STAGES=' triage ready planning plan-review implementing review fix pre-merge ready-to-deploy '
CAP_NAMES='stdout stderr exit capture-error stream telemetry-error'

die() { printf 'launch.sh: %s\n' "$*" >&2; exit 2; }
need_abs() { case $2 in /*) ;; *) die "$1 must be an absolute path: $2" ;; esac; }
need_plain() { case $2 in *"'"* | *$'\n'*) die "$1 cannot hold a quote or newline: $2" ;; esac; }
is_abs_dir() { case $1 in /*) [ -d "$1" ] ;; *) return 1 ;; esac; }
safe_path() { [[ $1 =~ $SAFE_RE ]] || return 1; case "$1/" in */./* | */../*) return 1 ;; esac; }
mode_of() { local m; m=$(ls -ld -- "$1" 2>/dev/null) && printf '%s' "${m:0:10}"; }

# root_bad RESULT_DIR WORKTREE: prints why RESULT_DIR cannot be the parent of a
# codex read kind's private writable root, RESULT_DIR/work, by canonical path;
# prints nothing when it can. Its location and permissions bound that root.
root_bad() {
  local rd rw hm
  rd=$(realpath -e -- "$1" 2>/dev/null) || { printf 'result directory does not resolve: %s' "$1"; return 0; }
  rw=$(realpath -e -- "$2" 2>/dev/null) || { printf 'worktree does not resolve: %s' "$2"; return 0; }
  hm=$(realpath -e -- "${HOME:-}" 2>/dev/null) || { printf 'HOME does not resolve: %s' "${HOME-}"; return 0; }
  case ${rd%/}/ in "${rw%/}"/*) printf 'result directory %s is inside the worktree %s' "$rd" "$rw"; return 0 ;; esac
  case ${rw%/}/ in "${rd%/}"/*) printf 'result directory %s contains the worktree %s' "$rd" "$rw"; return 0 ;; esac
  case ${hm%/}/ in "${rd%/}"/*) printf 'result directory %s is HOME or an ancestor of it' "$rd"; return 0 ;; esac
  # A shared directory such as /tmp, /var/tmp, or /dev/shm cannot be the parent of that root.
  [ -O "$rd" ] || { printf 'result directory %s is not owned by the current user' "$rd"; return 0; }
  case $(mode_of "$rd") in ?????w???? | ????????w?) printf 'result directory %s is writable by group or others' "$rd" ;; esac
  return 0
}

# cap_bad DIR WORKTREE RESULT LAUNCH_FILE RUN_SCRIPT: prints why DIR cannot hold
# a capture, by canonical path; prints nothing when it can. RESULT is empty for
# a Claude kind. A DIR that does not exist yet passes the checks that need it.
cap_bad() {
  local rc rw n c
  rc=$(realpath -m -- "$1") && rw=$(realpath -m -- "$2") || { printf 'does not resolve: %s' "$1"; return 0; }
  case $rc/ in "${rw%/}"/*) printf 'is inside the worktree: %s' "$1"; return 0 ;; esac
  if [ -n "$3" ]; then
    rw=$(realpath -m -- "$(dirname -- "$3")/work")
    case $rc/ in "${rw%/}"/*) printf 'resolves into the writable root: %s' "$1"; return 0 ;; esac
  fi
  for n in $CAP_NAMES; do
    c=$(realpath -m -- "$1/$n")
    [ "$c" != "$(realpath -m -- "$4")" ] || { printf '%s is the launch file' "$1/$n"; return 0; }
    [ "$c" != "$(realpath -m -- "$5")" ] || { printf '%s is the run script' "$1/$n"; return 0; }
    [ -z "$3" ] || [ "$c" != "$(realpath -m -- "$3")" ] || { printf '%s is the result' "$1/$n"; return 0; }
  done
  [ -e "$1" ] || [ -L "$1" ] || return 0
  { [ -d "$1" ] && ! [ -L "$1" ] && [ -O "$1" ] && [ "$(mode_of "$1")" = drwx------ ]; } \
    || { printf 'is not an owner-only directory: %s' "$1"; return 0; }
  n=$(root_bad "$1" "$2")
  [ -z "$n" ] || printf 'is refused: %s' "$n"
  return 0
}

# ---- grant: the host-grant rule of references/harnesses/claude.md ----

# Prints each inline code span of a Markdown file whose whole content is a path
# starting with ~/ or /, in source order. Fenced blocks are skipped: a fence is
# closed only by the same character, at least as long, with nothing after it.
# A fence inside a blockquote or list item is a fence too: each line is first
# matched against the open containers (tabs expanded to 4 columns), and a fence
# also ends where its container ends.
SPAN_AWK='
function opens(s,   i, n, c) {
  i = 1; while (i <= 3 && substr(s, i, 1) == " ") i++
  c = substr(s, i, 1)
  if (c != "`" && c != "~") return 0
  n = 0; while (substr(s, i + n, 1) == c) n++
  if (n < 3) return 0
  if (c == "`" && index(substr(s, i + n), "`")) return 0
  fc = c; fl = n; return 1
}
function closes(s,   i, n) {
  i = 1; while (i <= 3 && substr(s, i, 1) == " ") i++
  n = 0; while (substr(s, i + n, 1) == fc) n++
  return n >= fl && substr(s, i + n) ~ /^[ \t]*$/
}
function scan(s,   i, j, n, m, len, span) {
  len = length(s); i = 1
  while (i <= len) {
    if (substr(s, i, 1) == "\\") { i += 2; continue }
    if (substr(s, i, 1) != "`") { i++; continue }
    n = 0; while (substr(s, i + n, 1) == "`") n++
    j = i + n
    while (j <= len) {
      if (substr(s, j, 1) != "`") { j++; continue }
      m = 0; while (substr(s, j + m, 1) == "`") m++
      if (m == n) break
      j += m
    }
    if (j > len) { i += n; continue }
    span = substr(s, i + n, j - i - n)
    gsub(/\n/, " ", span)
    if (span ~ /^ .* $/ && span !~ /^ *$/) span = substr(span, 2, length(span) - 2)
    if (span ~ /^(~\/|\/)[^[:space:]]*$/) print span
    i = j + n
  }
}
function flush() { if (blk != "") scan(blk); blk = "" }
function untab(s,   o, c, i) {
  o = ""
  for (i = 1; i <= length(s); i++) {
    c = substr(s, i, 1)
    if (c != "\t") o = o c
    else do { o = o " " } while (length(o) % 4)
  }
  return o
}
function sp(s,   n) { n = 0; while (substr(s, n + 1, 1) == " ") n++; return n }
# rest(s): matches s against the open containers (ct[i] "q" for a blockquote,
# "l" for a list item with content column cw[i]); sets km to the number
# matched and returns what follows them.
function rest(s,   n) {
  for (km = 0; km < nc; km++) {
    n = sp(s)
    if (ct[km + 1] == "q") {
      if (n > 3 || substr(s, n + 1, 1) != ">") break
      s = substr(s, n + 2); if (substr(s, 1, 1) == " ") s = substr(s, 2)
    } else if (s !~ /^ *$/) {
      if (n < cw[km + 1]) break
      s = substr(s, cw[km + 1] + 1)
    }
  }
  return s
}
# starts(s): opens each blockquote or list item that starts s; returns the rest.
function starts(s,   n, m, k, t, c) {
  while (1) {
    n = sp(s)
    if (n > 3) return s
    t = substr(s, n + 1)
    if (substr(t, 1, 1) == ">") {
      ct[++nc] = "q"; s = substr(t, 2); if (substr(s, 1, 1) == " ") s = substr(s, 2)
      continue
    }
    if (!match(t, /^([-+*]|[0-9]+[.)])/)) return s
    m = RLENGTH; c = substr(t, m + 1, 1)
    if (c != " " && c != "") return s
    k = sp(substr(t, m + 1))
    if (k > 4 || substr(t, m + k + 1) == "") k = 1
    ct[++nc] = "l"; cw[nc] = n + m + k; s = substr(s, n + m + k + 1)
  }
}
{
  s = rest(untab($0))
  if (infence) {
    if (km == nc) { if (closes(s)) infence = 0; next }
    infence = 0
  }
  k = nc; nc = km; s = starts(s)
  if (opens(s)) { flush(); infence = 1; next }
  if (nc == km && km < k && blk != "" && s !~ /^ *$/) nc = k # lazy paragraph line
}
/^[ \t]*$/ { flush(); next }
{ blk = (blk == "" ? $0 : blk "\n" $0) }
END { flush() }
'

# grant SOURCE WORKTREE: sets GRANT_LINE (the ledger line) and GRANT_READS
# (the Read(//...) entries, each E then R when R differs).
grant() {
  local src=$1 wtr p e r why paths seen=$'\n' granted= skipped=
  GRANT_READS=()
  if ! [ -e "$src" ]; then GRANT_LINE='Host grant: no host-directed files; source missing'; return; fi
  if ! [ -f "$src" ]; then GRANT_LINE='Host grant: no host-directed files; source not a regular file'; return; fi
  if ! [ -r "$src" ]; then GRANT_LINE='Host grant: no host-directed files; source unreadable'; return; fi
  wtr=$(realpath -- "$2")
  paths=$(awk "$SPAN_AWK" "$src")
  if [ -z "$paths" ]; then GRANT_LINE='Host grant: no host-directed files; source names no path'; return; fi
  while IFS= read -r p; do
    case $p in '~/'*) e=$HOME${p#'~'} ;; *) e=$p ;; esac
    case $seen in *$'\n'"$e"$'\n'*) continue ;; esac
    seen=$seen$e$'\n'
    why= r=
    if ! [ -e "$e" ]; then
      why=missing
    else
      r=$(realpath -- "$e")
      if [ -d "$r" ]; then why=directory
      elif ! [ -f "$r" ]; then why='not a regular file'
      elif ! [ -r "$r" ]; then why=unreadable
      elif [ "$r" = "$wtr" ] || [ "${r#"$wtr"/}" != "$r" ]; then why='inside the worktree'
      elif ! safe_path "$e" || ! safe_path "$r"; then why='unsafe path'
      fi
    fi
    if [ -n "$why" ]; then skipped=${skipped:+$skipped, }"$p ($why)"; continue; fi
    GRANT_READS+=("Read(/$e)")
    if [ "$r" = "$e" ]; then
      granted=${granted:+$granted, }$e
    else
      GRANT_READS+=("Read(/$r)")
      granted=${granted:+$granted, }"$e -> $r"
    fi
  done <<EOF
$paths
EOF
  if [ -n "$granted" ]; then GRANT_LINE="Host grant: $granted${skipped:+; skipped $skipped}"
  else GRANT_LINE="Host grant: no host-directed files; skipped $skipped"; fi
}

# ---- capture: the block that ends every kind's run script ----

# The redaction program of the capture. It implements the credential
# redaction of references/security.md item 6 on every stream and, with host set,
# the host-grant redaction of references/harnesses/claude.md ("Before any output
# of a run under a host grant is written") on both Claude streams. It reads the
# credential values from ENVIRON, never argv: each value whose variable name
# matches the pattern below, or is listed in names. A line that parses as one
# JSON object is rewritten token by token, so its structure is kept; any other
# line is redacted as text, or is [removed] with host set. Each line is flushed
# as it is written, so later stages see it when it arrives. The run script holds
# this text, and TC_AWK, inside single quotes, so they contain none.
# RED_FUNCS is the function section RED_AWK and TC_AWK share.
RED_FUNCS='
function esc(s,   o, i, c) {
  o = ""
  for (i = 1; i <= length(s); i++) {
    c = substr(s, i, 1)
    if (c == "\\") o = o "\\\\"
    else if (c == "\"") o = o "\\\""
    else if (c == "\n") o = o "\\n"
    else if (c == "\t") o = o "\\t"
    else if (c == "\r") o = o "\\r"
    else if (c == "\b") o = o "\\b"
    else if (c == "\f") o = o "\\f"
    else if (c in ORD) o = o sprintf("\\u%04x", ORD[c])
    else o = o c
  }
  return o
}
function rep(s, x, y,   o, i) {
  o = ""
  while ((i = index(s, x)) > 0) { o = o substr(s, 1, i - 1) y; s = substr(s, i + length(x)) }
  return o s
}
# cred(s): text that is not a JSON string, with each credential raw and JSON-escaped.
function cred(s,   j) {
  for (j = 1; j <= NC; j++) s = rep(rep(s, CE[j], "[redacted]"), CR[j], "[redacted]")
  return s
}
function hex(x,   i, c, v) {
  v = 0
  for (i = 1; i <= 4; i++) {
    if (!(c = index("0123456789abcdef", tolower(substr(x, i, 1))))) return -1
    v = v * 16 + c - 1
  }
  return v
}
# jcred(b): b is the body of a JSON string. Each credential is matched against
# the decoded value, one character or escape per unit (JU, with JD one character
# per unit), and its units are replaced whole, so no escape is split and the
# string stays valid JSON. A string with no match keeps its original text.
function jcred(b,   d, j, n, i, c, h, k, m, l, p, o) {
  if (!index(b, "\\")) {
    for (j = 1; j <= NC; j++) b = rep(b, CR[j], "\001")
    return rep(b, "\001", "[redacted]")
  }
  if (!index(b, "\\u")) {
    d = b
    gsub(/\\\\/, "\001", d); gsub(/\\"/, "\"", d); gsub(/\\\//, "/", d); gsub(/\\n/, "\n", d)
    gsub(/\\t/, "\t", d); gsub(/\\r/, "\r", d); gsub(/\\b/, "\b", d); gsub(/\\f/, "\f", d)
    d = rep(d, "\001", "\\")
    for (j = 1; j <= NC && !index(d, CR[j]); j++) ;
    if (j > NC) return b
  }
  n = 0; JD = ""
  for (i = 1; i <= length(b); ) {
    c = substr(b, i, 1)
    if (c != "\\") { JU[++n] = c; JD = JD c; i++; continue }
    c = substr(b, i + 1, 1)
    if (c == "u") { JU[++n] = substr(b, i, 6); h = hex(substr(b, i + 2, 4)); JD = JD ((h > 0 && h < 128) ? CHR[h] : "\001"); i += 6 }
    else { JU[++n] = substr(b, i, 2); JD = JD ((c in UNESC) ? UNESC[c] : c); i += 2 }
  }
  for (j = 1; j <= NC; j++) {
    if (!index(JD, CR[j])) continue
    k = 0; m = 0; o = ""; l = length(CR[j])
    while ((p = index(JD, CR[j])) > 0) {
      for (i = 1; i < p; i++) JV[++k] = JU[++m]
      JV[++k] = "[redacted]"; m += l
      o = o substr(JD, 1, p - 1) "\002"; JD = substr(JD, p + l)
    }
    while (m < n) JV[++k] = JU[++m]
    JD = o JD; n = k
    for (i = 1; i <= n; i++) JU[i] = JV[i]
  }
  o = ""
  for (i = 1; i <= n; i++) o = o JU[i]
  return o
}
function swap(s, x, y,   a, n, i, o) {
  n = split(s, a, x); o = a[1]
  for (i = 2; i <= n; i++) o = o y a[i]
  return o
}
# lex(s): splits s into tokens TT (text), TK (kind: a bracket, colon or comma;
# s a string; b a scalar) and TW (the blanks before each); returns 0 if s cannot be JSON.
function lex(s,   q, k, o, n, i, j, c, w) {
  split("", TT); split("", TK); split("", TW); NT = 0; TAIL = ""
  if (index(s, "\001") || index(s, "\002")) return 0
  gsub(/\\\\/, "\001", s)
  gsub(/\\"/, "\002", s)
  q = split(s, PART, "\"")
  if (q % 2 == 0) return 0
  w = ""
  for (k = 1; k <= q; k++) {
    o = PART[k]
    if (k % 2 == 0) {
      TW[++NT] = w; w = ""; TK[NT] = "s"
      TT[NT] = "\"" swap(swap(o, "\001", "\\\\"), "\002", "\\\"") "\""
      continue
    }
    n = length(o)
    for (i = 1; i <= n; ) {
      c = substr(o, i, 1)
      if (c == " " || c == "\t" || c == "\r") { w = w c; i++; continue }
      TW[++NT] = w; w = ""
      if (index("{}[]:,", c)) { TK[NT] = c; TT[NT] = c; i++; continue }
      for (j = i; j <= n && index(BARE, substr(o, j, 1)); j++) ;
      if (j == i) return 0
      TK[NT] = "b"; TT[NT] = substr(o, i, j - i); i = j
      if (TT[NT] !~ SCALAR) return 0
    }
  }
  TAIL = w
  return NT > 0
}
# The parser records, for each value token, its enclosing object (VPAR) and key
# (VKEY; an array element takes its array key) and where the value ends (VEND);
# for each object its parent (OPAR), its key there (OKEY) and members
# (MEM[object, key] = value token).
function pval(par, key,   s, ok) {
  s = P
  if (TK[P] == "{") { OKEY[P] = key; ok = pobj(par) }
  else if (TK[P] == "[") ok = parr(par, key)
  else if (TK[P] == "s" || TK[P] == "b") { VPAR[P] = par; VKEY[P] = key; P++; ok = 1 }
  else ok = 0
  VEND[s] = P - 1
  return ok
}
function pobj(par,   o, k) {
  o = P; OPAR[o] = par; P++
  if (TK[P] == "}") { P++; return 1 }
  while (1) {
    if (TK[P] != "s") return 0
    k = substr(TT[P], 2, length(TT[P]) - 2); ISKEY[P] = 1; P++
    if (TK[P] != ":") return 0
    MEM[o, k] = ++P
    if (!pval(o, k)) return 0
    if (TK[P] == ",") { P++; continue }
    if (TK[P] == "}") { P++; return 1 }
    return 0
  }
}
function parr(par, key) {
  P++
  if (TK[P] == "]") { P++; return 1 }
  while (1) {
    if (!pval(par, key)) return 0
    if (TK[P] == ",") { P++; continue }
    if (TK[P] == "]") { P++; return 1 }
    return 0
  }
}
function mget(o, k) { return ((o, k) in MEM) ? TT[MEM[o, k]] : "" }
# argof(i): 1 when value token i lies in the arguments of a tool: a member of a
# tool_use object other than its type, id and name, or anything under an
# ARGK key. ATOOL is then the name of that tool.
function argof(i,   k, o) {
  k = VKEY[i]
  for (o = VPAR[i]; o; o = OPAR[o]) {
    if ((k in ARGK) || (mget(o, "type") == "\"tool_use\"" && !(k in TUMETA))) {
      ATOOL = mget(o, "name")
      if (ATOOL == "") ATOOL = mget(o, "tool_name")
      return 1
    }
    k = OKEY[o]
  }
  return 0
}
function keep(i,   k) {
  k = VKEY[i]
  if (argof(i)) return TK[i] == "s" && (k == "file_path" || (k == "command" && ATOOL == "\"Bash\""))
  if (k in KEEP) return 1
  return k == "result" && TT[i] == "\"FOREMAN_PROBE_OK\""
}
function hostpass(   i, ok) {
  for (i = 1; i <= NT; i++)
    if (TK[i] == "{" && mget(i, "type") == "\"tool_use\"" && mget(i, "id") != "") NAMEOF[mget(i, "id")] = mget(i, "name")
  ok = 0
  for (i = 1; i <= NT; i++)
    if (TK[i] == "{" && mget(i, "type") == "\"tool_result\"" && NAMEOF[mget(i, "tool_use_id")] == "\"Read\"" && mget(i, "is_error") != "true") {
      ok = 1
      if ((i, "content") in MEM) REPL[MEM[i, "content"]] = HFC
    }
  if (ok && ((1, "tool_use_result") in MEM)) REPL[MEM[1, "tool_use_result"]] = HFC
  for (i = 1; i <= NT; i++)
    if (((TK[i] == "s" && !(i in ISKEY)) || (TK[i] == "b" && argof(i))) && !keep(i)) { TT[i] = "\"[removed]\""; TK[i] = "s" }
}
function emit(   i, o, t) {
  o = ""
  for (i = 1; i <= NT; i++) {
    o = o TW[i]
    if (i in REPL) { o = o REPL[i]; i = VEND[i]; continue }
    t = TT[i]
    if (TK[i] == "s") t = "\"" jcred(substr(t, 2, length(t) - 2)) "\""
    else if (TK[i] == "b" && (t in BARECR)) t = "\"[redacted]\""
    o = o t
  }
  return o TAIL
}
'
RED_AWK=$RED_FUNCS'BEGIN {
  SCALAR = "^(true|false|null|-?(0|[1-9][0-9]*)([.][0-9]+)?([eE][-+]?[0-9]+)?)$"
  BARE = "-+.0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ"
  HFC ="\"[host file content removed]\""
  split("type subtype id name tool_name tool_use_id role model session_id uuid stop_reason file_path", a, " ")
  for (i in a) KEEP[a[i]] = 1
  split("input tool_input wire_tool_inputs", a, " ")
  for (i in a) ARGK[a[i]] = 1
  split("type id name", a, " ")
  for (i in a) TUMETA[a[i]] = 1
  for (i = 1; i < 32; i++) ORD[sprintf("%c", i)] = i
  for (i = 1; i < 128; i++) CHR[i] = sprintf("%c", i)
  UNESC["n"] = "\n"; UNESC["t"] = "\t"; UNESC["r"] = "\r"; UNESC["b"] = "\b"; UNESC["f"] = "\f"
  split(names, a, " ")
  for (i in a) WANT[a[i]] = 1
  NC = 0
  for (k in ENVIRON) {
    v = ENVIRON[k]
    if (v == "" || !(toupper(k) ~ /TOKEN|API_KEY|SECRET|PASSWORD/ || (k in WANT))) continue
    for (j = ++NC; j > 1 && length(CR[j - 1]) < length(v); j--) { CR[j] = CR[j - 1]; CE[j] = CE[j - 1] }
    CR[j] = v; CE[j] = esc(v); BARECR[v] = 1
  }
}
{
  split("", OPAR); split("", OKEY); split("", VPAR); split("", VKEY); split("", VEND); split("", ISKEY); split("", MEM); split("", REPL)
  P = 1
  if (!lex($0) || TK[1] != "{" || !pobj(0) || P != NT + 1) { print (host ? "[removed]" : cred($0)); fflush(); next }
  if (host) hostpass()
  print emit(); fflush()
}
'

# The tool-call program of the capture. It reads the arrival-stamped redacted
# stream, ISO<TAB>EPOCH<TAB>LINE per record, and prints one worker tool-call
# event of references/telemetry.md for each completed call, when its end record
# arrives: a Claude tool_use and the tool_result with the same id, or a Codex
# item.started and the item.completed with the same item id. A completion with
# no start is dropped; a start that never completes prints nothing. duration_s
# is exact integer-microsecond arithmetic; a missing clock is "unknown".
TC_AWK=$RED_FUNCS'BEGIN {
  SCALAR = "^(true|false|null|-?(0|[1-9][0-9]*)([.][0-9]+)?([eE][-+]?[0-9]+)?)$"
  BARE = "-+.0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ"
  for (i = 1; i < 32; i++) ORD[sprintf("%c", i)] = i
  HEAD = "\"kind\":\"tool-call\",\"delivery\":" q(delivery) ",\"station\":" q(station) ",\"attempt\":" q(attempt) ",\"source\":\"worker\""
}
function q(s) { return "\"" esc(s) "\"" }
function us(f) { return substr(f "000000", 1, 6) + 0 }
function dur(se, ee,   a, b, d) {
  if (se !~ /^[0-9]+[.][0-9]+$/ || ee !~ /^[0-9]+[.][0-9]+$/) return q("unknown")
  split(se, a, "."); split(ee, b, ".")
  d = (b[1] - a[1]) * 1000000 + (us(b[2]) - us(a[2]))
  if (d < 0) return q("unknown")
  return sprintf("%d.%06d", int(d / 1000000), d % 1000000)
}
function out(tool, id, si, se, tail) {
  if (tool == "") tool = q("unknown")
  print "{\"time\":" q(ISO) "," HEAD ",\"tool\":" tool ",\"id\":" id ",\"start\":" q(si) ",\"end\":" q(ISO) ",\"duration_s\":" dur(se, EP) "," tail "}"
  fflush()
}
{
  i = index($0, "\t"); if (!i) next
  ISO = substr($0, 1, i - 1); r = substr($0, i + 1)
  i = index(r, "\t"); if (!i) next
  EP = substr(r, 1, i - 1); r = substr(r, i + 1)
  split("", OPAR); split("", OKEY); split("", VPAR); split("", VKEY); split("", VEND); split("", ISKEY); split("", MEM)
  P = 1
  if (!lex(r) || TK[1] != "{" || !pobj(0) || P != NT + 1) next
  t = mget(1, "type")
  if (t == "\"item.started\"" || t == "\"item.completed\"") {
    if (!((1, "item") in MEM) || TK[o = MEM[1, "item"]] != "{" || (id = mget(o, "id")) == "") next
    if (t == "\"item.started\"") { XI[id] = ISO; XE[id] = EP; XT[id] = mget(o, "type"); next }
    if (!(id in XI)) next
    x = mget(o, "exit_code"); if (x !~ /^-?[0-9]+$/) x = q("unknown")
    out(XT[id], id, XI[id], XE[id], "\"exit\":" x)
    delete XI[id]; delete XE[id]; delete XT[id]
    next
  }
  for (i = 1; i <= NT; i++) {
    if (TK[i] != "{") continue
    t = mget(i, "type")
    if (t == "\"tool_use\"" && (id = mget(i, "id")) != "") { UI[id] = ISO; UE[id] = EP; UN[id] = mget(i, "name"); continue }
    if (t != "\"tool_result\"") continue
    id = mget(i, "tool_use_id")
    if (!(id in UI)) continue
    x = mget(i, "is_error"); if (x != "true" && x != "false") x = q("unknown")
    out(UN[id], id, UI[id], UE[id], "\"error\":" x)
    delete UI[id]; delete UE[id]; delete UN[id]
  }
}
'

# capture_block KIND HOST: prints the block that follows the lf=, cap=,
# redact_env=, events=, delivery=, station=, attempt= and result= lines of a run script.
# HOST is 1 for a run under a host grant: claude-write-probe, and claude-write
# when its argv carries a Read( entry. The harness stdout goes through the
# redactor, then the stamping loop, which writes stdout and stream, then the
# tool-call program, which appends to events. references/harnesses/shared.md
# ("is a required-capture failure") owns the capture and telemetry failure
# classes; a tool-call pipe failure counts there as a tool-call stage failure.
capture_block() {
  local red=$RED_AWK
  [ "$2" != 1 ] || red="BEGIN { host = 1 }$RED_AWK"
  cat <<'EOF'
umask 077
set +e
fw_q() { local v=${1//\\/\\\\}; v=${v//[[:cntrl:]]/ }; printf '"%s"' "${v//\"/\\\"}"; }
if grep -qF -- "\"kind\":\"worker-start\",\"delivery\":$(fw_q "$delivery"),\"station\":$(fw_q "$station"),\"attempt\":$(fw_q "$attempt")," "$events" 2>/dev/null; then
  printf 'this run script already started %s %s: write a new one with the next attempt number\n' "$station" "$attempt" >&2
  exit 70
fi
rm -f -- "$cap/stdout" "$cap/stderr" "$cap/exit" "$cap/capture-error" || exit 70
rm -f -- "$cap/stream" "$cap/telemetry-error" 2>/dev/null
EOF
  case $1 in claude-*) printf "fw_h='claude'\n" ;; *) printf "fw_h='codex'\n" ;; esac
  cat <<'EOF'
fw_m=unknown fw_e=unknown fw_g=
fw_now() {
  local e=${EPOCHREALTIME-}
  fw_c=$e
  if [ -n "$e" ]; then TZ=UTC0 printf -v fw_t '%(%Y-%m-%dT%H:%M:%S)T' "${e%[.,]*}"; fw_t=$fw_t.${e#*[.,]}Z; else fw_t=$(date -u +%Y-%m-%dT%H:%M:%SZ); fi
}
fw_line() {
  local n=
  [ -z "$(tail -c 1 -- "$events" 2>/dev/null)" ] || n=$'\n'
  printf '%s{"time":"%s","kind":"%s","delivery":%s,"station":%s,"attempt":%s,%s}\n' "$n" "$fw_t" "$1" "$(fw_q "$delivery")" "$(fw_q "$station")" "$(fw_q "$attempt")" "$2" >>"$events" || fw_g="$fw_g $1"
} 2>/dev/null
for ((fw_i = 0; fw_i < ${#argv[@]}; fw_i++)); do
  case ${argv[fw_i]} in
    --model) fw_m=${argv[fw_i + 1]-unknown} ;;
    --effort) fw_e=${argv[fw_i + 1]-unknown} ;;
    model_reasoning_effort=*) fw_e=${argv[fw_i]#*=} fw_e=${fw_e//\"/} ;;
  esac
done
fw_w="\"harness\":\"$fw_h\",\"model\":$(fw_q "$fw_m"),\"effort\":$(fw_q "$fw_e"),\"capture\":$(fw_q "$cap")"
# fw_end STATUS: record the end of the worker and exit with STATUS.
fw_end() {
  fw_now
  fw_line worker-end "$fw_w,\"process_start\":\"$fw_s\",\"process_exit\":\"$fw_t\",\"exit\":$1,\"result\":$(fw_q "$result")"
  fw_line tool-call "\"source\":\"coordinator\",\"tool\":\"worker\",\"command\":\"$fw_h\",\"start\":\"$fw_s\",\"end\":\"$fw_t\",\"duration_s\":$(fw_d "$fw_u" "$fw_c"),\"exit\":$1"
  [ -z "$fw_g" ] || printf 'telemetry failed: event-append=%s\n' "${fw_g# }" >>"$cap/telemetry-error"
  exit "$1"
}
# fw_d FROM TO: the seconds between two EPOCHREALTIME values.
fw_d() {
  local d
  case $1$2 in *[!0-9.,]*) d=-1 ;; ?*) d=$((${2//[.,]/} - ${1//[.,]/})) ;; *) d=-1 ;; esac
  if [ "$d" -ge 0 ]; then printf '%d.%06d' $((d / 1000000)) $((d % 1000000)); else printf '"unknown"'; fi
}
EOF
  printf "red='%s'\n" "$red"
  printf "tc='%s'\n" "$TC_AWK"
  cat <<'EOF'
fw_now
fw_s=$fw_t fw_u=$fw_c
fw_line worker-start "$fw_w,\"process_start\":\"$fw_s\",\"brief\":$(fw_q "$lf")"
{ { rc=0; "${argv[@]}" <"$lf" 2>&1 1>&3 3>&- || rc=$?; printf '%s\n' "$rc" >"$cap/exit" || exit 71; } | awk -v names="$redact_env" "$red" >"$cap/stderr"; s=("${PIPESTATUS[@]}"); [ "${s[0]}" = 0 ] && [ "${s[1]}" = 0 ] || exit 72; } 3>&1 | awk -v names="$redact_env" "$red" | {
  trap '' PIPE; export TZ=UTC0 LC_ALL=C; t=0 o=0
  exec 4>"$cap/stream" || { exec 4>/dev/null; t=1; }
  exec 5>"$cap/stdout" || exit 1
  while :; do
    if IFS= read -r l; then n=$'\n'; elif [ -n "$l" ]; then n=; else break; fi
    e=${EPOCHREALTIME-}
    if [ -n "$e" ]; then printf -v iso '%(%Y-%m-%dT%H:%M:%S)T' "${e%.*}"; iso=$iso.${e#*.}Z; else iso=unknown e=unknown; fi
    printf '%s%s' "$l" "$n" >&5 || exit 1
    [ "$t" = 1 ] || printf '%s\t%s\t%s\n' "$iso" "$e" "$l" >&4 || t=1
    [ "$o" = 1 ] || printf '%s\t%s\t%s\n' "$iso" "$e" "$l" || o=1
    [ -n "$n" ] || break
  done
  [ "$t$o" = 00 ] || printf 'telemetry failed: stream=%s tool-call-pipe=%s\n' "$t" "$o" >"$cap/telemetry-error" || :
} | awk -v delivery="$delivery" -v station="$station" -v attempt="$attempt" "$tc" >>"$events"
p=("${PIPESTATUS[@]}")
if [ "${p[0]}" = 0 ] && [ "${p[1]}" = 0 ] && [ "${p[2]}" = 0 ] && read -r rc <"$cap/exit"; then
  [ "${p[3]}" = 0 ] || printf 'telemetry failed: tool-call-stage=%s\n' "${p[3]}" >>"$cap/telemetry-error" || :
  fw_end "$rc"
fi
printf 'capture failed: harness-side=%s stdout-redactor=%s stdout-writer=%s\n' "${p[0]}" "${p[1]}" "${p[2]}" >"$cap/capture-error"
fw_end 70
EOF
}

# host_of KIND WORD...: prints 1 when a KIND run with this argv is under a host grant, else 0.
host_of() {
  local k=$1 w
  shift
  case $k in
    claude-write-probe) echo 1; return ;;
    claude-write) for w in "$@"; do case $w in 'Read('*) echo 1; return ;; esac; done ;;
  esac
  echo 0
}

# ---- check: validate a run script without running it ----

v() { printf 'launch.sh: check: %s: %s\n' "$CK" "$*" >&2; VIOL=$((VIOL + 1)); }
pos_bad() { PB_F+=("$1"); PB_W+=("$2"); }

# list_items FLAG START END: accept or reject the words W[START..END-1] of a
# Claude list-taking flag for KIND.
list_items() {
  local f=$1 s=$2 e=$3 j k item phase=base
  local -a exp=()
  if [ "$s" -eq "$e" ]; then v "missing value for $f"; return; fi
  case $f in
    --add-dir | --mcp-config | --tools)
      for ((j = s; j < e; j++)); do
        item=${W[j]}
        if [ "$j" -gt "$s" ]; then pos_bad "$f" "$item"; continue; fi
        case $f in
          --mcp-config) [ "$item" = "$MCP" ] || pos_bad "$f" "$item" ;;
          --tools) [ "$KIND" = claude-read ] && [ "$item" = Read,Bash ] || pos_bad "$f" "$item" ;;
        esac
      done
      return ;;
    --disallowedTools)
      if [ "$KIND" = claude-read ]; then exp=("${CLAUDE_READ_DENY[@]}"); else exp=("${CLAUDE_WRITE_DENY[@]}"); fi ;;
    --allowedTools)
      if [ "$KIND" = claude-read ]; then exp=("${CLAUDE_READ_ALLOW[@]}"); else exp=("${CLAUDE_WRITE_ALLOW[@]}"); fi ;;
  esac
  for ((j = s; j < e; j++)); do
    item=${W[j]} k=$((j - s))
    if [ "$k" -lt "${#exp[@]}" ]; then
      [ "$item" = "${exp[k]}" ] || pos_bad "$f" "$item"
    elif [ "$f" = --disallowedTools ]; then
      pos_bad "$f" "$item"
    elif [[ $item =~ $WRAP_RE ]]; then
      v "$f entry starts with a denied wrapper: $item"
    elif [ "$phase" != read ] && [[ $item =~ $ALLOW_RE ]]; then
      phase=bash
    elif [ "$KIND" != claude-read ] && [[ $item =~ $READ_RE ]] && safe_path "${BASH_REMATCH[1]}"; then
      phase=read
    else
      pos_bad "$f" "$item"
    fi
  done
  for ((k = e - s; k < ${#exp[@]}; k++)); do v "missing recipe entry in $f: ${exp[k]}"; done
}

walk_claude() {
  local i=1 n=${#W[@]} w f s val want
  [ "${W[0]}" = claude ] || v "first word is not claude: ${W[0]}"
  CTX[0]=cmd
  while [ "$i" -lt "$n" ]; do
    w=${W[i]}
    case $w in -p | --verbose | --disable-slash-commands | --strict-mcp-config | --permission-mode | --output-format | --model | --effort | --permission-prompts | --allowedTools | --disallowedTools | --mcp-config | --tools)
      case $SEEN in *" $w "*) v "duplicate flag: $w" ;; esac
      SEEN="$SEEN$w " ;;
    esac
    case $w in
      -p | --verbose | --disable-slash-commands | --strict-mcp-config)
        CTX[i]=flag
        [ "$w" != -p ] || SAW_P=1
        i=$((i + 1)) ;;
      --permission-mode | --output-format | --model | --effort | --permission-prompts)
        CTX[i]=flag
        val=${W[i + 1]-}
        case $val in '' | -*) v "missing value for $w"; i=$((i + 1)); continue ;; esac
        CTX[i + 1]=$w
        want=
        case $w in
          --permission-mode) want=acceptEdits; [ "$KIND" != claude-read ] || want=manual ;;
          --output-format) want=stream-json ;;
          --permission-prompts) want=none ;;
        esac
        [ -z "$want" ] || [ "$val" = "$want" ] || v "$w must be $want for $KIND: $val"
        i=$((i + 2)) ;;
      --add-dir | --allowedTools | --disallowedTools | --mcp-config | --tools)
        CTX[i]=flag f=$w
        i=$((i + 1)) s=$i
        while [ "$i" -lt "$n" ]; do
          case $CLAUDE_FLAGS in *" ${W[i]} "*) break ;; esac
          CTX[i]=$f
          i=$((i + 1))
        done
        list_items "$f" "$s" "$i" ;;
      *)
        CTX[i]=unknown
        v "unknown argument: $w"
        i=$((i + 1)) ;;
    esac
  done
  for f in --permission-mode --output-format --verbose --disable-slash-commands --strict-mcp-config --mcp-config --permission-prompts --allowedTools --disallowedTools; do
    case $SEEN in *" $f "*) ;; *) v "missing flag: $f" ;; esac
  done
  [ "$KIND" != claude-read ] || case $SEEN in *" --tools "*) ;; *) v "missing flag: --tools" ;; esac
}

walk_codex() {
  local i=1 n=${#W[@]} w val policy= rk= excl= cdir= olm= tdir= tpre= ppath= pseen= rdir rres rroot why
  [ "$KIND" = codex-write ] || rk=1
  if [ -n "$rk" ]; then
    # The run script does not name the worktree; check is given it.
    [ -n "$CWT" ] || die "check: --worktree is required for $KIND"
    # The read recipe runs under env, so TMPDIR is a checked argv word.
    [ "${W[0]}" = env ] || v "first word is not env: ${W[0]}"
    CTX[0]=cmd
    case ${W[1]-} in TMPDIR=/*) CTX[1]=env tdir=${W[1]#TMPDIR=} ;; *) v "missing TMPDIR=ABSOLUTE_PATH after env: ${W[1]-}" ;; esac
    case ${W[2]-} in
      TMPPREFIX=/*) CTX[2]=env tpre=${W[2]#TMPPREFIX=} i=3 ;;
      *) v "missing TMPPREFIX=RESULT_DIR/work/tmp/zsh after TMPDIR: ${W[2]-}"; i=2 ;;
    esac
    [ "${W[i]-}" = codex ] || v "word after the env words is not codex: ${W[i]-}"
    CTX[i]=cmd i=$((i + 1))
  else
    [ "${W[0]}" = codex ] || v "first word is not codex: ${W[0]}"
    CTX[0]=cmd
  fi
  if [ "${W[i]-}" = exec ]; then CTX[i]=cmd i=$((i + 1)); else v "missing subcommand: exec"; fi
  while [ "$i" -lt "$n" ]; do
    w=${W[i]}
    case $w in
      --json | --skip-git-repo-check)
        CTX[i]=flag
        case $SEEN in *" $w "*) v "duplicate flag: $w" ;; esac
        SEEN="$SEEN$w "
        [ "$w" = --json ] || [ -n "$rk" ] || v "flag not in the $KIND recipe: $w"
        i=$((i + 1)) ;;
      -C | -s | -c | --model | --add-dir | --output-last-message)
        CTX[i]=flag
        case $w in -c | --add-dir) ;; *) case $SEEN in *" $w "*) v "duplicate flag: $w" ;; esac ;; esac
        SEEN="$SEEN$w "
        val=${W[i + 1]-}
        case $val in '' | -*) v "missing value for $w"; i=$((i + 1)); continue ;; esac
        CTX[i + 1]=$w
        case $w in
          -s) [ "$val" = workspace-write ] || v "-s must be workspace-write for $KIND: $val" ;;
          -c)
            if [ "$val" = 'approval_policy="never"' ]; then policy=1
            elif [ -n "$rk" ] && [ "$val" = sandbox_workspace_write.exclude_slash_tmp=true ]; then excl=1
            elif [ -n "$rk" ] && [[ $val =~ $PATHPOL_RE ]]; then pseen=1 ppath=${BASH_REMATCH[1]}
            elif ! [[ $val =~ $EFFORT_RE ]]; then v "-c value not allowed: $val"; fi ;;
          -C | --output-last-message)
            case $val in /*) ;; *) v "$w must be an absolute path: $val" ;; esac
            if [ "$w" = -C ]; then cdir=$val; else olm=$val; fi
            [ "$w" != -C ] || [ "$val" = "$CDT" ] || v "-C differs from the cd target: $val" ;;
          --add-dir) [ -z "$rk" ] || v "flag not in the $KIND recipe: $w" ;;
        esac
        i=$((i + 2)) ;;
      -)
        if [ "$i" -eq $((n - 1)) ]; then CTX[i]=stdin; else CTX[i]=unknown; v "unknown argument: $w"; fi
        i=$((i + 1)) ;;
      *)
        CTX[i]=unknown
        v "unknown argument: $w"
        i=$((i + 1)) ;;
    esac
  done
  OLM=$olm
  for w in -C -s --json --output-last-message; do
    case $SEEN in *" $w "*) ;; *) v "missing flag: $w" ;; esac
  done
  [ -n "$policy" ] || v 'missing flag: -c approval_policy="never"'
  [ -n "$rk" ] || return 0
  case $SEEN in *" --skip-git-repo-check "*) ;; *) v "missing flag: --skip-git-repo-check" ;; esac
  [ -n "$excl" ] || v "missing flag: -c sandbox_workspace_write.exclude_slash_tmp=true"
  [ -n "$pseen" ] || v 'missing flag: -c shell_environment_policy.set.PATH="RESULT_DIR/bin:PATH"'
  [ -n "$olm" ] || return 0
  rdir=$(dirname -- "$olm")
  [ ! -L "$olm" ] || v "--output-last-message is a symlink: $olm"
  if rres=$(realpath -m -- "$olm") && rroot=$(realpath -m -- "$rdir/work"); then
    case $rres/ in "${rroot%/}"/*) v "--output-last-message resolves into the writable root: $olm" ;; esac
  else
    v "--output-last-message does not resolve: $olm"
  fi
  [ -z "$cdir" ] || [ "$cdir" = "$rdir/work" ] || v "-C must be $rdir/work for $KIND: $cdir"
  [ -z "$cdir" ] || { [ -d "$cdir" ] && ! [ -L "$cdir" ] && [ -O "$cdir" ] && [ "$(mode_of "$cdir")" = drwx------ ]; } \
    || v "-C is not an owner-only directory: $cdir"
  [ -z "$tdir" ] || [ "$tdir" = "$rdir/work/tmp" ] || v "TMPDIR must be $rdir/work/tmp for $KIND: $tdir"
  [ -z "$tdir" ] || { [ -d "$tdir" ] && ! [ -L "$tdir" ] && [ -O "$tdir" ] && [ "$(mode_of "$tdir")" = drwx------ ]; } \
    || v "TMPDIR is not an owner-only directory: $tdir"
  [ -z "$tpre" ] || [ "$tpre" = "$rdir/work/tmp/zsh" ] || v "TMPPREFIX must be $rdir/work/tmp/zsh for $KIND: $tpre"
  [ -z "$pseen" ] || case $ppath in "$rdir/bin:"*) ;; *) v "shell_environment_policy.set.PATH must start with $rdir/bin: for $KIND: $ppath" ;; esac
  [ -z "$pseen" ] || { [ -d "$rdir/bin" ] && ! [ -L "$rdir/bin" ] && [ -O "$rdir/bin" ] && [ "$(mode_of "$rdir/bin")" = drwx------ ]; } \
    || v "$rdir/bin is not an owner-only directory"
  why=$(root_bad "$rdir" "$CWT")
  [ -z "$why" ] || v "$why"
}

# capture_lines FIRST TEXT: TEXT, which starts at line FIRST of the run script,
# must equal capture_block KIND HOST; reports the first line that differs.
capture_lines() {
  local e r=$2 k=$1
  e=$(capture_block "$KIND" "$(host_of "$KIND" ${W[@]+"${W[@]}"})"; printf x)
  e=${e%x}
  [ "$r" != "$e" ] || return 0
  while [ -n "$r" ] && [ -n "$e" ] && [ "${r%%$'\n'*}" = "${e%%$'\n'*}" ]; do r=${r#*$'\n'} e=${e#*$'\n'} k=$((k + 1)); done
  case $r in
    "$EXEC0"*) v "exec line in a $KIND run script, which captures its run (line $k)" ;;
    *) v "capture block differs from the $KIND block (line $k)" ;;
  esac
  return 1
}

# check_file RUN_SCRIPT: report each violation; VIOL holds the count.
check_file() {
  local line ln=0 state=1 ok j n word lines blk= rest= re
  CK=$1 VIOL=0 KIND= CDT= STDIN= SAW_P= SEEN=' ' CAP= RENV= OLM=
  W=() CTX=() PB_F=() PB_W=() EVV=()
  # Grammar: the eight-part form, every line newline-terminated, nothing else.
  # Every kind ends with its lf=, cap=, redact_env=, events=, delivery=,
  # station=, attempt= and result= lines and capture_block KIND HOST.
  if [ -s "$CK" ] && [ -n "$(tail -c 1 "$CK")" ]; then
    lines=$(wc -l <"$CK")
    v "not a launch-builder run script (line $((lines + 1)))"
    return
  fi
  while IFS= read -r line; do
    ln=$((ln + 1)) ok=
    case $line in
      *$'\r'*) ;;
      *)
        case $state in
          1) [ "$line" = '#!/usr/bin/env bash' ] && state=2 ok=1 ;;
          2) if [[ $line =~ $HEAD_RE ]]; then KIND=${BASH_REMATCH[1]} state=3 ok=1; fi ;;
          3) [ "$line" = 'set -eu' ] && state=4 ok=1 ;;
          4) [ "$line" = 'argv=(' ] && state=5 ok=1 ;;
          5 | 6)
            if [ "$state" = 6 ] && [ "$line" = ')' ]; then
              state=7 ok=1
            else
              case $line in
                "'"*"'")
                  word=${line:1:${#line}-2}
                  case $word in *"'"*) ;; *) W+=("$word") && state=6 ok=1 ;; esac ;;
              esac
            fi ;;
          7) if [[ $line =~ $CD_RE ]]; then CDT=${BASH_REMATCH[1]} state=8 ok=1; fi ;;
          8)
            case $line in "$EXEC0"*) v "exec line in a $KIND run script, which captures its run (line $ln)"; return ;; esac
            if [[ $line =~ $LF_RE ]]; then STDIN=${BASH_REMATCH[1]} state=20 ok=1; fi ;;
          20) if [[ $line =~ $CAP_RE ]]; then CAP=${BASH_REMATCH[1]} state=21 ok=1; fi ;;
          21) if [[ $line =~ $RENV_RE ]]; then RENV=${BASH_REMATCH[1]} state=23 ok=1; fi ;;
          23 | 24 | 25 | 26 | 27)
            word=${EV_LINES[state - 23]} re="^${EV_LINES[state - 23]}='([^']*)'\$"
            [[ $line =~ $re ]] || { v "missing $word= line in a $KIND run script (line $ln)"; return; }
            EVV+=("${BASH_REMATCH[1]}") state=$((state + 1)) ok=1
            [ "$state" != 28 ] || state=22 blk=$((ln + 1)) ;;
          22) rest=$rest$line$'\n' ok=1 ;;
        esac ;;
    esac
    [ -n "$ok" ] || { v "not a launch-builder run script (line $ln)"; return; }
  done <"$CK"
  case $state in
    22) capture_lines "$blk" "$rest" || return ;;
    *) v "not a launch-builder run script (line $((ln + 1)))"; return ;;
  esac
  n=${#W[@]}
  case $KIND in claude-*) FAM=claude; walk_claude ;; *) FAM=codex; walk_codex ;; esac
  # The capture directory, the credential names, and the tool-call event lines.
  if [[ $RENV =~ $NAMES_RE ]]; then :; else v "redact_env is not a list of environment variable names: $RENV"; fi
  if [ "$FAM" = claude ]; then word=$(cap_bad "$CAP" "$CDT" '' "$STDIN" "$CK")
  else word=$(cap_bad "$CAP" "$CWT" "$OLM" "$STDIN" "$CK"); fi
  [ -z "$word" ] || v "cap $word"
  [ -d "$CAP" ] || v "cap is not an owner-only directory: $CAP"
  case ${EVV[0]} in /*/events.jsonl) ;; *) v "events is not an absolute path ending in /events.jsonl: ${EVV[0]}" ;; esac
  [[ ${EVV[1]} =~ $DELIV_RE ]] || v "delivery is not OWNER/REPO#N: ${EVV[1]}"
  [ -n "${EVV[2]}" ] || v "station is empty"
  [ -n "${EVV[3]}" ] || v "attempt is empty"
  case ${EVV[4]} in unknown | /*) ;; *) v "result is not an absolute path or unknown: ${EVV[4]}" ;; esac
  [ "$FAM" = claude ] || [ "${EVV[4]}" = "$OLM" ] || v "result is not the --output-last-message file: ${EVV[4]}"
  for ((j = 0; j < n; j++)); do case ${W[j]} in 'Read('*) [ "${CTX[j]-}" = --allowedTools ] || v "Read( entry outside --allowedTools: ${W[j]}" ;; esac; done # bite:read-outside
  for ((j = 0; j < n; j++)); do [ "${CTX[j]-}" != --add-dir ] || is_abs_dir "${W[j]}" || v "--add-dir is not an existing directory: ${W[j]}"; done # bite:add-dir
  for ((j = 0; j < ${#PB_W[@]}; j++)); do v "positional argument after list-taking flag ${PB_F[j]}: ${PB_W[j]}"; done # bite:positional
  case $STDIN in /*) [ -f "$STDIN" ] || v "prompt not attached on stdin: not a regular file: $STDIN" ;; *) v "prompt not attached on stdin${STDIN:+: not an absolute path: $STDIN}" ;; esac # bite:stdin
  [ "$FAM" != codex ] || [ "${W[n - 1]}" = - ] || v "prompt not attached on stdin: the argv does not end in -" # bite:stdin
  [ "$FAM" != claude ] || [ "$SAW_P" = 1 ] || v "prompt not attached on stdin: no -p" # bite:stdin
}

# ---- subcommands ----

render() { # KIND START_DIR LAUNCH_FILE WORD...; also reads CAP, RENV, EVENTS, DELIVERY, STATION, ATTEMPT and RESULT
  local k=$1 w=$2 l=$3
  shift 3
  printf '#!/usr/bin/env bash\n# Foreman launch (%s). Written by scripts/launch.sh; verify with scripts/launch.sh check.\nset -eu\nargv=(\n' "$k"
  printf "'%s'\n" "$@"
  printf ")\ncd -- '%s'\nlf='%s'\ncap='%s'\nredact_env='%s'\n" "$w" "$l" "$CAP" "$RENV"
  printf "events='%s'\ndelivery='%s'\nstation='%s'\nattempt='%s'\nresult='%s'\n" "$EVENTS" "$DELIVERY" "$STATION" "$ATTEMPT" "$RESULT"
  capture_block "$k" "$(host_of "$k" "$@")"
}

cmd_write() {
  local kind= wt= lf= out= model= effort= hs= result= cap= events= delivery= station= attempt= a val dir tmp d cdir rdir rres rroot tdir= bdir py why
  local -a adds=() allows=() renvs=() A=()
  while [ $# -gt 0 ]; do
    a=$1
    case $a in
      --kind | --worktree | --launch-file | --out | --model | --effort | --add-dir | --allow | --host-source | --result \
        | --capture | --redact-env | --events | --delivery | --station | --attempt) ;;
      *) die "write: unknown argument: $a" ;;
    esac
    [ $# -ge 2 ] || die "write: $a needs a value"
    val=$2
    shift 2
    need_plain "$a" "$val"
    case $a in
      --add-dir) need_abs "$a" "$val"; adds+=("$val"); continue ;;
      --allow) allows+=("$val"); continue ;;
      --redact-env)
        [[ $val =~ $NAME_RE ]] || die "--redact-env must be an environment variable name: $val"
        renvs+=("$val"); continue ;;
    esac
    case " $SEEN_W " in *" $a "*) die "write: $a given twice" ;; esac
    SEEN_W="$SEEN_W $a"
    case $a in
      --kind) kind=$val ;;
      --worktree) need_abs "$a" "$val"; wt=$val ;;
      --launch-file) need_abs "$a" "$val"; lf=$val ;;
      --out) need_abs "$a" "$val"; out=$val ;;
      --model) model=$val ;;
      --effort) effort=$val ;;
      --host-source) need_abs "$a" "$val"; hs=$val ;;
      --result) need_abs "$a" "$val"; result=$val ;;
      --capture) need_abs "$a" "$val"; cap=$val ;;
      --events)
        need_abs "$a" "$val"
        case $val in */events.jsonl) ;; *) die "--events must be an absolute path ending in /events.jsonl: $val" ;; esac
        events=$val ;;
      --delivery) [[ $val =~ $DELIV_RE ]] || die "--delivery must have the form OWNER/REPO#N: $val"; delivery=$val ;;
      --station) station=$val ;;
      --attempt) attempt=$val ;;
    esac
  done
  [ -n "$kind" ] || die "write: --kind is required"
  case $KINDS in *" $kind "*) ;; *) die "write: unknown --kind: $kind" ;; esac
  [ -n "$wt" ] || die "write: --worktree is required"
  [ -n "$lf" ] || die "write: --launch-file is required"
  [ -n "$out" ] || die "write: --out is required"
  [ -d "$wt" ] || die "--worktree is not a directory: $wt"
  [ -f "$lf" ] || die "--launch-file is not a regular file: $lf"
  dir=$(dirname -- "$out")
  [ -d "$dir" ] || die "--out directory does not exist: $dir"
  if [ -L "$out" ] || { [ -e "$out" ] && ! [ -f "$out" ]; }; then die "--out is not a regular file path: $out"; fi
  case $model in -*) die "--model cannot start with -: $model" ;; esac
  case $effort in -* | *'"'*) die "--effort cannot start with - or hold a double quote: $effort" ;; esac
  for a in ${allows[@]+"${allows[@]}"}; do
    [[ $a =~ $ALLOW_RE ]] || die "--allow must have the form Bash(...): $a"
    ! [[ $a =~ $WRAP_RE ]] || die "--allow starts with a denied wrapper: $a"
    case $kind in claude-write*) ! [[ $a =~ $FLOCK_RE ]] || die "--allow starts with a denied wrapper: $a" ;; esac
  done
  case $kind in
    claude-write*) [ -n "$hs" ] || die "--host-source is required for $kind" ;;
    *) [ -z "$hs" ] || die "--host-source is only for claude-write kinds, not $kind" ;;
  esac
  case $kind in
    codex-*)
      [ -n "$result" ] || die "--result is required for $kind"
      [ "${#allows[@]}" -eq 0 ] || die "--allow is not accepted for $kind" ;;
  esac
  [ -n "$cap" ] || die "--capture is required for $kind"
  for a in events delivery station attempt; do
    [ -n "${!a}" ] || die "--$a is required for $kind"
  done
  case $EV_STAGES in *" $station "*) ;; *) die "--station is not a stage name: $station" ;; esac
  [[ $attempt =~ $EV_ATT_RE ]] && [ "$attempt" != — ] || die "--attempt is not an Attempt cell: $attempt"
  ! ev_used "$events" worker-start "$station" "$attempt" || die "$station $attempt already launched a worker: use the next number"
  # The capture directory is checked before anything is created and again once it exists.
  why=$(cap_bad "$cap" "$wt" "$result" "$lf" "$out")
  [ -z "$why" ] || die "--capture $why"
  cdir=$wt
  case $kind in
    codex-read*)
      # workspace-write makes every --add-dir writable. work/ beneath the result directory is
      # the one writable root; the header names the owner of the result rule.
      [ "${#adds[@]}" -eq 0 ] || die "--add-dir is not accepted for $kind"
      rdir=$(dirname -- "$result")
      [ -d "$rdir" ] || die "--result directory does not exist: $rdir"
      why=$(root_bad "$rdir" "$wt")
      [ -z "$why" ] || die "--result is refused for $kind: $why"
      if [ -L "$result" ]; then die "--result is a symlink: $result"; fi
      rres=$(realpath -m -- "$result") && rroot=$(realpath -m -- "$rdir/work") || die "--result does not resolve: $result"
      case $rres/ in "${rroot%/}"/*) die "--result resolves into the writable root: $result" ;; esac
      case $PATH in *[\'\"\\]* | *[[:cntrl:]]*) die "PATH holds a single quote, double quote, backslash or control character: cannot build $kind" ;; esac
      cdir=$rdir/work tdir=$rdir/work/tmp bdir=$rdir/bin
      for d in "$cdir" "$tdir" "$bdir"; do
        if [ -L "$d" ] || { [ -e "$d" ] && ! [ -d "$d" ]; }; then die "not a directory: $d"; fi
        [ -d "$d" ] || (umask 077 && mkdir -- "$d") || die "cannot create $d"
        [ -O "$d" ] && [ "$(mode_of "$d")" = drwx------ ] || die "not an owner-only directory: $d"
      done
      [ ! -e "$bdir/python" ] || [ -L "$bdir/python" ] || die "not a symlink: $bdir/python"
      py=$(command -v python3) || py=
      case $py in /*) ln -sfn -- "$py" "$bdir/python" || die "cannot link $bdir/python" ;; *) rm -f -- "$bdir/python" ;; esac ;;
  esac
  [ -e "$cap" ] || [ -L "$cap" ] || (umask 077 && mkdir -- "$cap") || die "cannot create $cap"
  why=$(cap_bad "$cap" "$wt" "$result" "$lf" "$out")
  [ -z "$why" ] || die "--capture $why"
  CAP=$cap RENV=${renvs[*]+"${renvs[*]}"} EVENTS=$events DELIVERY=$delivery STATION=$station ATTEMPT=$attempt RESULT=${result:-unknown}

  GRANT_READS=()
  case $kind in claude-write*) grant "$hs" "$wt" ;; esac

  case $kind in
    claude-*)
      A=(claude -p --permission-mode)
      if [ "$kind" = claude-read ]; then A+=(manual); else A+=(acceptEdits); fi
      A+=(--output-format stream-json --verbose)
      [ -z "$model" ] || A+=(--model "$model")
      [ -z "$effort" ] || A+=(--effort "$effort")
      A+=(--disable-slash-commands --strict-mcp-config --mcp-config "$MCP")
      for d in ${adds[@]+"${adds[@]}"}; do A+=(--add-dir "$d"); done
      A+=(--permission-prompts none)
      if [ "$kind" = claude-read ]; then
        A+=(--tools Read,Bash --allowedTools "${CLAUDE_READ_ALLOW[@]}" ${allows[@]+"${allows[@]}"})
        A+=(--disallowedTools "${CLAUDE_READ_DENY[@]}")
      else
        A+=(--allowedTools "${CLAUDE_WRITE_ALLOW[@]}" ${allows[@]+"${allows[@]}"} ${GRANT_READS[@]+"${GRANT_READS[@]}"})
        A+=(--disallowedTools "${CLAUDE_WRITE_DENY[@]}")
      fi ;;
    codex-*)
      A=(codex exec -C "$cdir" -s workspace-write)
      [ "$kind" = codex-write ] || A=(env "TMPDIR=$tdir" "TMPPREFIX=$tdir/zsh" "${A[@]}" --skip-git-repo-check -c sandbox_workspace_write.exclude_slash_tmp=true \
        -c "shell_environment_policy.set.PATH=\"$bdir:$PATH\"")
      A+=(-c 'approval_policy="never"')
      [ -z "$model" ] || A+=(--model "$model")
      [ -z "$effort" ] || A+=(-c "model_reasoning_effort=\"$effort\"")
      for d in ${adds[@]+"${adds[@]}"}; do A+=(--add-dir "$d"); done
      A+=(--json --output-last-message "$result" -) ;;
  esac

  tmp=$(umask 077 && mktemp "$dir/.launch.XXXXXX") || die "cannot create a temp file in $dir"
  if ! render "$kind" "$cdir" "$lf" "${A[@]}" >"$tmp" || ! chmod 700 "$tmp"; then
    rm -f -- "$tmp"
    die "cannot write $tmp"
  fi
  CWT=$wt
  check_file "$tmp"
  if [ "$VIOL" -ne 0 ]; then
    rm -f -- "$tmp"
    printf 'launch.sh: write: no run script written: %s\n' "$out" >&2
    exit 1
  fi
  if [ -L "$out" ] || { [ -e "$out" ] && ! [ -f "$out" ]; }; then
    rm -f -- "$tmp"
    die "--out is not a regular file path: $out"
  fi
  mv -f -- "$tmp" "$out"
  if ! [ -f "$out" ] || [ -L "$out" ] || [ -e "$tmp" ] || [ "$(mode_of "$out")" != -rwx------ ]; then
    rm -f -- "$tmp" "$out/${tmp##*/}"
    printf 'launch.sh: write: publish failed: %s\n' "$out" >&2
    exit 1
  fi
  case $kind in claude-write*) printf '%s\n' "$GRANT_LINE" ;; esac
  exit 0
}

cmd_check() {
  local rs=
  while [ $# -gt 0 ]; do
    case $1 in
      --worktree)
        [ $# -ge 2 ] || die "check: --worktree needs a value"
        [ -z "$CWT" ] || die "check: --worktree given twice"
        need_abs --worktree "$2"
        [ -d "$2" ] || die "--worktree is not a directory: $2"
        CWT=$2
        shift 2 ;;
      *)
        [ -z "$rs" ] || die "usage: launch.sh check RUN_SCRIPT [--worktree DIR]"
        rs=$1
        shift ;;
    esac
  done
  [ -n "$rs" ] || die "usage: launch.sh check RUN_SCRIPT [--worktree DIR]"
  need_abs RUN_SCRIPT "$rs"
  [ -f "$rs" ] && [ -r "$rs" ] || die "check: cannot read run script: $rs"
  check_file "$rs"
  [ "$VIOL" -eq 0 ] || exit 1
  exit 0
}

# ---- pack: the pack check; references/pack.md ("Pack check:") owns the rule ----

PK_LEAD_RE='^[[:space:]]*(([-*+]|[0-9]+[.)]|>)[[:space:]]*)*`([^`[:space:]]+)`'
PK_INLINE_RE='(^|[[:space:](`])([A-Za-z0-9_.~/+-]*[A-Za-z][A-Za-z0-9_.~/+-]*):([0-9]+(-[0-9]+)?)([^:A-Za-z0-9]|$)'
PK_HINT_RE='^(.+):[0-9]+(-[0-9]+)?$'
PK_BLANK_RE='^[[:space:]]*$'
PK_COMPACT_RE='^(Criterion|Rule|Check|Named file):'
PK_RULE_RE='^Rule:[[:space:]]*`?([^`[:space:]]+)'
PK_NAMED_RE='^Named file:[[:space:]]*`([^`[:space:]]+)`'
PK_CITES=() PK_NAMED=()

# pk_file CITATION WORKTREE: the cited file without a :LINE or :LINE-RANGE hint,
# a leading ./, or a leading WORKTREE/.
pk_file() {
  local p=$1
  [[ $p =~ $PK_HINT_RE ]] && p=${BASH_REMATCH[1]}
  p=${p#./}
  case $p in "$2"/*) p=${p#"$2"/} ;; esac
  printf '%s\n' "$p"
}

# pk_path TOKEN: TOKEN is a path: it holds a / or a ., or ends in a :LINE or :LINE-RANGE hint.
pk_path() { [[ $1 == */* || $1 == *.* || $1 =~ $PK_HINT_RE ]]; }

# pk_cite LINE: add what one ## Rules that apply line cites to PK_CITES: the backticked
# path that opens it, after any list or blockquote markers, or else each path:line hint on it
# whose path holds a letter and whose hint is followed by no :, letter, or digit.
pk_cite() {
  local rest=$1 t
  if [[ $rest =~ $PK_LEAD_RE ]]; then
    t=${BASH_REMATCH[3]}
    pk_path "$t" && { PK_CITES+=("$t"); return; }
  fi
  while [[ $rest =~ $PK_INLINE_RE ]]; do
    PK_CITES+=("${BASH_REMATCH[2]}:${BASH_REMATCH[3]}")
    rest=${rest#*"${BASH_REMATCH[0]}"}
  done
}

cmd_pack() {
  local pk= wt= line c f n i b e where entry r=-1 nf=-1 bad=0
  local -a L=() seen=()
  while [ $# -gt 0 ]; do
    case $1 in
      --worktree)
        [ $# -ge 2 ] || die "pack: --worktree needs a value"
        need_abs --worktree "$2"
        [ -d "$2" ] || die "--worktree is not a directory: $2"
        wt=${2%/}
        shift 2 ;;
      *)
        [ -z "$pk" ] || die "usage: launch.sh pack PACK --worktree DIR"
        pk=$1
        shift ;;
    esac
  done
  [ -n "$pk" ] && [ -n "$wt" ] || die "usage: launch.sh pack PACK --worktree DIR"
  need_abs PACK "$pk"
  [ -f "$pk" ] && [ -r "$pk" ] || die "pack: cannot read pack: $pk"
  while IFS= read -r line || [ -n "$line" ]; do L+=("$line"); done <"$pk"
  e=$((${#L[@]} - 1))
  while [ "$e" -ge 0 ] && [[ ${L[e]} =~ $PK_BLANK_RE ]]; do e=$((e - 1)); done
  if [ "$e" -ge 0 ] && [[ ${L[e]} =~ $PK_COMPACT_RE ]]; then
    # Compact: only the closing run of Criterion:, Rule:, Check:, Named file:, and blank lines.
    b=$e
    while [ "$b" -gt 0 ] && [[ ${L[b-1]} =~ $PK_COMPACT_RE || ${L[b-1]} =~ $PK_BLANK_RE ]]; do b=$((b - 1)); done
    for ((i = b; i <= e; i++)); do
      if [[ ${L[i]} =~ $PK_RULE_RE ]]; then
        PK_CITES+=("${BASH_REMATCH[1]}")
      elif [[ ${L[i]} =~ $PK_NAMED_RE ]]; then
        PK_NAMED+=("$(pk_file "${BASH_REMATCH[1]}" "$wt")")
      fi
    done
    where='on a Rule: line, but no Named file: line names it; add a Named file: line'
  else
    # Full: the last ## Rules that apply and ## Named files headings. The candidate and the
    # open findings come before them, so nothing they carry, fenced or not, is read here.
    for i in "${!L[@]}"; do
      case ${L[i]} in
        '## Rules that apply'*) r=$i ;;
        '## Named files'*) nf=$i ;;
      esac
    done
    if [ "$r" -ge 0 ]; then
      # The quotes end at the first ## Checks or ## Named files line after the Rules heading.
      for ((i = r + 1; i < ${#L[@]}; i++)); do
        case ${L[i]} in '## Checks'* | '## Named files'*) break ;; esac
        pk_cite "${L[i]}"
      done
    fi
    if [ "$nf" -gt "$r" ]; then
      for ((i = nf + 1; i < ${#L[@]}; i++)); do
        case ${L[i]} in '## '*) break ;; esac
        [[ ${L[i]} =~ $PK_LEAD_RE ]] || continue
        c=${BASH_REMATCH[3]}
        pk_path "$c" && PK_NAMED+=("$(pk_file "$c" "$wt")")
      done
    fi
    where='under ## Rules that apply, but no ## Named files entry names it; add a ## Named files entry'
  fi
  for c in "${PK_CITES[@]}"; do
    f=$(pk_file "$c" "$wt")
    for n in "${PK_NAMED[@]}" "${seen[@]}"; do [ "$n" = "$f" ] && continue 2; done
    seen+=("$f")
    entry="\`$f:START-END (\"anchor\") — reason\`"
    printf 'launch.sh: pack: %s is cited at %s %s %s whose range holds the quoted line\n' "$f" "$c" "$where" "$entry" >&2
    bad=$((bad + 1))
  done
  [ "$bad" -eq 0 ] || exit 1
  exit 0
}

cmd_grant() {
  local src= wt=
  while [ $# -gt 0 ]; do
    [ $# -ge 2 ] || die "grant: $1 needs a value"
    case $1 in
      --source) need_abs --source "$2"; src=$2 ;;
      --worktree) need_abs --worktree "$2"; wt=$2 ;;
      *) die "grant: unknown argument: $1" ;;
    esac
    shift 2
  done
  [ -n "$src" ] && [ -n "$wt" ] || die "usage: launch.sh grant --source FILE --worktree DIR"
  [ -d "$wt" ] || die "--worktree is not a directory: $wt"
  grant "$src" "$wt"
  printf '%s\n' "$GRANT_LINE"
  exit 0
}

# rc_now: set RC_ISO to the UTC time and RC_US to the same instant in microseconds.
rc_now() {
  local e=${EPOCHREALTIME-} s u
  if [ -n "$e" ]; then
    s=${e%[.,]*} u=${e#*[.,]}
    TZ=UTC0 printf -v RC_ISO '%(%Y-%m-%dT%H:%M:%S)T' "$s"
  else # bash before 5.0: whole seconds
    e=$(date -u '+%s %Y-%m-%dT%H:%M:%S') s=${e%% *} u=000000 RC_ISO=${e#* }
  fi
  RC_ISO=$RC_ISO.${u}Z RC_US=$s$u
}
rc_head() { git -C "$1" rev-parse --verify --quiet HEAD 2>/dev/null || echo unknown; }
rc_json() { local v=${1//\\/\\\\}; printf '"%s"' "${v//\"/\\\"}"; }
# rc_tree: print each live process of the check: the check, every process under it, and every
# process in a group that one of them leads. A process seen before counts after its parent dies.
rc_tree() {
  local t
  t=$(ps -A -o pid= -o ppid= -o pgid= -o stat= 2>/dev/null) || return 1
  printf '%s\n' "$t" | awk -v known="$RC_PID $RC_KNOWN" '
    BEGIN { n = split(known, k, " "); for (i = 1; i <= n; i++) own[k[i]] = 1 }
    $4 !~ /^Z/ { pid[++m] = $1; up[m] = $2; grp[m] = $3 }
    END {
      do { more = 0
        for (i = 1; i <= m; i++) if (!(pid[i] in own) && ((up[i] in own) || (grp[i] in own))) { own[pid[i]] = 1; more = 1 }
      } while (more)
      for (i = 1; i <= m; i++) if (pid[i] in own) printf "%s ", pid[i]
    }'
}
# rc_stop SIGNAL NUMBER: signal each process of the check once and return when all are gone. A
# timeout under flock leaves the check's process group, so the group alone is not enough. A process
# that starts after that is the check's own cleanup: it is not signalled before the kill.
rc_stop() {
  RC_SIG=$2
  [ -n "$RC_PID" ] && [ -z "$RC_KNOWN" ] || return 0
  RC_KNOWN=' '
  local sig=$1 end=$((SECONDS + 10)) miss=0 live= p
  while [ "$SECONDS" -lt $((end + 5)) ]; do
    if live=$(rc_tree); then
      [ -n "$live" ] || return 0
      miss=0 RC_KNOWN="$RC_KNOWN$live"
      if [ -n "$sig" ]; then for p in $live; do kill -s "$sig" "$p" 2>/dev/null; done; fi
      sig=
    elif miss=$((miss + 1)); [ "$miss" -ge 5 ]; then
      # A second signal to the whole group can end one ps; five failures mean ps does not work here.
      [ "$miss" -gt 5 ] || echo 'launch.sh: run-check: ps failed: stopping only the process group of the check' >&2
      [ -z "$sig" ] || kill -s "$sig" -- "-$RC_PID" 2>/dev/null
      sig=
      kill -0 -- "-$RC_PID" 2>/dev/null || return 0
    fi
    sleep .1
    [ "$SECONDS" -lt "$end" ] || sig=KILL
  done
  printf 'launch.sh: run-check: could not stop: %s\n' "${live:-process group $RC_PID}" >&2
}

# The rc_ names keep an exported caller variable, such as dir or head, unchanged for the check.
cmd_run_check() {
  local rc_a rc_val rc_seen= rc_dir= rc_events= rc_delivery= rc_station= rc_attempt= rc_command=
  local rc_exit rc_head rc_start rc_us rc_d rc_base rc_span rc_nl=
  while [ $# -gt 0 ]; do
    rc_a=$1
    case $rc_a in
      --dir | --events | --delivery | --station | --attempt | --command) ;;
      *) die "run-check: unknown argument: $rc_a" ;;
    esac
    [ $# -ge 2 ] || die "run-check: $rc_a needs a value"
    rc_val=$2
    shift 2
    case $rc_val in '' | *[[:cntrl:]]*) die "run-check: $rc_a is empty or holds a control character" ;; esac
    case " $rc_seen " in *" $rc_a "*) die "run-check: $rc_a given twice" ;; esac
    rc_seen="$rc_seen $rc_a"
    case $rc_a in
      --dir) need_abs "$rc_a" "$rc_val"; [ -d "$rc_val" ] || die "--dir is not a directory: $rc_val"; rc_dir=$rc_val ;;
      --events)
        need_abs "$rc_a" "$rc_val"
        case $rc_val in */events.jsonl) ;; *) die "--events must be an absolute path ending in /events.jsonl: $rc_val" ;; esac
        rc_events=$rc_val ;;
      --delivery) [[ $rc_val =~ $DELIV_RE ]] || die "--delivery must have the form OWNER/REPO#N: $rc_val"; rc_delivery=$rc_val ;;
      --station) rc_station=$rc_val ;;
      --attempt) rc_attempt=$rc_val ;;
      --command) rc_command=$rc_val ;;
    esac
  done
  for rc_a in dir events delivery station attempt command; do
    rc_val=rc_$rc_a
    [ -n "${!rc_val}" ] || die "run-check: --$rc_a is required"
  done

  rc_head=$(rc_head "$rc_dir")
  cd -- "$rc_dir" || die "run-check: cannot enter --dir: $rc_dir"
  rc_now
  rc_start=$RC_ISO rc_us=$RC_US
  RC_PID= RC_SIG= RC_KNOWN=
  trap 'rc_stop INT 2' INT
  trap 'rc_stop TERM 15' TERM
  trap 'rc_stop HUP 1' HUP
  # Job control leaves INT and QUIT as they were for the check; a plain background job ignores both.
  set -m
  bash -c "$rc_command" </dev/null &
  RC_PID=$!
  set +m
  [ -z "$RC_SIG" ] || rc_stop TERM "$RC_SIG" # it came before RC_PID was set
  wait "$RC_PID"
  rc_exit=$?
  # A stop ended that wait early, and the check is gone now: read its own status.
  [ -z "$RC_SIG" ] || { wait "$RC_PID" 2>/dev/null; rc_exit=$?; }
  trap '' INT TERM HUP
  rc_now
  [ -z "$RC_SIG" ] || [ "$rc_exit" -ne 0 ] || rc_exit=$((128 + RC_SIG))
  [ "$(rc_head "$rc_dir")" = "$rc_head" ] || rc_head=unknown
  rc_d=$((RC_US - rc_us))
  if [ "$rc_d" -ge 0 ]; then printf -v rc_d '%d.%06d' $((rc_d / 1000000)) $((rc_d % 1000000)); else rc_d='"unknown"'; fi

  rc_base="\"delivery\":$(rc_json "$rc_delivery"),\"station\":$(rc_json "$rc_station"),\"attempt\":$(rc_json "$rc_attempt")"
  rc_span="\"start\":\"$rc_start\",\"end\":\"$RC_ISO\",\"duration_s\":$rc_d,\"exit\":$rc_exit"
  rc_command=$(rc_json "$rc_command")
  # An unfinished last line must not swallow the check event.
  [ -z "$(tail -c 1 -- "$rc_events" 2>/dev/null)" ] || rc_nl=$'\n'
  umask 077
  {
    printf '%s{"time":"%s","kind":"check",%s,"command":%s,"head":"%s",%s,"source":"coordinator"}\n' "$rc_nl" "$RC_ISO" "$rc_base" "$rc_command" "$rc_head" "$rc_span" \
      && printf '{"time":"%s","kind":"tool-call",%s,"source":"coordinator","tool":"check","command":%s,%s}\n' "$RC_ISO" "$rc_base" "$rc_command" "$rc_span"
  } 2>/dev/null >>"$rc_events" || printf 'launch.sh: run-check: telemetry failed: cannot append to %s\n' "$rc_events" >&2
  exit "$rc_exit"
}

# ---- event: append one event line; references/telemetry.md ("Use these event kinds") owns when ----

# ev_spec KIND: set EV_REQ and EV_OPT, the added fields of the kind; 1 for an unknown kind. duration_s
# is always computed. For check and tool-call, start and end are fields; --capture finds them for a check.
ev_spec() {
  EV_OPT=
  case $1 in
    run-start | run-resume) EV_REQ='spec_revision budget_start' ;;
    station-start) EV_REQ= ;;
    station-end | run-end) EV_REQ=outcome ;;
    worker-start) EV_REQ='harness model process_start brief' EV_OPT='effort capture' ;;
    worker-end) EV_REQ='harness model process_start process_exit exit result' EV_OPT='effort capture tokens usage reported_model' ;;
    check) EV_REQ='command head start end exit source' ;;
    finding-census) EV_REQ='verdict round blocking advisory head' ;;
    recovery) EV_REQ='failure hypothesis next' ;;
    label-change) EV_REQ='before after' ;;
    blocker | unblock) EV_REQ='reason condition' ;;
    telemetry-gap) EV_REQ='what error' ;;
    tool-call) EV_REQ='tool command start end' EV_OPT='exit outcome' ;;
    question) EV_REQ='round number text blocker_url' ;;
    answer) EV_REQ='round number answer_url source' ;;
    question-delivery) EV_REQ='round number outcome evidence' ;;
    artifact) EV_REQ='type ref' ;;
    *) return 1 ;;
  esac
}

# ev_json VALUE: VALUE as a JSON string.
ev_json() {
  local v=${1//\\/\\\\} i c h
  v=${v//\"/\\\"} v=${v//$'\n'/\\n} v=${v//$'\t'/\\t} v=${v//$'\r'/\\r}
  case $v in
    *[[:cntrl:]]*)
      for ((i = 1; i < 32; i++)); do printf -v h '%02x' "$i"; printf -v c "\\x$h"; v=${v//"$c"/\\u00$h}; done ;;
  esac
  printf '"%s"' "$v"
}

# ev_used EVENTS KIND STATION ATTEMPT: 0 when EVENTS already holds that kind for that attempt.
ev_used() {
  local o
  [ -r "$1" ] && [ -f "$1" ] || return 1
  o=$(LC_ALL=C awk "$US_AWK" "$1" 2>/dev/null)
  case $'\n'$o$'\n' in *$'\n'"$2 $3 $4"$'\n'*) return 0 ;; esac
  return 1
}

# ev_us TIME: set EV_US to TIME in microseconds since 1970.
ev_us() {
  local t=$1 f y m d
  f=${t#???????????????????} f=${f#.} f=${f%Z}000000 f=${f:0:6}
  y=$((10#${t:0:4})) m=$((10#${t:5:2})) d=$((10#${t:8:2}))
  [ "$m" -gt 2 ] || { y=$((y - 1)) m=$((m + 12)); }
  d=$((365 * y + y / 4 - y / 100 + y / 400 + (153 * (m - 3) + 2) / 5 + d - 719469))
  EV_US=$((((d * 24 + 10#${t:11:2}) * 60 + 10#${t:14:2}) * 60 + 10#${t:17:2}))$f
}

# ev_one_of FIELD VALUE WORD...
ev_one_of() {
  local f=$1 v=$2 w
  shift 2
  for w in "$@"; do [ "$v" != "$w" ] || return 0; done
  die "event: $f must be one of: $* (got: $v)"
}

# EV_FUNCS is what the programs of event and ledger share: the JSON reader and the text of a value.
EV_FUNCS=$RED_FUNCS'BEGIN {
  SCALAR = "^(true|false|null|-?(0|[1-9][0-9]*)([.][0-9]+)?([eE][-+]?[0-9]+)?)$"
  BARE = "-+.0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ"
}
# parse(s): 1 when s is one JSON object; its members are then in MEM, at object 1.
function parse(s) {
  split("", OPAR); split("", OKEY); split("", VPAR); split("", VKEY); split("", VEND); split("", ISKEY); split("", MEM)
  P = 1
  return lex(s) && TK[1] == "{" && pobj(0) && P == NT + 1
}
# dec(t): the text of token t; a \u escape other than the ones named here stays as written.
function dec(t) {
  if (substr(t, 1, 1) != "\"") return t
  t = substr(t, 2, length(t) - 2)
  if (!index(t, "\\")) return t
  gsub(/\\\\/, "\001", t); gsub(/\\"/, "\"", t); gsub(/\\\//, "/", t); gsub(/\\n/, "\n", t); gsub(/\\t/, "\t", t)
  gsub(/\\r/, "\r", t); gsub(/\\u00[bB]7/, "·", t); gsub(/\\u2014/, "—", t)
  return swap(t, "\001", "\\")
}
function g(k) { return dec(mget(1, k)) }
'

# The check-time program: reads a capture stream and prints START<TAB>END for the one shell call
# whose command is ENVIRON["EV_CMD"], exactly or followed by the check-log redirect to a file
# (to EV_LOG when it is set). Prints nothing when no completed call, or more than one call, matches.
CT_AWK=$EV_FUNCS'BEGIN {
  C = ENVIRON["EV_CMD"]; L = ENVIRON["EV_LOG"]
}
function hit(s,   r) {
  if (s == C) return L == ""
  if (substr(s, 1, length(C) + 3) != C " > ") return 0
  r = substr(s, length(C) + 4)
  if (substr(r, length(r) - 4) != " 2>&1") return 0
  r = substr(r, 1, length(r) - 5)
  return L == "" ? (r != "" && r !~ /[ \t\n;|&]/) : r == L
}
# bare(s): the command inside the shell call that Codex records, /PATH/zsh -lc COMMAND.
function bare(s) {
  if (!match(s, /^\/[^ ]*sh -l?c /)) return s
  s = substr(s, RLENGTH + 1)
  if (s ~ /^\047[^\047]*\047$/) return substr(s, 2, length(s) - 2)
  if (s !~ /^"([^"\\$`]|\\["\\$`])*"$/) return s
  s = substr(s, 2, length(s) - 2)
  gsub(/\\\\/, "\001", s); gsub(/\\/, "", s); gsub(/\001/, "\\", s)
  return s
}
function begin(id, cmd) { if (cmd != "" && !(id in S) && hit(bare(dec(cmd)))) { S[id] = ISO; hits++ } }
function finish(id) { if ((id in S) && !(id in E)) { E[id] = ISO; res = S[id] "\t" ISO } }
index($0, "tool_use") || index($0, "tool_result") || index($0, "\"item.") {
  i = index($0, "\t"); if (!i) next
  ISO = substr($0, 1, i - 1); r = substr($0, i + 1)
  i = index(r, "\t"); if (!i || !parse(substr(r, i + 1))) next
  t = mget(1, "type")
  if (t == "\"item.started\"" || t == "\"item.completed\"") {
    if (!((1, "item") in MEM) || TK[o = MEM[1, "item"]] != "{") next
    if (t == "\"item.started\"") begin(mget(o, "id"), mget(o, "command")); else finish(mget(o, "id"))
    next
  }
  for (i = 1; i <= NT; i++) {
    if (TK[i] != "{") continue
    t = mget(i, "type")
    if (t == "\"tool_result\"") finish(mget(i, "tool_use_id"))
    else if (t == "\"tool_use\"" && mget(i, "name") == "\"Bash\"" && ((i, "input") in MEM) && TK[MEM[i, "input"]] == "{") begin(mget(i, "id"), mget(MEM[i, "input"], "command"))
  }
}
END { if (hits == 1 && res != "") print res }
'

cmd_event() {
  local a val f v kind= events= delivery= station= attempt= time= cap= log= seen= line nl= names=' ' out i s e miss=
  local -a F=() V=()
  while [ $# -gt 0 ]; do
    a=$1
    case $a in
      --kind | --events | --delivery | --station | --attempt | --time | --capture | --log | --file)
        [ $# -ge 2 ] || die "event: $a needs a value"
        val=$2
        shift 2 ;;
      [a-z]*=*) val=$a a=field; shift ;;
      *) die "event: unknown argument: $a" ;;
    esac
    case $a in
      field | --file)
        f=${val%%=*} v=${val#*=}
        [ "$f" != "$val" ] || die "event: --file must have the form NAME=PATH: $val"
        if [ "$a" = --file ]; then
          need_abs --file "$v"
          [ -f "$v" ] && [ -r "$v" ] || die "event: cannot read --file: $v"
          # Bytes that are not UTF-8 would make the line invalid JSON.
          if command -v iconv >/dev/null; then v=$(iconv -c -f UTF-8 -t UTF-8 <"$v" 2>/dev/null | tr -d '\000'); else v=$(tr -d '\000\200-\377' <"$v"); fi
        fi
        [[ $f =~ ^[a-z_]+$ ]] || die "event: not a field name: $f"
        case $names in *" $f "*) die "event: $f given twice" ;; esac
        names="$names$f " F+=("$f") V+=("$v")
        continue ;;
    esac
    case $val in '' | *[[:cntrl:]]*) die "event: $a is empty or holds a control character" ;; esac
    case " $seen " in *" $a "*) die "event: $a given twice" ;; esac
    seen="$seen $a"
    case $a in
      --kind) kind=$val ;;
      --events)
        need_abs "$a" "$val"
        case $val in */events.jsonl) ;; *) die "--events must be an absolute path ending in /events.jsonl: $val" ;; esac
        events=$val ;;
      --delivery) [[ $val =~ $DELIV_RE ]] || die "--delivery must have the form OWNER/REPO#N: $val"; delivery=$val ;;
      --station) case $EV_STAGES in *" $val "*) station=$val ;; *) die "event: --station is not a stage name: $val" ;; esac ;;
      --attempt) [[ $val =~ $EV_ATT_RE ]] || die "event: --attempt is not an Attempt cell or —: $val"; attempt=$val ;;
      --time) [[ $val =~ $EV_TIME_RE ]] || die "event: --time must be YYYY-MM-DDTHH:MM:SSZ: $val"; time=$val ;;
      --capture) need_abs "$a" "$val"; [ -d "$val" ] || die "event: --capture is not a directory: $val"; cap=$val ;;
      --log) log=$val ;;
    esac
  done
  for a in kind events delivery station attempt; do [ -n "${!a}" ] || die "event: --$a is required"; done
  ev_spec "$kind" || die "event: unknown --kind: $kind"
  if [ -n "$cap" ]; then
    [ "$kind" = check ] || die "event: --capture is only for --kind check"
    EV_REQ='command head exit source'
  else
    [ -z "$log" ] || die "event: --log needs --capture"
  fi
  for f in ${F[@]+"${F[@]}"}; do
    case " $EV_REQ $EV_OPT " in *" $f "*) ;; *) die "event: $kind has no field: $f (it takes: $EV_REQ${EV_OPT:+, and optionally $EV_OPT})" ;; esac
  done
  for f in $EV_REQ; do case $names in *" $f "*) ;; *) miss="$miss $f" ;; esac; done
  [ -z "$miss" ] || die "event: $kind needs:$miss (an unobserved value is unknown)"
  # An attempt name is used once: a second use would merge two attempts into one row.
  a=$kind
  [ "$kind" != tool-call ] || [[ $attempt != 'CI wait '* ]] || a=tool-call:wait
  case $a in
    station-start | station-end | worker-start | worker-end | tool-call:wait)
      ! ev_used "$events" "$a" "$station" "$attempt" || die "event: $kind is already recorded for $station $attempt: use the next number" ;;
  esac
  if [ "$kind" = tool-call ]; then
    case $names in *' exit '*) i=1 ;; *) i=0 ;; esac
    case $names in *' outcome '*) i=$((i + 1)) ;; esac
    [ "$i" -ne 0 ] || die "event: tool-call needs: exit or outcome"
    [ "$i" -ne 2 ] || die "event: tool-call takes exit or outcome, not both"
  fi

  line= s= e=
  for ((i = 0; i < ${#F[@]}; i++)); do
    f=${F[i]} v=${V[i]}
    case $f in
      before | after) ;;
      *) [ -n "$v" ] || die "event: $f is empty (an unobserved value is unknown)" ;;
    esac
    out=
    case $f in
      start | end | process_start | process_exit | budget_start)
        [ "$v" = unknown ] || [[ $v =~ $EV_TIME_RE ]] || die "event: $f must be YYYY-MM-DDTHH:MM:SSZ or unknown: $v" ;;
      exit | blocking | advisory | tokens)
        [ "$f" != tokens ] || v=${v//,/}
        if [[ $v =~ ^(0|-?[1-9][0-9]*)$ ]]; then out=$v; elif [ "$v" != unknown ]; then die "event: $f must be an integer or unknown: $v"; fi ;;
      number) [[ $v =~ ^[1-9][0-9]*$ ]] || die "event: number must be a positive integer: $v"; out=$v ;;
      round)
        if [[ $v =~ ^[1-9][0-9]*$ ]]; then out=$v; else case $kind in finding-census) ;; *) die "event: round must be a positive integer: $v" ;; esac; fi ;;
      before | after)
        while [ -n "$v" ]; do a=${v%%,*}; [ "$a" != "$v" ] || v=; v=${v#*,}; while [ "${a# }" != "$a" ]; do a=${a# }; done; while [ "${a% }" != "$a" ]; do a=${a% }; done; [ -n "$a" ] || continue; out="$out${out:+,}$(ev_json "$a")"; done
        out="[$out]" ;;
      source) case $kind in check) ev_one_of source "$v" coordinator worker ;; *) ev_one_of source "$v" comment relay auto-accepted ;; esac ;;
      tool) ev_one_of tool "$v" worker check wait ;;
      outcome)
        case $kind in
          tool-call) ev_one_of outcome "$v" settled exited timeout interrupted ;;
          question-delivery) ev_one_of outcome "$v" presented failed handed-off not-attempted ;;
        esac ;;
    esac
    case $f in start) s=$v ;; end) e=$v ;; command) EV_CMD=$v ;; esac
    line="$line,\"$f\":${out:-$(ev_json "$v")}"
  done
  if [ -n "$cap" ]; then
    s=unknown e=unknown
    if [ -r "$cap/stream" ]; then
      out=$(EV_CMD=$EV_CMD EV_LOG=$log LC_ALL=C awk "$CT_AWK" "$cap/stream" 2>/dev/null)
      [ -z "$out" ] || s=${out%%$'\t'*} e=${out#*$'\t'}
      [[ $s =~ $EV_TIME_RE ]] && [[ $e =~ $EV_TIME_RE ]] || s=unknown e=unknown
    fi
    line="$line,\"start\":\"$s\",\"end\":\"$e\""
  fi
  case $kind in
    check | tool-call)
      out='"unknown"'
      if [ "$s" != unknown ] && [ "$e" != unknown ]; then
        ev_us "$s"; a=$EV_US; ev_us "$e"; a=$((EV_US - a))
        [ "$a" -ge 0 ] || die "event: end is before start: $s $e"
        printf -v out '%d.%06d' $((a / 1000000)) $((a % 1000000))
      fi
      line="$line,\"duration_s\":$out"
      [ "$kind" = check ] || line="$line,\"source\":\"coordinator\"" ;;
    answer)
      if [ -e "$events" ]; then
        # A repeated observation of the same answer writes no event.
        out=$(LC_ALL=C awk "$AN_AWK" "$events") || { printf 'launch.sh: event: telemetry failed: cannot read %s\n' "$events" >&2; exit 1; }
        for ((i = 0; i < ${#F[@]}; i++)); do case ${F[i]} in round) s=${V[i]} ;; number) e=${V[i]} ;; answer_url) v=${V[i]} ;; esac; done
        case $'\n'$out$'\n' in *$'\n'"$s $e $v"$'\n'*) echo 'launch.sh: event: this answer is already recorded; nothing written'; exit 0 ;; esac
      fi ;;
  esac
  [ -n "$time" ] || { rc_now; time=$RC_ISO; }
  # An unfinished last line must not swallow this event.
  [ -z "$(tail -c 1 -- "$events" 2>/dev/null)" ] || nl=$'\n'
  umask 077
  # cat writes a long line at once, so a line of a running worker cannot land inside it.
  line="$nl{\"time\":\"$time\",\"kind\":\"$kind\",\"delivery\":$(ev_json "$delivery"),\"station\":\"$station\",\"attempt\":\"$attempt\"$line}"
  { cat <<<"$line" >>"$events"; } 2>/dev/null || { printf 'launch.sh: event: telemetry failed: cannot append to %s\n' "$events" >&2; exit 1; }
  exit 0
}

# ---- ledger: rebuild the attempts section; references/telemetry.md ("## Attempts") owns its meaning ----

# US_AWK prints KIND STATION ATTEMPT for each line. AN_AWK prints ROUND NUMBER URL for each answer event. LG_AWK reads events.jsonl and prints the
# section body: the attempt table, the Total row, the date line and the notes. It reads usage from
# each worker's capture. Seconds are whole: a time is cut to its second before any arithmetic.
US_AWK=$EV_FUNCS'index($0, "\"source\":\"worker\"") { next } parse($0) { print g("kind") (g("tool") == "wait" ? ":wait" : "") " " g("station") " " g("attempt") }'
AN_AWK=$EV_FUNCS'index($0, "answer") && parse($0) && g("kind") == "answer" { print g("round") " " g("number") " " g("answer_url") }'
LG_AWK=$EV_FUNCS'BEGIN {
  n = split(VERS, a, " ")
  for (i = 1; i <= n; i++) { j = index(a[i], "="); VER[substr(a[i], 1, j - 1)] = substr(a[i], j + 1) }
  adm = "unknown"; TEND = "unknown"; STG = "^- (triage|ready|planning|plan-review|implementing|review|fix|pre-merge|ready-to-deploy) "
}
function given(v) { return v != "" && v != "unknown" }
function known(t) { return t ~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]([.][0-9]+)?Z$/ }
function sec(t,   y, m, d) {
  y = substr(t, 1, 4) + 0; m = substr(t, 6, 2) + 0; d = substr(t, 9, 2) + 0
  if (m < 3) { y--; m += 12 }
  d = 365 * y + int(y / 4) - int(y / 100) + int(y / 400) + int((153 * (m - 3) + 2) / 5) + d - 719469
  return ((d * 24 + substr(t, 12, 2)) * 60 + substr(t, 15, 2)) * 60 + substr(t, 18, 2)
}
function wall(s) {
  if (s !~ /^[0-9]+$/) return s
  if (s < 60) return s "s"
  if (s < 3600) return int(s / 60) "m" sprintf("%02d", s % 60) "s"
  return int(s / 3600) "h" sprintf("%02dm%02ds", int(s % 3600 / 60), s % 60)
}
function commas(v,   o) {
  if (v !~ /^[0-9]+$/) return v
  o = ""
  while (length(v) > 3) { o = "," substr(v, length(v) - 2) o; v = substr(v, 1, length(v) - 3) }
  return v o
}
# cell(t): a time cell; DAY is the current date of the reading order.
function cell(t,   d, c) {
  if (!known(t)) return "unknown"
  d = substr(t, 1, 10); c = substr(t, 12, 8)
  if (DAY == "") { DAY = d; FIRST = d }
  if (d == DAY) return c
  DAY = d
  return d " " c
}
function row(   k) {
  k = g("station") SUBSEP AT
  if (!(k in IDX)) { IDX[k] = ++NR_; ST[NR_] = g("station"); AN[NR_] = AT }
  return IDX[k]
}
# usage(r): TOK and NOTE of worker row r, from its capture, else from its worker-end event.
function usage(r,   f, l, last, h, o, i, k, v, U) {
  TOK[r] = (ETOK[r] ~ /^[0-9]+$/) ? ETOK[r] : "unknown"; NOTE[r] = EUSE[r] == "" ? "usage=unknown" : EUSE[r]
  h = HA[r]
  if (CA[r] == "" || CA[r] == "unknown" || (h != "claude" && h != "codex")) return
  f = CA[r] "/stdout"; last = ""; i = 0
  while ((getline l < f) > 0) if (h == "claude" && index(l, "\"subtype\":\"init\"") && parse(l) && mget(1, "type") == "\"system\"") { if (g("model") != "") { MO[r] = g("model"); REP[r] = 1 } }
    else if (index(l, h == "claude" ? "\"type\":\"result\"" : "\"turn.completed\"") && parse(l) && mget(1, "type") == (h == "claude" ? "\"result\"" : "\"turn.completed\"")) { last = l; i++ }
  close(f)
  if (i != 1 || !parse(last) || !((1, "usage") in MEM) || TK[o = MEM[1, "usage"]] != "{") return
  NOTE[r] = ""
  for (i = o + 1; i <= VEND[o]; i++) if (VPAR[i] == o && TK[i] == "b" && TT[i] ~ /^[0-9]+$/ && MEM[o, VKEY[i]] == i) { U[VKEY[i]] = TT[i]; NOTE[r] = NOTE[r] (NOTE[r] == "" ? "" : " ") VKEY[i] "=" TT[i] }
  if (mget(1, "num_turns") ~ /^[0-9]+$/) NOTE[r] = NOTE[r] " num_turns=" mget(1, "num_turns")
  if (("input_tokens" in U) && ("output_tokens" in U)) {
    v = U["input_tokens"] + U["output_tokens"]
    if (h == "claude") v += U["cache_creation_input_tokens"] + U["cache_read_input_tokens"]
    TOK[r] = sprintf("%.0f", v)
  }
  if (NOTE[r] == "") NOTE[r] = "usage=unknown"
}
# The ledger comes first: OT and ON keep the tokens and the note that its section holds for each attempt.
FILENAME == LED && LED != "" {
  if ($0 ~ /^## /) ins = ($0 == "## Attempts")
  if (!ins) next
  if ($0 ~ /^[|] [a-z]/ && split($0, a, " [|] ") >= 8) { sub(/^[|] /, "", a[1]); sub(/ [|]$/, "", a[8]); gsub(/,/, "", a[8]); sub(/ fail$/, "", a[2]); OT[a[1] " " a[2]] = a[8] }
  else if ($0 ~ STG && (i = index($0, ": "))) { k = substr($0, 3, i - 3); sub(/ fail$/, "", k); ON[k] = substr($0, i + 2) }
  next
}
/^[ \t\r]*$/ { next }
index($0, "\"source\":\"worker\"") && index($0, "\"kind\":\"tool-call\"") { next }
{
  if (!parse($0) || g("kind") == "") { print "launch.sh: ledger: malformed event line " FNR " is not in the ledger" >"/dev/stderr"; next }
  K = g("kind"); T = g("time"); AT = g("attempt")
  if (AT == "") AT = "—"
  if (K == "label-change" && ready_in("after") && (!ready_in("before") || TEND == "unknown")) TEND = T
  if (K == "blocker" && index(g("reason"), "review-exhausted") == 1) TEND = T
  if (K == "station-start") TEND = "unknown"
  if (AT == "—") next
  if (K == "station-start") { r = row(); if (!(r in SS)) SS[r] = T }
  else if (K == "station-end") { r = row(); SE[r] = T }
  else if (K == "worker-start") { r = row(); PS[r] = g("process_start"); PE[r] = "unknown"; HA[r] = g("harness"); MO[r] = g("model"); EF[r] = g("effort"); CA[r] = g("capture"); EX[r] = "unknown"; ETOK[r] = EUSE[r] = "" }
  else if (K == "worker-end") { r = row(); PS[r] = g("process_start"); PE[r] = g("process_exit"); HA[r] = g("harness"); MO[r] = g("model"); if (g("effort") != "") EF[r] = g("effort"); CA[r] = g("capture") == "" ? CA[r] : g("capture"); EX[r] = g("exit"); ETOK[r] = g("tokens"); EUSE[r] = g("usage"); if (given(g("reported_model"))) { MO[r] = g("reported_model"); REP[r] = 1 } }
  else if (K == "tool-call" && g("tool") == "wait" && AT ~ /^CI wait /) { r = row(); if (!(r in SS)) SS[r] = g("start"); SE[r] = g("end") }
  else if (K == "recovery" && AT ~ /^probe /) { r = row(); BAD[r] = 1 }
  if (K == "recovery") ERR[g("station") SUBSEP AT] = g("failure")
}
# err(r): the failure part of a note. The text is the redacted failure of the recovery event.
function err(r,   k, o) {
  k = ST[r] SUBSEP AN[r]; sub(/ fail$/, "", k)
  if (!(k in ERR) && EX[r] !~ /^-?[1-9]/) return ""
  o = (k in ERR) ? ERR[k] : "unknown"
  gsub(/[\001-\037]/, " ", o); gsub(/;/, ",", o)
  return "exit=" EX[r] " error=" o "; "
}
# ready_in(k): the list k, before or after, of the current label-change event holds the ready label.
function ready_in(k,   o, i) {
  if (!((1, k) in MEM)) return 0
  o = MEM[1, k]
  for (i = o; i <= VEND[o]; i++) if (TK[i] == "s" && TT[i] ~ /(^|[^a-z0-9:-])foreman:ready-to-deploy($|[^a-z0-9-])/) return 1
  return 0
}
END {
  for (i = 1; i <= NR_; i++) {
    W = i in PS
    S[i] = (i in SS) && known(SS[i]) ? SS[i] : (W && known(PS[i]) ? PS[i] : "unknown")
    E[i] = (i in SE) && known(SE[i]) ? SE[i] : (W && known(PE[i]) ? PE[i] : "unknown")
    OBS[i] = (i in SS) && (i in SE) && known(SS[i]) && known(SE[i])
    WK[i] = !W ? "—" : (known(PS[i]) && known(PE[i]) && sec(PE[i]) >= sec(PS[i]) ? sec(PE[i]) - sec(PS[i]) : "unknown")
    KEY[i] = S[i] != "unknown" ? sec(S[i]) : (E[i] != "unknown" ? sec(E[i]) : (i > 1 ? KEY[i - 1] : 0))
  }
  # Spec admission is the end of the last triage attempt before ready first started.
  s = 0
  for (i = 1; i <= NR_; i++) if (ST[i] == "ready" && AN[i] !~ /^probe / && (i in SS) && known(SS[i]) && (!s || sec(SS[i]) < sec(SS[s]))) s = i
  for (i = 1; i <= NR_; i++) if (s && ST[i] == "triage" && (i in SE) && known(SE[i]) && sec(SE[i]) <= sec(SS[s]) && (!known(adm) || sec(SE[i]) > sec(adm))) adm = SE[i]
  for (i = 1; i <= NR_; i++) {
    CO[i] = !OBS[i] ? "not timed" : (WK[i] == "unknown" ? "unknown" : sec(E[i]) - sec(S[i]) - (WK[i] == "—" ? 0 : WK[i]))
    if (OBS[i] && ST[i] == "pre-merge" && AN[i] ~ /^[0-9]+$/)
      for (j = i + 1; j <= NR_; j++) {
        if (ST[j] != "pre-merge" || AN[j] ~ /^[0-9]+$/) { if (ST[j] == "pre-merge") break; continue }
        if (S[j] == "unknown" || E[j] == "unknown") CO[i] = "unknown"
        else if (CO[i] != "unknown") CO[i] -= sec(E[j]) - sec(S[j])
      }
    if (CO[i] ~ /^-/) CO[i] = 0
    k = ST[i] " " AN[i]
    if (i in PS) {
      usage(i)
      # What the ledger already holds is not lost with the capture.
      if (TOK[i] == "unknown" && OT[k] ~ /^[0-9]+$/) { TOK[i] = OT[k]; if (NOTE[i] == "usage=unknown" && (j = index(ON[k], "; "))) { NOTE[i] = substr(ON[k], j + 2); sub(/^exit=.* error=[^;]*; /, "", NOTE[i]) } }
      split(ON[k], a, " ")
      OV[i] = a[1] == HA[i] && a[2] != "" ? a[2] : "unknown"
      if (!(i in REP) && a[1] == HA[i] && a[3] != "" && a[3] != "unknown") MO[i] = a[3]
      if (!given(EF[i]) && a[1] == HA[i] && a[4] != "") { EF[i] = a[4]; sub(/;$/, "", EF[i]) }
    } else TOK[i] = "—"
  }
  # A stable insertion sort by start, else end: a row with neither stays after the row recorded before it.
  for (i = 1; i <= NR_; i++) { for (j = i; j > 1 && KEY[O[j - 1]] > KEY[i]; j--) O[j] = O[j - 1]; O[j] = i }
  print "| Stage | Attempt | Start | End | Worker | Coord | Harness | Tokens |"
  print "| --- | --- | --- | --- | --- | --- | --- | --- |"
  tw = tc = tt = NR_ ? 0 : "unknown"; last = "unknown"
  for (k = 1; k <= NR_; k++) {
    i = O[k]
    if (AN[i] ~ /^probe / && ((i in BAD) || EX[i] ~ /^-?[1-9]/)) AN[i] = AN[i] " fail"
    m = MO[i]; sub(/^claude-/, "", m)
    s = cell(S[i]); e = cell(E[i])
    print "| " ST[i] " | " AN[i] " | " s " | " e " | " wall(WK[i]) " | " wall(CO[i]) " | " ((i in PS) ? HA[i] " " m : "coordinator") " | " commas(TOK[i]) " |"
    if (WK[i] == "unknown") tw = "unknown"; else if (tw != "unknown" && WK[i] != "—") tw += WK[i]
    if (CO[i] == "unknown") tc = "unknown"; else if (tc != "unknown" && CO[i] != "not timed") tc += CO[i]
    if (TOK[i] == "unknown") tt = "unknown"; else if (tt != "unknown" && TOK[i] != "—") tt += TOK[i]
    if (E[i] != "unknown" && (last == "unknown" || sec(E[i]) > sec(last))) last = E[i]
  }
  if (!known(TEND)) TEND = last
  s = cell(adm); e = cell(TEND)
  print "| **Total** | — | " s " | " e " | " wall(tw) " | " wall(tc) " | — | " commas(tt == "unknown" ? tt : sprintf("%.0f", tt)) " |"
  print ""
  print "Date " (FIRST == "" ? "unknown" : FIRST) " UTC · End-to-end " (known(adm) && known(TEND) && sec(TEND) >= sec(adm) ? wall(sec(TEND) - sec(adm)) : "unknown")
  print ""
  for (k = 1; k <= NR_; k++) {
    i = O[k]
    if (!(i in PS)) { print "- " ST[i] " " AN[i] ": coordinator"; continue }
    print "- " ST[i] " " AN[i] ": " HA[i] " " ((HA[i] in VER) ? VER[HA[i]] : OV[i]) " " MO[i] " " (EF[i] == "" ? "unknown" : EF[i]) "; " err(i) NOTE[i]
  }
}
'

cmd_ledger() {
  local a val events= ledger= vers= seen= body old tmp l in= lost=
  while [ $# -gt 0 ]; do
    a=$1
    case $a in --events | --ledger | --version) ;; *) die "ledger: unknown argument: $a" ;; esac
    [ $# -ge 2 ] || die "ledger: $a needs a value"
    val=$2
    shift 2
    if [ "$a" = --version ]; then
      [[ $val =~ ^([a-z][a-z-]*)=([^0-9]*[^0-9.])?([0-9]+[.][A-Za-z0-9._+-]+) ]] || [[ $val =~ ^([a-z][a-z-]*)=()([0-9]+[.][A-Za-z0-9._+-]+) ]] || die "ledger: --version must have the form HARNESS=VERSION: $val"
      vers="$vers ${BASH_REMATCH[1]}=${BASH_REMATCH[3]}"
      continue
    fi
    need_abs "$a" "$val"
    case " $seen " in *" $a "*) die "ledger: $a given twice" ;; esac
    seen="$seen $a"
    case $a in --events) events=$val ;; --ledger) ledger=$val ;; esac
  done
  [ -n "$events" ] || die "ledger: --events is required"
  [ -n "$ledger" ] || die "ledger: --ledger is required"
  [ -f "$events" ] && [ -r "$events" ] || die "ledger: cannot read --events: $events"
  if [ -L "$ledger" ] || { [ -e "$ledger" ] && ! { [ -f "$ledger" ] && [ -r "$ledger" ]; }; }; then die "ledger: not a readable regular file: $ledger"; fi
  old=
  [ ! -e "$ledger" ] || old=$ledger
  body=$(LC_ALL=C awk -v VERS="$vers" -v LED="$old" "$LG_AWK" ${old:+"$old"} "$events") && [ -n "$body" ] || { echo 'launch.sh: ledger: telemetry failed: cannot build the table; ledger unchanged' >&2; exit 1; }
  umask 077
  tmp=$(mktemp "$(dirname -- "$ledger")/.ledger.XXXXXX") || die "ledger: cannot create a temp file beside $ledger"
  if [ -e "$ledger" ]; then
    # An attempt that the ledger has and the event log lost is never dropped.
    while IFS= read -r l; do
      case $l in '## Attempts') in=1; continue ;; '#'*) in= ;; esac
      case $l in
        '| Stage | Attempt |'*) [ -n "$in" ] || lost="$lost"$'\n'"a table that is not under a ## Attempts heading" ;;
        '| --- |'* | '| **Total** |'*) ;;
        '| '*' | '*' |'*)
          [ -n "$in" ] || continue
          a=${l#'| '} val=${a#*' | '} a="| ${a%%' | '*} | ${val%%' | '*}" a=${a%' fail'}
          case $'\n'$body in *$'\n'"$a |"* | *$'\n'"$a fail |"*) ;; *) lost="$lost"$'\n'"${a#'| '}" ;; esac ;;
      esac
    done <"$ledger"
    if [ -n "$lost" ]; then
      rm -f -- "$tmp"
      printf 'launch.sh: ledger: the ledger holds what the event log does not; ledger unchanged:%s\n' "$lost" >&2
      echo 'launch.sh: ledger: for an attempt, append its events with the values the ledger shows, else unknown, with --time for each station bound, and no station event whose time is unknown; for a table with no heading, put "## Attempts" above it; then run this again' >&2
      exit 1
    fi
  fi
  if { if [ -e "$ledger" ]; then
      BODY=$body LC_ALL=C awk '
        BEGIN { note = "^- (triage|ready|planning|plan-review|implementing|review|fix|pre-merge|ready-to-deploy) ([1-9]|r[1-9]|probe |correction|CI wait |repair )[^:]*: (coordinator$|.*; )" }
        function put() { print "## Attempts\n\n" ENVIRON["BODY"]; done = 1 }
        $0 == "## Attempts" && !done { put(); skip = 1; next }
        # The section is only what this script writes; the first other line ends it and stays.
        skip && !/^$/ && !/^[|]/ && !/^Date .* UTC · End-to-end / && $0 !~ note { skip = 0; print "" }
        !skip { print; blank = ($0 == "") }
        END { if (!done) { if (NR && !blank) print ""; put() } }' "$ledger"
    else printf '## Attempts\n\n%s\n' "$body"; fi; } >"$tmp" && mv -f -- "$tmp" "$ledger"; then exit 0; fi
  rm -f -- "$tmp"
  printf 'launch.sh: ledger: telemetry failed: cannot write %s\n' "$ledger" >&2
  exit 1
}

SEEN_W= CWT=
case ${1-} in
  write) shift; cmd_write "$@" ;;
  check) shift; cmd_check "$@" ;;
  grant) shift; cmd_grant "$@" ;;
  pack) shift; cmd_pack "$@" ;;
  run-check) shift; cmd_run_check "$@" ;;
  event) shift; cmd_event "$@" ;;
  ledger) shift; cmd_ledger "$@" ;;
  *) die "usage: launch.sh write|check|grant|pack|run-check|event|ledger ... (see the header of scripts/launch.sh)" ;;
esac
