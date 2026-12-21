# KodeKloud AWS Playground template

Run Terraform against the [KodeKloud AWS Playground](https://kodekloud.com/playgrounds/playground-aws) safely, with remote state already set up.

## Use it

1. Start an AWS Playground session.
2. `./session.sh` and paste the credentials and the time left on the timer.
3. `./scripts/deploy.sh`
4. `./scripts/teardown.sh` before the timer runs out.

Needs Terraform 1.10+, the AWS CLI and bash.

## What's in it

- `session.sh` opens a shell with only the playground credentials, so your real AWS keys can't be used, and shows the time left in the prompt.
- `stacks/00-remote-state` makes the S3 state bucket and writes `backend.hcl`.
- `stacks/01-tf-example` is an example stack using that bucket as its backend.

To add a stack, copy `01-tf-example` to a new numbered folder and change its backend `key`.

Only `us-east-1`, `us-east-2` and `us-west-2` work. Other limits are on the [playground page](https://kodekloud.com/playgrounds/playground-aws).

MaintainedMaintainedMaintainedMaIT licence.
