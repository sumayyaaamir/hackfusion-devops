output "app_url" {
  value = "http://${oci_core_instance.server["app"].public_ip}"
}

output "grafana_url" {
  value = "http://${oci_core_instance.server["monitoring"].public_ip}:3000"
}
