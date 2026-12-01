output "load_balancer_ip" {
  value       = google_compute_global_address.lb_ip.address
  description = "Point your arindamsengupta.com DNS A record to this IP address"
}