resource "oci_core_vcn" "main" {
  compartment_id = var.compartment_ocid
  display_name   = "hackfusion-vcn"
  cidr_blocks    = [local.vcn_cidr]
  dns_label      = "hackfusion"
}

resource "oci_core_internet_gateway" "main" {
  compartment_id = var.compartment_ocid
  vcn_id         = oci_core_vcn.main.id
  display_name   = "hackfusion-igw"
}

resource "oci_core_route_table" "public" {
  compartment_id = var.compartment_ocid
  vcn_id         = oci_core_vcn.main.id
  display_name   = "hackfusion-public"

  route_rules {
    destination       = "0.0.0.0/0"
    network_entity_id = oci_core_internet_gateway.main.id
  }
}

# Outbound traffic only. What may come in is decided per server below.
resource "oci_core_security_list" "egress" {
  compartment_id = var.compartment_ocid
  vcn_id         = oci_core_vcn.main.id
  display_name   = "hackfusion-egress"

  egress_security_rules {
    destination = "0.0.0.0/0"
    protocol    = "all"
  }
}

resource "oci_core_subnet" "public" {
  compartment_id    = var.compartment_ocid
  vcn_id            = oci_core_vcn.main.id
  display_name      = "hackfusion-public"
  cidr_block        = local.subnet_cidr
  dns_label         = "public"
  route_table_id    = oci_core_route_table.public.id
  security_list_ids = [oci_core_security_list.egress.id]
}

resource "oci_core_network_security_group" "server" {
  for_each       = local.servers
  compartment_id = var.compartment_ocid
  vcn_id         = oci_core_vcn.main.id
  display_name   = "hackfusion-${each.key}"
}

resource "oci_core_network_security_group_security_rule" "ingress" {
  for_each                  = local.ingress
  network_security_group_id = oci_core_network_security_group.server[each.value.server].id
  description               = each.value.description
  direction                 = "INGRESS"
  protocol                  = "6" # TCP
  source                    = each.value.source
  source_type               = "CIDR_BLOCK"

  tcp_options {
    destination_port_range {
      min = each.value.port
      max = each.value.port
    }
  }
}
