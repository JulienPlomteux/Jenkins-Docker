ARG JENKINS_VERSION=2.580.3
FROM jenkins/jenkins:${JENKINS_VERSION}-jdk21

ARG JENKINS_VERSION
LABEL org.opencontainers.image.title="Jenkins (custom)" \
      org.opencontainers.image.description="Jenkins LTS on JDK 21 with Docker CLI and pinned plugins for freestyle + multibranch Docker builds" \
      org.opencontainers.image.source="https://github.com/JulienPlomteux/Jenkins-Docker" \
      org.opencontainers.image.version="${JENKINS_VERSION}"

USER root
RUN apt-get update && apt-get install -y --no-install-recommends lsb-release ca-certificates curl && \
    install -m 0755 -d /etc/apt/keyrings && \
    curl -fsSL https://download.docker.com/linux/debian/gpg -o /etc/apt/keyrings/docker.asc && \
    chmod a+r /etc/apt/keyrings/docker.asc && \
    echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] \
    https://download.docker.com/linux/debian $(. /etc/os-release && echo "$VERSION_CODENAME") stable" \
    | tee /etc/apt/sources.list.d/docker.list > /dev/null && \
    apt-get update && apt-get install -y --no-install-recommends docker-ce-cli && \
    apt-get clean && rm -rf /var/lib/apt/lists/*

USER jenkins
COPY --chown=jenkins:jenkins plugins.txt /usr/share/jenkins/ref/plugins.txt
RUN jenkins-plugin-cli --plugin-file /usr/share/jenkins/ref/plugins.txt \
    --jenkins-version="${JENKINS_VERSION}" \
    --latest=false
