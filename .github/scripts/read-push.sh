#!/usr/bin/env bash
# shellcheck disable=SC2153 # SPEC and BRANCH come from the environment
# Read a push to spec-sync/api-vX.Y.Z and say what is left to do with it. Run by
# .github/workflows/release.yml in a full clone, checked out at the pushed commit.
#
# In:  BRANCH (the pushed branch), SPEC (the spec's path in this repo), RUNNER_TEMP,
#      GITHUB_OUTPUT.
# Out: version, tag, on_main (true when main already has this spec, so only the tag and
#      the Release can be missing) and, when on_main, target (the commit to tag). The
#      spec and its summary are written to RUNNER_TEMP as sdv-data-api.openapi.json and
#      spec-diff.md.
# A push that must not be released ends here with an ::error:: line and exit 1.
set -euo pipefail
: "${BRANCH:?}" "${SPEC:?}" "${RUNNER_TEMP:?}" "${GITHUB_OUTPUT:?}" # all set by the caller

fail() {
  echo "::error::$1" >&2
  exit 1
}

semver='^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$'
spec="$RUNNER_TEMP/sdv-data-api.openapi.json"
git cat-file -e "HEAD:$SPEC" 2> /dev/null || fail "The pushed commit has no $SPEC."
git show "HEAD:$SPEC" > "$spec"
jq -e '(.openapi | strings | startswith("3.")) and (.paths | type == "object" and length > 0)' "$spec" > /dev/null 2>&1 ||
  fail "$SPEC is not an OpenAPI 3 document with paths."
version="$(jq -r '.info.version | strings' "$spec")"
[[ "$version" =~ $semver ]] || fail "The spec's info.version is not a plain X.Y.Z version."
tag="api-v$version"
[ "$BRANCH" = "spec-sync/$tag" ] ||
  fail "Branch $BRANCH carries the spec for $tag. Its branch is spec-sync/$tag."

# The version of the spec main holds now, if it holds one.
main_version=""
if git cat-file -e "origin/main:$SPEC" 2> /dev/null; then
  main_version="$(git show "origin/main:$SPEC" | jq -r '.info.version | strings' 2> /dev/null || true)"
fi

target=""
if git rev-parse --quiet --verify "refs/tags/$tag^{commit}" > /dev/null; then
  # Released before (or tagged and stopped): the same spec again finishes or repeats
  # nothing, a different one is refused.
  git diff --quiet "refs/tags/$tag" HEAD -- "$SPEC" ||
    fail "$tag is already released, and the spec pushed for it differs. A changed API needs a new version."
  on_main=true
  target="$(git rev-parse "refs/tags/$tag^{commit}")"
elif [ -n "$main_version" ] && git diff --quiet origin/main HEAD -- "$SPEC"; then
  # main has this spec already: an earlier run merged it and stopped before the tag.
  on_main=true
  target="$(git log -1 --format=%H origin/main -- "$SPEC")"
else
  on_main=false
  [ "$main_version" != "$version" ] ||
    fail "main already holds a different spec for $tag. A changed API needs a new version."
  # main only moves forward: a version below what is released, or below what main
  # holds, is refused. Tags that are not api-vX.Y.Z are not releases.
  newest="$({
    git tag --list 'api-v*' | sed 's/^api-v//' | grep -E "$semver" || true
    if [[ "$main_version" =~ $semver ]]; then echo "$main_version"; fi
    echo "$version"
  } | sort -V | tail -n 1)"
  [ "$newest" = "$version" ] || fail "$tag is older than api-v$newest, which main already has."
  # The pull request must be main plus the spec, and nothing else.
  parent="$(git rev-parse --quiet --verify 'HEAD^' || true)"
  [ "$parent" = "$(git rev-parse origin/main)" ] ||
    fail "The pushed commit is not one commit on top of main. Push the branch again from the current main."
  [ "$(git diff --name-only --no-renames 'HEAD^' HEAD)" = "$SPEC" ] ||
    fail "The pushed commit changes more than $SPEC."
fi

# The commit body is the summary of what changed since the release before. A push that
# only finishes a release may carry none: the commit that merged the spec has it.
notes="$RUNNER_TEMP/spec-diff.md"
git log -1 --format=%b HEAD > "$notes"
if ! grep -q '[^[:space:]]' "$notes" && [ -n "$target" ]; then
  git log -1 --format=%b "$target" > "$notes"
fi
if ! grep -q '[^[:space:]]' "$notes"; then
  printf '## Data API spec: %s\n' "$tag" > "$notes"
fi

{
  echo "version=$version"
  echo "tag=$tag"
  echo "on_main=$on_main"
  echo "target=$target"
} >> "$GITHUB_OUTPUT"
echo "$tag: on_main=$on_main target=${target:-none}"
