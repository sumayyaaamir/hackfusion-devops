locals {
  vcn_cidr    = "10.20.0.0/16"
  subnet_cidr = "10.20.1.0/24"

  # Monitoring has a server of its own, so it keeps working when the
  # application server or the pipeline has a problem.
  servers = toset(["app", "monitoring"])

  ingress = {
    app_ssh        = { server = "app", port = 22, source = var.admin_cidr, description = "SSH for Ansible" }
    app_http       = { server = "app", port = 80, source = "0.0.0.0/0", description = "The website" }
    app_metrics    = { server = "app", port = 5000, source = local.subnet_cidr, description = "Backend metrics for Prometheus" }
    app_node       = { server = "app", port = 9100, source = local.subnet_cidr, description = "Server metrics for Prometheus" }
    app_containers = { server = "app", port = 8081, source = local.subnet_cidr, description = "Container metrics for Prometheus" }
    mon_ssh        = { server = "monitoring", port = 22, source = var.admin_cidr, description = "SSH for Ansible" }
    mon_grafana    = { server = "monitoring", port = 3000, source = "0.0.0.0/0", description = "Grafana" }
  }
}

data "oci_identity_availability_domains" "all" {
  compartment_id = var.compartment_ocid
}

data "oci_core_images" "ubuntu" {
  compartment_id           = var.compartment_ocid
  operating_system         = "Canonical Ubuntu"
  operating_system_version = "24.04"
  shape                    = var.shape
  sort_by                  = "TIMECREATED"
  sort_order               = "DESC"
}

resource "oci_core_instance" "server" {
  for_each            = local.servers
  compartment_id      = var.compartment_ocid
  availability_domain = data.oci_identity_availability_domains.all.availability_domains[0].name
  display_name        = "hackfusion-${each.key}"
  shape               = var.shape

  source_details {
    source_type = "image"
    source_id   = data.oci_core_images.ubuntu.images[0].id
  }

  create_vnic_details {
    subnet_id        = oci_core_subnet.public.id
    assign_public_ip = true
    hostname_label   = each.key
    nsg_ids          = [oci_core_network_security_group.server[each.key].id]
  }

  metadata = {
    ssh_authorized_keys = var.ssh_public_key
  }

  lifecycle {
    # A newer Ubuntu image must not replace a running server.
    ignore_changes = [source_details[0].source_id]
  }
}

# Terraform hands the new addresses to Ansible.
resource "local_file" "inventory" {
  filename        = "${path.module}/../../ansible/inventory/oci.ini"
  file_permission = "0600"
  content = templatefile("${path.module}/inventory.tftpl", {
    servers = {
      for name, server in oci_core_instance.server :
      name => { public_ip = server.public_ip, private_ip = server.private_ip }
    }
  })
}
