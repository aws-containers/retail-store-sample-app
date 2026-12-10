variable "enable_jenkins" {
  type    = bool
  default = false
}

variable "my_ip_cidr" {
  type    = string
  default = "127.0.0.1/32"
}

variable "ssh_public_key" {
  type    = string
  default = ""
}

variable "github_hook_cidrs" {
  type    = list(string)
  default = []
}

data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

resource "aws_key_pair" "jenkins" {
  count      = var.enable_jenkins ? 1 : 0
  key_name   = "shopops-jenkins"
  public_key = var.ssh_public_key
}

resource "aws_security_group" "jenkins" {
  count       = var.enable_jenkins ? 1 : 0
  name        = "shopops-jenkins"
  description = "Jenkins: SSH and UI from the team only"
  vpc_id      = aws_vpc.main.id

  ingress {
    description = "SSH from team"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.my_ip_cidr]
  }

  ingress {
    description = "Jenkins UI from team and GitHub webhooks"
    from_port   = 8080
    to_port     = 8080
    protocol    = "tcp"
    cidr_blocks = concat([var.my_ip_cidr], var.github_hook_cidrs)
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_instance" "jenkins" {
  count                  = var.enable_jenkins ? 1 : 0
  ami                    = data.aws_ssm_parameter.al2023.value
  instance_type          = "t3.small"
  subnet_id              = aws_subnet.public[0].id
  vpc_security_group_ids = [aws_security_group.jenkins[0].id]
  key_name               = aws_key_pair.jenkins[0].key_name
  iam_instance_profile   = "LabInstanceProfile"
  user_data              = file("${path.module}/jenkins-userdata.sh")

  root_block_device {
    volume_size = 20
    volume_type = "gp3"
  }

  tags = {
    Name = "shopops-jenkins"
  }
}

output "jenkins_url" {
  value = var.enable_jenkins ? "http://${aws_instance.jenkins[0].public_ip}:8080" : "jenkins disabled"
}