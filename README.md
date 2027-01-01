# Jenkins-Docker

Custom Jenkins image: LTS on JDK 21, Docker CLI, and the plugins
actually used by the live jobs (freestyle Git/GitHub/Docker builds,
multibranch pipelines, Sonar), all pinned for reproducible builds.
No BlueOcean — the classic UI is enough for these jobs.

- Base image: `jenkins/jenkins:<JENKINS_VERSION>-jdk21` (see `ARG` in `Dockerfile`)
- Plugins: `plugins.txt` — every plugin including transitive dependencies,
  installed with `jenkins-plugin-cli --latest=false`, so a future plugin
  release can never silently require a newer Jenkins core than the pinned one.
- Runs as the non-root `jenkins` user; no Docker daemon, secrets, or
  credentials are baked into the image.

## Build

```bash
docker build --pull --no-cache -t jenkins:2.580.3 .
```

Always use `--pull --no-cache` (or purge the cached base image) when
rebuilding in Jenkins — otherwise a stale cached `jenkins/jenkins` base
is reused and plugin installation fails against it.

## Run

```bash
docker run -d --name jenkins -p 8080:8080 -p 50000:50000 \
  -v jenkins_home:/var/jenkins_home \
  jenkins:2.580.3
```

For Docker builds from Jenkins, either run a `docker:dind` sidecar or
mount the host Docker socket. Mounting `/var/run/docker.sock` gives
Jenkins root-equivalent access to the host — only do it on a dedicated
host, never on a multi-tenant machine.

## Updating

A scheduled GitHub Actions workflow (`.github/workflows/update-jenkins.yml`,
weekly) bumps `JENKINS_VERSION` to the latest LTS, refreshes `plugins.txt`,
verifies the image builds, and opens a PR — review and merge it, then rebuild
the Jenkins image with `--pull --no-cache`.

To do it manually:

```bash
./scripts/update-jenkins.sh --check   # report only, exit 1 if updates exist
./scripts/update-jenkins.sh           # apply core + plugin bumps
```
