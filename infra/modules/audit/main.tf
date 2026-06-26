resource "random_id" "suffix" {
  byte_length = 4
}

resource "aws_s3_bucket" "audit" {
  bucket              = "${var.name}-audit-${random_id.suffix.hex}"
  object_lock_enabled = var.object_lock_enable

  tags = merge(var.tags, {
    Component = "audit"
  })
}

resource "aws_s3_bucket_versioning" "audit" {
  bucket = aws_s3_bucket.audit.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "audit" {
  bucket = aws_s3_bucket.audit.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "audit" {
  bucket = aws_s3_bucket.audit.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Object Lock must be enabled when the bucket is created.
resource "aws_s3_bucket_object_lock_configuration" "audit" {
  count  = var.object_lock_enable ? 1 : 0
  bucket = aws_s3_bucket.audit.id

  rule {
    default_retention {
      mode = "GOVERNANCE"
      days = 90
    }
  }
}
