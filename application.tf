data "aws_vpc" "vpc" {
  filter {
    name   = "tag:Name"
    values = ["cmtr-6pajwelx-vpc"]
  }
}

data "aws_subnet" "public_a" {
  vpc_id     = data.aws_vpc.vpc.id
  cidr_block = "10.0.1.0/24"
}

data "aws_subnet" "public_b" {
  vpc_id     = data.aws_vpc.vpc.id
  cidr_block = "10.0.3.0/24"
}

data "aws_security_group" "ec2_sg" {
  name = "cmtr-6pajwelx-ec2_sg"
}

data "aws_security_group" "http_sg" {
  name = "cmtr-6pajwelx-http_sg"
}

data "aws_security_group" "sglb" {
  name = "cmtr-6pajwelx-sglb"
}

data "aws_ami" "amazon_linux_2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-*-kernel-*-x86_64"]
  }
}

resource "aws_launch_template" "launch_template" {
  name = "cmtr-6pajwelx-template"

  iam_instance_profile {
    name = "cmtr-6pajwelx-instance_profile"
  }

  image_id      = data.aws_ami.amazon_linux_2023.id
  instance_type = "t3.micro"
  key_name      = "cmtr-6pajwelx-keypair"

  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "optional"
  }

  network_interfaces {
    associate_public_ip_address = true
    delete_on_termination       = true
    security_groups = [
      data.aws_security_group.ec2_sg.id,
      data.aws_security_group.http_sg.id
    ]
  }

  tag_specifications {
    resource_type = "instance"

    tags = {
      Name      = "cmtr-6pajwelx-template"
      Terraform = true
      Project   = "cmtr-6pajwelx"
    }
  }

  user_data = filebase64("${path.module}/user_data_script.sh")
}

resource "aws_lb_target_group" "target_group" {
  name     = "cmtr-6pajwelx-tg"
  port     = 80
  protocol = "HTTP"
  vpc_id   = data.aws_vpc.vpc.id

  health_check {
    enabled             = true
    healthy_threshold   = 2
    unhealthy_threshold = 2
    timeout             = 5
    interval            = 30
  }

  tags = {
    Terraform = true
    Project   = "cmtr-6pajwelx"
  }
}

resource "aws_lb" "app_lb" {
  name               = "cmtr-6pajwelx-loadbalancer"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [data.aws_security_group.sglb.id]
  subnets            = [data.aws_subnet.public_a.id, data.aws_subnet.public_b.id]

  tags = {
    Terraform = true
    Project   = "cmtr-6pajwelx"
  }
}

resource "aws_lb_listener" "listener" {
  load_balancer_arn = aws_lb.app_lb.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.target_group.arn
  }
}

resource "aws_autoscaling_group" "autoscaling_group" {
  name                = "cmtr-6pajwelx-asg"
  desired_capacity    = 2
  max_size            = 2
  min_size            = 1
  vpc_zone_identifier = [data.aws_subnet.public_a.id, data.aws_subnet.public_b.id]

  launch_template {
    id      = aws_launch_template.launch_template.id
    version = "$Latest"
  }

  lifecycle {
    ignore_changes = [load_balancers, target_group_arns]
  }

  tag {
    key                 = "Name"
    value               = "cmtr-6pajwelx-asg"
    propagate_at_launch = true
  }

  tag {
    key                 = "Terraform"
    value               = true
    propagate_at_launch = true
  }

  tag {
    key                 = "Project"
    value               = "cmtr-6pajwelx"
    propagate_at_launch = true
  }
}

resource "aws_autoscaling_attachment" "asg_attachment" {
  autoscaling_group_name = aws_autoscaling_group.autoscaling_group.id
  lb_target_group_arn    = aws_lb_target_group.target_group.arn
}
