terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source                = "hashicorp/aws"
      version               = ">= 5.0"
      configuration_aliases = [aws.global]
    }
  }
}

# ------------------------------------------------------------
# WAFv2 (CloudFront scope) + Firehose -> S3 (all in us-east-1)
# ------------------------------------------------------------

data "aws_caller_identity" "current" {
  provider = aws.global
}

# -----------------
# WAF logs bucket (us-east-1)
# -----------------
resource "aws_s3_bucket" "waf_logs" {
  #checkov:skip=CKV_AWS_18:Recursive access logging for the WAF log sink is intentionally avoided.
  #checkov:skip=CKV_AWS_21:WAF-log versioning is disabled as a documented cost/retention trade-off.
  #checkov:skip=CKV_AWS_144:Cross-region replication is not required for short-retention WAF logs.
  #checkov:skip=CKV_AWS_145:SSE-S3 is the approved cost-conscious encryption choice.
  #checkov:skip=CKV2_AWS_62:No event notifications are required for this log sink.
  provider = aws.global
  bucket   = "waf-logs-${data.aws_caller_identity.current.account_id}-use1"
  tags     = var.tags
}

resource "aws_s3_bucket_public_access_block" "waf_logs" {
  provider                = aws.global
  bucket                  = aws_s3_bucket.waf_logs.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_ownership_controls" "waf_logs" {
  provider = aws.global
  bucket   = aws_s3_bucket.waf_logs.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "waf_logs" {
  provider = aws.global
  bucket   = aws_s3_bucket.waf_logs.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "waf_logs" {
  provider = aws.global
  bucket   = aws_s3_bucket.waf_logs.id

  rule {
    id     = "expire-waf-logs"
    status = "Enabled"
    filter {
      prefix = var.logs_prefix
    }
    expiration {
      days = 90
    }

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }

  rule {
    id     = "abort-incomplete-multipart-uploads"
    status = "Enabled"

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}

# -----------------
# WAFv2 Web ACL (CloudFront scope)
# -----------------
resource "aws_wafv2_web_acl" "this" {
  #checkov:skip=CKV_AWS_174:Default CloudFront certificates use AWS-selected TLS policy; custom certificates use TLSv1.2_2021 below.
  #checkov:skip=CKV_AWS_374:Geo restriction is intentionally disabled for this portfolio demonstration.
  #checkov:skip=CKV_AWS_310:Single-origin operation is intentional for this cost-conscious static site.
  provider    = aws.global
  name        = "waf-global-cloudfront"
  description = "Global WAF - CloudFront scope"
  scope       = "CLOUDFRONT"

  default_action {
    allow {}
  }

  visibility_config {
    cloudwatch_metrics_enabled = true
    metric_name                = "waf-global"
    sampled_requests_enabled   = true
  }

  rule {
    name     = "AWS-CommonRuleSet"
    priority = 1

    statement {
      managed_rule_group_statement {
        name        = "AWSManagedRulesCommonRuleSet"
        vendor_name = "AWS"
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "common"
      sampled_requests_enabled   = true
    }

    override_action {
      none {}
    }
  }

  rule {
    name     = "AWS-AmazonIpReputationList"
    priority = 2

    statement {
      managed_rule_group_statement {
        name        = "AWSManagedRulesAmazonIpReputationList"
        vendor_name = "AWS"
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "iprep"
      sampled_requests_enabled   = true
    }

    override_action {
      none {}
    }
  }

  rule {
    name     = "AWS-BotControl"
    priority = 3

    statement {
      managed_rule_group_statement {
        name        = "AWSManagedRulesBotControlRuleSet"
        vendor_name = "AWS"
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "bot"
      sampled_requests_enabled   = true
    }

    override_action {
      none {}
    }
  }

  rule {
    name     = "AWS-KnownBadInputs"
    priority = 4

    statement {
      managed_rule_group_statement {
        name        = "AWSManagedRulesKnownBadInputsRuleSet"
        vendor_name = "AWS"
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "known-bad-inputs"
      sampled_requests_enabled   = true
    }

    override_action {
      none {}
    }
  }

  tags = var.tags
}

# -----------------
# Firehose role & policy (us-east-1)
# -----------------
data "aws_iam_policy_document" "firehose_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["firehose.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "firehose" {
  provider           = aws.global
  name               = "waf-firehose-role"
  assume_role_policy = data.aws_iam_policy_document.firehose_assume.json
  tags               = var.tags
}

data "aws_iam_policy_document" "firehose_policy" {
  statement {
    sid = "S3WriteAccessForFirehose"
    actions = [
      "s3:AbortMultipartUpload",
      "s3:GetBucketLocation",
      "s3:GetObject",
      "s3:ListBucket",
      "s3:ListBucketMultipartUploads",
      "s3:PutObject",
      "s3:PutObjectAcl"
    ]
    resources = [
      aws_s3_bucket.waf_logs.arn,
      "${aws_s3_bucket.waf_logs.arn}/*"
    ]
  }
}

resource "aws_iam_policy" "firehose" {
  provider = aws.global
  name     = "waf-firehose-policy"
  policy   = data.aws_iam_policy_document.firehose_policy.json
}

resource "aws_iam_role_policy_attachment" "firehose_attach" {
  provider   = aws.global
  role       = aws_iam_role.firehose.name
  policy_arn = aws_iam_policy.firehose.arn
}

# -----------------
# Firehose -> S3 (us-east-1)
# -----------------
resource "aws_kinesis_firehose_delivery_stream" "waf_logs" {
  #checkov:skip=CKV_AWS_241:AWS-owned Firehose encryption is the approved choice; a customer-managed CMK would add cost and administration.
  provider    = aws.global
  name        = "aws-waf-logs-${aws_wafv2_web_acl.this.name}"
  destination = "extended_s3"

  extended_s3_configuration {
    role_arn           = aws_iam_role.firehose.arn
    bucket_arn         = aws_s3_bucket.waf_logs.arn
    prefix             = var.logs_prefix
    buffering_interval = 300
    buffering_size     = 5
    compression_format = "GZIP"
  }

  server_side_encryption {
    enabled  = true
    key_type = "AWS_OWNED_CMK"
  }

  tags = var.tags
}

# -----------------
# Attach WAF logging to Firehose
# -----------------
resource "aws_wafv2_web_acl_logging_configuration" "this" {
  provider                = aws.global
  resource_arn            = aws_wafv2_web_acl.this.arn
  log_destination_configs = [aws_kinesis_firehose_delivery_stream.waf_logs.arn]

  depends_on = [
    aws_kinesis_firehose_delivery_stream.waf_logs
  ]
}
