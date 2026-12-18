resource "local_file" "backend_config" {
  filename = "${path.module}/../../backend.hcl"
  content  = <<-HCL
    bucket       = "${aws_s3_bucket.state.bucket}"
    region       = "${var.region}"
    use_lockfile = true
    encrypt      = true
  HCL
}
