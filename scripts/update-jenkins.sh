#!/bin/sh
# Bump JENKINS_VERSION to the latest LTS and refresh plugins.txt to the
# latest plugin versions available for that core. Never installs anything
# into a running Jenkins. Usage: scripts/update-jenkins.sh [--check]
set -eu

cd "$(dirname "$0")/.."
CHECK=0
[ "${1:-}" = "--check" ] && CHECK=1

CURRENT=$(sed -n 's/^ARG JENKINS_VERSION=//p' Dockerfile | head -1)
LATEST=$(curl -fsSL https://www.jenkins.io/changelog-stable/ \
  | grep -oE '2\.[0-9]+\.[0-9]+' | head -1)
[ -n "$CURRENT" ] && [ -n "$LATEST" ] || { echo "Could not determine versions" >&2; exit 1; }

TARGET=$CURRENT
if [ "$(printf '%s\n%s\n' "$CURRENT" "$LATEST" | sort -V | tail -1)" = "$LATEST" ] \
   && [ "$LATEST" != "$CURRENT" ]; then
  TARGET=$LATEST
  echo "Jenkins core: $CURRENT -> $TARGET"
else
  echo "Jenkins core already at latest LTS: $CURRENT"
fi

tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT INT TERM
docker run --rm --user root -v "$PWD:/work" -w /work \
  "jenkins/jenkins:${TARGET}-jdk21" \
  jenkins-plugin-cli --available-updates --output txt \
    --plugin-file plugins.txt --jenkins-version "$TARGET" --no-download > "$tmp"
[ -s "$tmp" ] || { echo "Plugin refresh produced no output" >&2; exit 1; }
# Workaround for jenkinsci/docker-plugin#1396: HttpClient 5.7 removed the
# PoolingHttpClientConnectionManager constructor docker-java-api 3.7.1 calls.
# Keep hc5 on the last 5.6 release until a fixed docker-java-api ships.
if grep -q '^apache-httpcomponents-client-5-api:5\.7-' "$tmp"; then
  sed -i 's|^apache-httpcomponents-client-5-api:.*|apache-httpcomponents-client-5-api:5.6.5-213.v1ccb_35d487e6|' "$tmp"
  echo "Pinned apache-httpcomponents-client-5-api back to 5.6.5-213 (docker-plugin#1396 workaround)"
fi

if diff -q plugins.txt "$tmp" >/dev/null; then
  echo "plugins.txt already up to date"
  [ "$TARGET" != "$CURRENT" ] && sed -i "s/^ARG JENKINS_VERSION=.*/ARG JENKINS_VERSION=$TARGET/" Dockerfile
  exit 0
fi

echo "plugins.txt has updates:"
diff plugins.txt "$tmp" | head -40 || true
if [ "$CHECK" = 1 ]; then
  echo "Updates available (run without --check to apply)" >&2
  exit 1
fi
sed -i "s/^ARG JENKINS_VERSION=.*/ARG JENKINS_VERSION=$TARGET/" Dockerfile
mv "$tmp" plugins.txt
trap - EXIT INT TERM
echo "Updated Dockerfile and plugins.txt — verify with: docker build --pull --no-cache ."
