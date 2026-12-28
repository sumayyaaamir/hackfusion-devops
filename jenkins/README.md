# Jenkins

Jenkins is configured from code (`casc.yaml`), including the pipeline job.

```bash
export JENKINS_ADMIN_PASSWORD="$(openssl rand -hex 12)"; echo "$JENKINS_ADMIN_PASSWORD"
docker compose up --detach --build
```

Open http://localhost:8090, log in as `admin` and run the `hackfusion` job.
It also starts by itself: Jenkins checks the repository every five minutes, and
a GitHub webhook to `http://<server>:8090/github-webhook/` starts it at once.

**Pushing images.** Add a username and password credential called `registry`,
and set the global environment variable `PUSH_REGISTRY`, for example
`docker.io/<user>`. Without them the push stage is skipped.

Whoever can edit a job controls the host's Docker, so keep Jenkins private.
