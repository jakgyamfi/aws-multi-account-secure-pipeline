resource "aws_s3_bucket" "this" {
  bucket = var.bucket_name
  tags   = merge(var.tags, { Name = var.bucket_name })
}

resource "aws_s3_bucket_public_access_block" "this" {
  bucket                  = aws_s3_bucket.this.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "this" {
  bucket = aws_s3_bucket.this.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Customer-managed KMS key per bucket: rotation on for auditability, 7-day
# delete window so an accidental destroy is recoverable. SSE-KMS with a CMK
# (rather than SSE-S3) gives key-level access control and CloudTrail auditing
# of key use -- appropriate for buckets holding tenant data.
resource "aws_kms_key" "this" {
  description             = "CMK for ${var.bucket_name}"
  enable_key_rotation     = true
  deletion_window_in_days = 7
  tags                    = merge(var.tags, { Name = "${var.bucket_name}-kms" })
}

resource "aws_s3_bucket_server_side_encryption_configuration" "this" {
  bucket = aws_s3_bucket.this.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.this.arn
    }
    # S3 caches a bucket-level data key instead of calling KMS per object,
    # collapsing per-request KMS cost to near-nothing.
    bucket_key_enabled = true
  }
}
