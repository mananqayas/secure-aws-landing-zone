resource "aws_db_subnet_group" "rds_subnet_group" {
  name        = "workload-${var.is_prod ? "prod" : "dev"}-rds-subnet-group"
  description = "Private subnets for ${var.is_prod ? "prod" : "dev"} RDS instance"
  subnet_ids  = var.private_subnet_ids

  tags = {
    Name = "workload-${var.is_prod ? "prod" : "dev"}-private-db-subnet-group"
  }
}


resource "aws_db_instance" "db" {
  identifier                  = "workload-${var.is_prod ? "prod" : "dev"}-db-instance"
  engine                      = "postgres"
  engine_version              = "16.15"
  allocated_storage           = 30
  db_name                     = "${var.is_prod ? "prod" : "dev"}_db"
  username                    = "db_user"
  instance_class              = "db.t4g.micro"
  storage_encrypted           = true
  kms_key_id                  = var.kms_key_arn
  multi_az                    = false
  deletion_protection         = var.deletion_protection
  final_snapshot_identifier   = var.final_snapshot_identifier
  backup_retention_period     = var.backup_retention_period
  manage_master_user_password = true
  skip_final_snapshot         = var.skip_final_snapshot
  publicly_accessible         = false
  vpc_security_group_ids      = [aws_security_group.rds_sg.id]
  db_subnet_group_name        = aws_db_subnet_group.rds_subnet_group.name
}
