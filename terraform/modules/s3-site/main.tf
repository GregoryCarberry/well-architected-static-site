terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

locals {
  site_bucket_name = var.site_bucket_name_override != "" ? var.site_bucket_name_override : "${var.project_name}-site-${var.account_id}"
  logs_bucket_name = "${var.project_name}-logs-${var.account_id}"
}

# Site bucket (private; served via CloudFront OAC)
resource "aws_s3_bucket" "site" {
  #checkov:skip=CKV2_AWS_61:Site-object lifecycle/recovery policy is intentionally deferred for owner decision.
  #checkov:skip=CKV_AWS_144:Cross-region replication is not required for this single-region portfolio site.
  #checkov:skip=CKV_AWS_145:SSE-S3 is the approved cost-conscious encryption choice.
  #checkov:skip=CKV2_AWS_62:Event notifications are not part of this static-site architecture.
  bucket = local.site_bucket_name
  tags   = var.tags
}

resource "aws_s3_bucket_public_access_block" "site" {
  bucket                  = aws_s3_bucket.site.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_ownership_controls" "site" {
  bucket = aws_s3_bucket.site.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_versioning" "site" {
  bucket = aws_s3_bucket.site.id
  versioning_configuration { status = "Enabled" }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "site" {
  bucket = aws_s3_bucket.site.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Logs bucket
resource "aws_s3_bucket" "logs" {
  #checkov:skip=CKV_AWS_21:Log-bucket versioning is disabled as a documented cost/retention trade-off.
  #checkov:skip=CKV_AWS_144:Cross-region replication is not required for short-retention logs.
  #checkov:skip=CKV_AWS_145:SSE-S3 is the approved cost-conscious encryption choice.
  #checkov:skip=CKV2_AWS_62:No event notifications are required for these retained logs.
  bucket = local.logs_bucket_name
  tags   = var.tags
}

resource "aws_s3_bucket_public_access_block" "logs" {
  bucket                  = aws_s3_bucket.logs.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_ownership_controls" "logs" {
  bucket = aws_s3_bucket.logs.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "logs" {
  bucket = aws_s3_bucket.logs.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Lifecycle for logs (tune as desired)
resource "aws_s3_bucket_lifecycle_configuration" "logs" {
  bucket = aws_s3_bucket.logs.id

  rule {
    id     = "expire-logs"
    status = "Enabled"

    filter { prefix = "cloudfront/" }

    expiration {
      days = 90
    }

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }

  rule {
    id     = "expire-waf-logs"
    status = "Enabled"

    filter { prefix = "waf/" }

    expiration {
      days = 30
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

# Server access logging for the site bucket (to logs bucket)
resource "aws_s3_bucket_logging" "site_to_logs" {
  bucket        = aws_s3_bucket.site.id
  target_bucket = aws_s3_bucket.logs.id
  target_prefix = "s3-access/"
}
