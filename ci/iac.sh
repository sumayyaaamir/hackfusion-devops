#!/usr/bin/env bash
# Check the Terraform and Ansible code. No cloud account is needed.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p test-results

# Work on a copy inside the container, so nothing is left in the repository.
check_terraform() {
  docker run --rm -v "$PWD/terraform:/code:ro" --entrypoint sh hashicorp/terraform:1.13 -ec "
    cp -r /code/$1 /tmp/work && cd /tmp/work
    terraform fmt -check -recursive
    terraform init -backend=false -input=false -no-color >/dev/null
    terraform validate -no-color
    $2"
}
{
  echo "== Terraform: Oracle Cloud"
  check_terraform oci true
  echo "== Terraform: AWS, planned against a mocked account"
  check_terraform aws "terraform test -no-color"
  echo "== Ansible"
  docker run --rm -v "$PWD:/repo:ro" -w /repo/ansible -e PYTHONWARNINGS=ignore \
    -e ANSIBLE_DEPRECATION_WARNINGS=false python:3.13-slim sh -ec '
      (apt-get -qq update && apt-get -qq install -y git) >/dev/null 2>&1
      pip install -q --root-user-action=ignore --disable-pip-version-check ansible-lint==26.11.1
      printf "[app]\nlocalhost\n[monitoring]\nlocalhost\n" > /tmp/hosts
      ansible-playbook -i /tmp/hosts site.yml --syntax-check
      ansible-lint --offline site.yml'
} 2>&1 | tee test-results/iac.txt
