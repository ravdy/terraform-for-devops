output "connection" {
  description = "Connection details. The password is not here, only the place it is kept."
  value = {
    identifier = aws_db_instance.this.identifier
    host       = aws_db_instance.this.address
    port       = aws_db_instance.this.port
    name       = aws_db_instance.this.db_name
    username   = aws_db_instance.this.username
    secret_arn = aws_secretsmanager_secret_version.db.secret_arn
  }
}
