locals {
  # Each site has a map of alarms. flatten turns the lists inside a list into one list.
  site_alarms = flatten([
    for site, settings in local.sites : [
      for metric, limit in settings.alarms : {
        key    = "${site}-${metric}"
        site   = site
        metric = metric
        limit  = limit
      }
    ]
  ])

  alarms = merge(local.other_alarms, {
    for a in local.site_alarms : a.key => {
      description = "${a.metric} of ${a.site} is above ${a.limit}%"
      namespace   = "AWS/CloudFront"
      metric      = a.metric
      statistic   = "Average"
      comparison  = "GreaterThanThreshold"
      threshold   = a.limit
      dimensions = {
        DistributionId = aws_cloudfront_distribution.site[a.site].id
        Region         = "Global"
      }
    }
  })

  other_alarms = {
    web-unhealthy-servers = {
      description = "A web server is failing its health check"
      namespace   = "AWS/ApplicationELB"
      metric      = "UnHealthyHostCount"
      statistic   = "Maximum"
      comparison  = "GreaterThanThreshold"
      threshold   = 0
      dimensions = {
        LoadBalancer = local.infra.web_load_balancer.arn_suffix
        TargetGroup  = local.infra.web_load_balancer.target_group_arn_suffix
      }
    }
    failed-orders = {
      description = "An order failed too many times and needs a person"
      namespace   = "AWS/SQS"
      metric      = "ApproximateNumberOfMessagesVisible"
      statistic   = "Maximum"
      comparison  = "GreaterThanThreshold"
      threshold   = 0
      dimensions = {
        QueueName = local.infra.orders.failed_queue.name
      }
    }
    database-disk-low = {
      description = "The database has less than 2 GB of free disk"
      namespace   = "AWS/RDS"
      metric      = "FreeStorageSpace"
      statistic   = "Minimum"
      comparison  = "LessThanThreshold"
      threshold   = 2 * 1000 * 1000 * 1000
      dimensions = {
        DBInstanceIdentifier = local.infra.database.identifier
      }
    }
  }
}

resource "aws_cloudwatch_metric_alarm" "this" {
  for_each = local.alarms

  alarm_name          = "${local.name}-${each.key}"
  alarm_description   = each.value.description
  namespace           = each.value.namespace
  metric_name         = each.value.metric
  dimensions          = each.value.dimensions
  statistic           = each.value.statistic
  comparison_operator = each.value.comparison
  threshold           = each.value.threshold
  period              = 60
  evaluation_periods  = 3
  treat_missing_data  = "notBreaching"

  alarm_actions = [aws_sns_topic.alerts.arn]
  ok_actions    = [aws_sns_topic.alerts.arn]
}

resource "aws_cloudwatch_dashboard" "this" {
  dashboard_name = local.name

  dashboard_body = jsonencode({
    widgets = [
      for i, name in keys(local.alarms) : {
        type   = "metric"
        x      = (i % 3) * 8
        y      = floor(i / 3) * 6
        width  = 8
        height = 6
        properties = {
          title  = local.alarms[name].description
          region = "us-east-1"
          stat   = local.alarms[name].statistic
          period = 60
          metrics = [concat(
            [local.alarms[name].namespace, local.alarms[name].metric],
            flatten([for k, v in local.alarms[name].dimensions : [k, v]]),
          )]
        }
      }
    ]
  })
}

resource "aws_sns_topic" "alerts" {
  name = "${local.name}-alerts"
}

resource "aws_sns_topic_subscription" "email" {
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email
}
