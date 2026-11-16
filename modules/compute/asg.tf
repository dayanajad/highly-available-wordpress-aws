# Latest Amazon Linux 2023 AMI (public SSM parameter).
data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

resource "aws_launch_template" "app" {
  name_prefix   = "${var.name_prefix}-lt-"
  image_id      = data.aws_ssm_parameter.al2023.value
  instance_type = var.instance_type

  iam_instance_profile {
    name = var.instance_profile_name
  }

  vpc_security_group_ids = [var.app_sg_id]

  # Require IMDSv2.
  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  block_device_mappings {
    device_name = "/dev/xvda"
    ebs {
      volume_size = 20
      volume_type = "gp3"
      encrypted   = true
    }
  }

  # Bootstraps WordPress on first boot.
  user_data = base64encode(templatefile("${path.module}/templates/user_data.sh.tpl", {
    aws_region          = var.aws_region
    db_host             = var.db_host
    db_name             = var.db_name
    db_secret_arn       = var.db_secret_arn
    wp_salts_secret_arn = var.wp_salts_secret_arn
    site_url            = var.site_url
  }))

  tag_specifications {
    resource_type = "instance"
    tags          = { Name = "${var.name_prefix}-wordpress" }
  }
}

resource "aws_autoscaling_group" "app" {
  name                = "${var.name_prefix}-asg"
  min_size            = var.asg_min_size # 2 or more for high availability
  max_size            = var.asg_max_size # requirement: maximum 4
  desired_capacity    = var.asg_desired_capacity
  vpc_zone_identifier = var.app_subnet_ids
  target_group_arns   = [aws_lb_target_group.app.arn]

  # Replace instances that fail the ALB health check.
  health_check_type         = "ELB"
  health_check_grace_period = 600 # first-boot install time

  launch_template {
    id      = aws_launch_template.app.id
    version = aws_launch_template.app.latest_version
  }

  instance_refresh {
    strategy = "Rolling"
    preferences {
      min_healthy_percentage = 50
    }
  }

  tag {
    key                 = "Name"
    value               = "${var.name_prefix}-wordpress"
    propagate_at_launch = true
  }

  # The autoscaler manages the live instance count.
  lifecycle {
    ignore_changes = [desired_capacity]
  }
}

# Scaling policies and alarms. CPU is evaluated in 5-minute periods,
# so a 30-minute window is 6 consecutive periods.
locals {
  alarm_period      = 300
  evaluation_period = var.scaling_window_minutes / 5
}

resource "aws_autoscaling_policy" "scale_up" {
  name                   = "${var.name_prefix}-scale-up"
  autoscaling_group_name = aws_autoscaling_group.app.name
  adjustment_type        = "ChangeInCapacity"
  scaling_adjustment     = 1
  cooldown               = 300
}

resource "aws_autoscaling_policy" "scale_down" {
  name                   = "${var.name_prefix}-scale-down"
  autoscaling_group_name = aws_autoscaling_group.app.name
  adjustment_type        = "ChangeInCapacity"
  scaling_adjustment     = -1
  cooldown               = 300
}

resource "aws_cloudwatch_metric_alarm" "cpu_high" {
  alarm_name          = "${var.name_prefix}-cpu-high"
  alarm_description   = "Average CPU above ${var.scale_up_cpu_threshold}% for ${var.scaling_window_minutes} minutes -> add a server"
  namespace           = "AWS/EC2"
  metric_name         = "CPUUtilization"
  statistic           = "Average"
  period              = local.alarm_period
  evaluation_periods  = local.evaluation_period
  threshold           = var.scale_up_cpu_threshold
  comparison_operator = "GreaterThanThreshold"
  alarm_actions       = [aws_autoscaling_policy.scale_up.arn]

  dimensions = {
    AutoScalingGroupName = aws_autoscaling_group.app.name
  }
}

resource "aws_cloudwatch_metric_alarm" "cpu_low" {
  alarm_name          = "${var.name_prefix}-cpu-low"
  alarm_description   = "Average CPU below ${var.scale_down_cpu_threshold}% for ${var.scaling_window_minutes} minutes -> remove a server"
  namespace           = "AWS/EC2"
  metric_name         = "CPUUtilization"
  statistic           = "Average"
  period              = local.alarm_period
  evaluation_periods  = local.evaluation_period
  threshold           = var.scale_down_cpu_threshold
  comparison_operator = "LessThanThreshold"
  alarm_actions       = [aws_autoscaling_policy.scale_down.arn]

  dimensions = {
    AutoScalingGroupName = aws_autoscaling_group.app.name
  }
}
