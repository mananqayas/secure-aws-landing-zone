data "aws_ssm_parameter" "al2023_ami" {

  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"

}
resource "aws_instance" "private_instance" {
  depends_on                  = [aws_db_instance.db]
  associate_public_ip_address = false
  ami                         = data.aws_ssm_parameter.al2023_ami.value
  vpc_security_group_ids      = [aws_security_group.instance_sg.id]
  subnet_id                   = var.private_subnet_ids[0]
  instance_type               = "t3.micro"
  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }
  root_block_device {
    delete_on_termination = true
    volume_type           = "gp3"
    volume_size           = 30
    encrypted             = true
    kms_key_id            = var.kms_key_arn
  }
  tags = {
    Name = "private-service-instance"
  }
  user_data_base64 = base64gzip(templatefile("${path.module}/user_data.sh", {
    key_arn = aws_db_instance.db.master_user_secret[0].secret_arn
    db_host = aws_db_instance.db.address
    db_name = aws_db_instance.db.db_name
  }))
  user_data_replace_on_change = true
  iam_instance_profile        = aws_iam_instance_profile.instance_profile.name

}

resource "aws_iam_role" "instance_profile_role" {
  name                 = "terraform-workload"
  permissions_boundary = var.boundary_policy
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = "sts:AssumeRole"
      Principal = {
        Service = "ec2.amazonaws.com"
      }
    }]
  })
}

data "aws_iam_policy_document" "instance_profile_policy" {
  statement {
    sid       = "AllowSecretsRead"
    effect    = "Allow"
    actions   = ["secretsmanager:GetSecretValue"]
    resources = [aws_db_instance.db.master_user_secret[0].secret_arn]

  }
}

resource "aws_iam_policy" "instance_secrets_read" {
  name   = "terraform-workload-secrets"
  policy = data.aws_iam_policy_document.instance_profile_policy.json
}
resource "aws_iam_role_policy_attachment" "instance_role_policy_attachment" {

  role       = aws_iam_role.instance_profile_role.name
  policy_arn = aws_iam_policy.instance_secrets_read.arn

}

resource "aws_iam_instance_profile" "instance_profile" {
  name = "terraform-workload"
  role = aws_iam_role.instance_profile_role.name

}

