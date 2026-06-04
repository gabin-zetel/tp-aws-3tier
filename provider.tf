provider "aws" {
  region = var.region

  # Les identifiants sont lus depuis les variables d'environnement
  # (AWS_ACCESS_KEY_ID, AWS_SECRET_ACCESS_KEY, AWS_SESSION_TOKEN)
  # fournies par AWS Academy. Aucun secret n'est stocké dans le code.
}
