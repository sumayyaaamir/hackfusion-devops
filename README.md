# HackFusion DevOps

A three-tier web application with a complete DevOps setup around it: containers,
Kubernetes, infrastructure as code, two CI/CD pipelines, browser tests, security
scans and monitoring.

The app is the registration portal of the HackFusion 2026 hackathon. Teams sign
up, organizers log in to see and manage them, and a status page shows whether
each tier is healthy.

![Architecture](docs/architecture.png)

| Tier | Technology | Folder |
| --- | --- | --- |
| Frontend | Nginx, HTML, CSS, JavaScript | `frontend/` |
| Backend | Python, Flask, Gunicorn | `backend/` |
| Database | PostgreSQL 17 | `database/` |

**Screens:** home, register team, organizer log in, teams dashboard, system status.

## Run it on your computer

You need Git and Docker with Compose.

```bash
git clone https://github.com/sumayyaaamir/hackfusion-devops.git
cd hackfusion-devops
cp .env.example .env        # then replace every "change-me"
docker compose up --build --detach --wait
```

Open http://localhost:8080. Log in with `ADMIN_USER` and `ADMIN_PASSWORD` from
your `.env`. `docker compose down` stops the app and keeps the data;
`docker compose down --volumes` deletes the data too.

## Run it on Kubernetes

```bash
minikube start
minikube addons enable metrics-server
ci/build.sh
minikube image load hackfusion/{frontend,backend,database}:local
k8s/deploy.sh
minikube service frontend --namespace hackfusion
```

`k8s/deploy.sh` creates the Secret with random passwords. Read the organizer
password with:

```bash
kubectl -n hackfusion get secret app-secrets -o jsonpath='{.data.ADMIN_PASSWORD}' | base64 --decode
```

`ci/k8s-demo.sh` shows scaling, self-healing and that data survives a deleted
database pod.

## Put it on a cloud server

Terraform creates the network, firewall rules and two servers. Ansible then sets
them up. Nothing is configured by hand. These steps work as they are in Oracle
Cloud Shell, which is already signed in.

```bash
ssh-keygen -t rsa -b 4096 -f ~/.ssh/hackfusion -N ''
cd terraform/oci
export TF_VAR_compartment_ocid="$OCI_TENANCY"
export TF_VAR_ssh_public_key="$(cat ~/.ssh/hackfusion.pub)"
export TF_VAR_admin_cidr="$(curl -s https://checkip.amazonaws.com)/32"
terraform init && terraform apply

cd ../../ansible
ansible-playbook site.yml --private-key ~/.ssh/hackfusion
```

Terraform prints the address of the app and of Grafana. The generated passwords
are in `ansible/credentials/`, which Git ignores. `terraform destroy` removes
everything again.

The default shape, `VM.Standard.E2.1.Micro`, is Oracle's Always Free size.
`terraform/aws/` holds the same setup for AWS with EC2 and ECS Fargate. It is
checked in the pipeline with a mocked account and has not been deployed.

## Pipelines

`.github/workflows/ci-cd.yml` runs on every push and pull request:

| Step | Tool | The pipeline stops when |
| --- | --- | --- |
| Unit tests | Pytest, PostgreSQL | a test fails or coverage is below 80% |
| Code scan | SonarQube | the quality gate fails |
| Infrastructure checks | Terraform, ansible-lint | the code is invalid |
| Build and image scan | Docker, Trivy | a critical vulnerability has a fix |
| Browser tests | Playwright, Selenium, Pylenium | a test fails |
| Publish (only `main`) | GitHub Container Registry | |
| Deploy (only `main`) | Minikube | a rollout or self-healing check fails |

The cloud server checks the registry every two minutes and updates itself, so no
server password is stored in GitHub.

`Jenkinsfile` runs the same scripts in Jenkins. See [jenkins/README.md](jenkins/README.md).
Results and pictures of the latest runs are on the
[`evidence`](../../tree/evidence) branch.

## Monitoring

Prometheus and Grafana live in `monitoring/` as a separate project with a server
of their own, so they keep working when the pipeline or the app fails.

```bash
# On Linux, first set METRICS_BIND=172.17.0.1 in .env and restart the app.
export GRAFANA_PASSWORD="$(openssl rand -hex 12)"
METRICS_BIND=172.17.0.1 docker compose --file monitoring/exporters.yml up --detach
docker compose --file monitoring/docker-compose.yml up --detach
```

Grafana is at http://localhost:3000 and Prometheus at http://localhost:9090.
Alerts: app down, database down, many failed requests, high CPU, high memory.

## Tests

```bash
ci/unit-tests.sh    # backend, against a real PostgreSQL
ci/ui-tests.sh      # browser tests, after ci/build.sh
ci/trivy.sh         # image and configuration scan
ci/sonar.sh         # code quality, starts a temporary SonarQube
ci/iac.sh           # Terraform and Ansible checks
```

All of them need Docker only.

## Branches

`main` is always deployable. Work happens on `feature/*` branches, is merged into
`dev` through a pull request, and `dev` is merged into `main` through another one.

## Known limits

- The cloud site uses HTTP because it has no domain name. Add a domain and a
  certificate before using it for real people's data.
- There is one organizer account, set through environment variables.
