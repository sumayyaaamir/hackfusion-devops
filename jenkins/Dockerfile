FROM jenkins/jenkins:lts-jdk21

USER root
COPY --from=docker:28-cli /usr/local/bin/docker /usr/local/bin/docker
COPY --from=docker:28-cli /usr/local/libexec/docker/cli-plugins /usr/local/libexec/docker/cli-plugins
RUN apt-get update && apt-get install -y --no-install-recommends python3 openssl && rm -rf /var/lib/apt/lists/*

RUN jenkins-plugin-cli --plugins \
  workflow-aggregator git github configuration-as-code job-dsl \
  credentials-binding junit timestamper pipeline-graph-view
COPY casc.yaml /usr/share/jenkins/casc.yaml
