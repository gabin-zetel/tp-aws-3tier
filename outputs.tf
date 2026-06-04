output "proxy_public_ip" {
  description = "IP publique du Reverse Proxy (accès HTTP + SSH)"
  value       = aws_instance.proxy.public_ip
}

output "app_private_ip" {
  description = "IP privée du serveur applicatif"
  value       = aws_instance.app.private_ip
}

output "db_private_ip" {
  description = "IP privée du serveur de base de données"
  value       = aws_instance.db.private_ip
}

output "ssh_key_path" {
  description = "Chemin de la clé privée SSH générée"
  value       = local_sensitive_file.private_key.filename
}

output "ssh_proxy_command" {
  description = "Commande pour se connecter au Reverse Proxy"
  value       = "ssh -i aws-key.pem ubuntu@${aws_instance.proxy.public_ip}"
}

output "web_url" {
  description = "URL de l'application (via le reverse proxy)"
  value       = "http://${aws_instance.proxy.public_ip}"
}
