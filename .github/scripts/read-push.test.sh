#!/usr/bin/env bash
# Self-check for read-push.sh against throwaway local repos. Run by ci.yml; needs git and jq.
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
export SPEC=openapi/sdv-data-api.openapi.json
export RUNNER_TEMP="$work/tmp"
export GITHUB_OUTPUT="$work/out"
mkdir -p "$RUNNER_TEMP"
g() { git -c user.name=t -c user.email=t@example.com -c commit.gpgsign=false -c core.autocrlf=false "$@"; }

# A remote whose main has a README, and a clone of it to work in.
g init --quiet --bare --initial-branch=main "$work/remote.git"
g clone --quiet "$work/remote.git" "$work/repo" 2> /dev/null
cd "$work/repo"
echo readme > README.md
g add README.md
g commit --quiet -m init
g push --quiet origin HEAD:refs/heads/main

# commit_spec <version> [extra-file]: one commit on top of origin/main carrying that spec.
commit_spec() {
  g checkout --quiet --detach origin/main
  mkdir -p openapi
  printf '{"openapi":"3.1.0","info":{"version":"%s"},"paths":{"/health":{}}}\n' "$1" > "$SPEC"
  g add "$SPEC"
  if [ -n "${2:-}" ]; then
    echo x > "$2"
    g add "$2"
  fi
  g commit --quiet --allow-empty -m "chore(spec): public Data API spec" -m "## Data API spec: api-v$1" -m "Summary of $1."
}
# land: what the squash merge does, main takes the current commit's tree.
land() {
  g push --quiet origin HEAD:refs/heads/main
  g fetch --quiet origin
}

n=0
ok() { # ok <branch> <expected output line>...
  local branch="$1"
  shift
  : > "$GITHUB_OUTPUT"
  n=$((n + 1))
  BRANCH="$branch" "$here/read-push.sh" > /dev/null || {
    echo "FAIL $n: expected success on $branch"
    exit 1
  }
  for want in "$@"; do
    grep -qx -- "$want" "$GITHUB_OUTPUT" || {
      echo "FAIL $n: no '$want' in:"
      cat "$GITHUB_OUTPUT"
      exit 1
    }
  done
}
bad() { # bad <branch> <text the error must carry>
  n=$((n + 1))
  local err
  if err="$(BRANCH="$1" "$here/read-push.sh" 2>&1 > /dev/null)"; then
    echo "FAIL $n: expected a refusal on $1"
    exit 1
  fi
  case "$err" in
    *"::error::"*"$2"*) ;;
    *)
      echo "FAIL $n: expected '$2', got: $err"
      exit 1
      ;;
  esac
}

# First release: main has no spec yet.
commit_spec 1.0.0
first="$(git rev-parse HEAD)"
ok spec-sync/api-v1.0.0 version=1.0.0 tag=api-v1.0.0 on_main=false target=
grep -q '^## Data API spec: api-v1.0.0$' "$RUNNER_TEMP/spec-diff.md"
jq -e '.info.version == "1.0.0"' "$RUNNER_TEMP/sdv-data-api.openapi.json" > /dev/null
bad spec-sync/api-v1.0.1 "Its branch is spec-sync/api-v1.0.0"
bad spec-sync/dry-run "Its branch is"

# More than the spec, or not on top of main, or not a spec.
commit_spec 1.0.0 extra.txt
bad spec-sync/api-v1.0.0 "changes more than"
commit_spec 1.0.0
printf 'not json\n' > "$SPEC"
g commit --quiet --all -m broken
bad spec-sync/api-v1.0.0 "not an OpenAPI 3 document"
commit_spec 1.0
bad spec-sync/api-v1.0 "plain X.Y.Z"

# Merged but not released yet: a re-run, or a re-push, finishes it from main.
g checkout --quiet --detach "$first"
land
ok spec-sync/api-v1.0.0 on_main=true "target=$first"
g tag api-v1.0.0 "$first"
ok spec-sync/api-v1.0.0 on_main=true "target=$first"
g commit --quiet --allow-empty -m "an empty re-push"
ok spec-sync/api-v1.0.0 on_main=true "target=$first"

# The next release, with main having moved on by a commit that is not a spec.
g checkout --quiet --detach origin/main
echo more >> README.md
g commit --quiet --all -m docs
land
commit_spec 1.1.0
ok spec-sync/api-v1.1.0 version=1.1.0 on_main=false
second="$(git rev-parse HEAD)"

# Merged and not tagged yet: main's own spec version counts as the floor too.
land
commit_spec 1.0.5
bad spec-sync/api-v1.0.5 "older than api-v1.1.0"
commit_spec 1.1.0
printf '{"openapi":"3.1.0","info":{"version":"1.1.0"},"paths":{"/other":{}}}\n' > "$SPEC"
g commit --quiet --all --amend -m changed
bad spec-sync/api-v1.1.0 "main already holds a different spec"
g tag api-v1.1.0 "$second"

# An older release pushed again, unchanged: nothing to merge, its tag is the target.
commit_spec 1.0.0
ok spec-sync/api-v1.0.0 on_main=true "target=$first"

# A released version cannot change, and main does not go back.
printf '{"openapi":"3.1.0","info":{"version":"1.0.0"},"paths":{"/other":{}}}\n' > "$SPEC"
g commit --quiet --all --amend -m changed
bad spec-sync/api-v1.0.0 "already released"
commit_spec 0.9.0
bad spec-sync/api-v0.9.0 "older than api-v1.1.0"

# Tags that are not api-vX.Y.Z are not releases, and do not block the next one.
g tag api-vnext "$second"
g tag api-v9.9.9-rc1 "$second"
commit_spec 1.2.0
ok spec-sync/api-v1.2.0 version=1.2.0 on_main=false
next="$(git rev-parse HEAD)"

# A push that only finishes a release and carries no summary takes the merged one,
# and the tag goes on the commit that brought the spec in, even after main moved on.
land
g checkout --quiet --detach origin/main
echo later >> README.md
g commit --quiet --all -m docs
land
g commit --quiet --allow-empty -m "finish the release"
ok spec-sync/api-v1.2.0 on_main=true "target=$next"
grep -q '^Summary of 1.2.0\.$' "$RUNNER_TEMP/spec-diff.md"

# main moved after the branch was cut, and a file that rides along with the spec.
commit_spec 1.3.0
stale="$(git rev-parse HEAD)"
g checkout --quiet --detach origin/main
echo again >> README.md
g commit --quiet --all -m docs
land
g checkout --quiet --detach "$stale"
bad spec-sync/api-v1.3.0 "not one commit on top of main"
commit_spec 1.3.0
g mv README.md README.txt
g commit --quiet --amend -m "spec and a rename"
bad spec-sync/api-v1.3.0 "changes more than"

echo "read-push.sh: $n checks passed"
