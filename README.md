# Terraform on AWS: VPC, EC2, and S3

Infrastructure as Code on AWS. One `terraform apply` builds a small network, a web server that runs my Flask container, and a locked-down S3 bucket. One `terraform destroy` removes it all.

The container image comes from my [Jenkins pipeline project](https://github.com/nileshkatalkar/jenkins-pipeline-demo), and the same Terraform workflow was practised first in [terraform-docker-demo](https://github.com/nileshkatalkar/terraform-docker-demo).

## Architecture

```mermaid
flowchart TB
    U[Internet users] -->|HTTP 80| IGW[Internet gateway]
    subgraph VPC ["VPC 10.0.0.0/16"]
        IGW --> RT[Public route table<br/>0.0.0.0/0 to IGW]
        RT --> SN
        subgraph SN ["Public subnet 10.0.1.0/24"]
            EC2["EC2 instance<br/>Amazon Linux 2023 + Docker<br/>runs the Flask container"]
            SG{{"Security group<br/>HTTP 80 open, SSH closed by default"}}
            SG --- EC2
        end
    end
    S3[("S3 bucket<br/>private, versioned, encrypted")]
```

## Resources created (12)

| Resource | Purpose |
|----------|---------|
| `aws_vpc` | Private network `10.0.0.0/16` with DNS enabled |
| `aws_internet_gateway` | Connects the VPC to the internet |
| `aws_subnet` | Public subnet `10.0.1.0/24` in the first availability zone |
| `aws_route_table` and association | Sends internet-bound traffic through the gateway |
| `aws_security_group` | Allows HTTP from anywhere; SSH only if you list addresses in `ssh_cidr` |
| `aws_instance` | Amazon Linux 2023 server; the startup script installs Docker and runs the Flask image |
| `random_id` | Random suffix so the S3 bucket name is globally unique |
| `aws_s3_bucket` | Bucket for artifacts |
| `aws_s3_bucket_public_access_block` | Blocks all public access |
| `aws_s3_bucket_versioning` | Keeps previous versions of objects |
| `aws_s3_bucket_server_side_encryption_configuration` | Encrypts objects at rest (AES-256) |

## Security choices

- **SSH is closed by default.** The server needs no SSH to run. If you need it, list your own address in `ssh_cidr` (a single IP as `/32`), never `0.0.0.0/0`.
- **IMDSv2 required** on the instance, which blocks a common credential-theft technique.
- **Encrypted root volume** (gp3).
- **S3 is private**: public access blocked, versioning on, encryption on.
- **No credentials in the code.** AWS keys live in `~/.aws/credentials` (created by `aws configure`), and `.gitignore` excludes state files, `*.tfvars`, `.env`, and `*.pem`.

## Project structure

```
terraform-aws-infra/
├── versions.tf               # Terraform and provider versions, default tags
├── variables.tf              # Inputs with defaults and validation
├── main.tf                   # VPC, security group, EC2, S3
├── outputs.tf                # IDs, public IP, app URL, bucket name
├── terraform.tfvars.example  # Template for your own values
├── .gitignore
├── docs/                     # Screenshots used in this README
└── README.md
```

## Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `aws_region` | `ap-south-1` | Region (Mumbai) |
| `project_name` | `devops-lab` | Lowercase name used in resource names and tags |
| `vpc_cidr` | `10.0.0.0/16` | VPC address range |
| `public_subnet_cidr` | `10.0.1.0/24` | Subnet address range |
| `instance_type` | `t3.micro` | Check Free Tier eligibility for your account |
| `docker_image` | `nileshkatalkar/jenkins-flask-app:latest` | Public image to run |
| `ssh_cidr` | `[]` | Addresses allowed to SSH (empty means closed) |
| `key_name` | `null` | Existing key pair, only needed if SSH is opened |

## Prerequisites

1. **An AWS account** with a **billing alert** set up first (Billing > Budgets, for example $5 with an email alert).
2. **An IAM user** for Terraform (not the root account) with programmatic access. For a personal lab, `AdministratorAccess` is acceptable; a least-privilege policy is a good improvement.
3. **AWS CLI** configured with that user:
   ```bash
   aws configure          # access key, secret key, region ap-south-1, output json
   aws sts get-caller-identity
   ```
4. **Terraform** 1.5 or newer: `terraform -version`.
5. The Docker image must be **public** on Docker Hub, so the instance can pull it without logging in.

Never paste access keys into any file in this repository.

## Run it

```bash
git clone https://github.com/nileshkatalkar/terraform-aws-infra.git
cd terraform-aws-infra

terraform init
terraform fmt
terraform validate
terraform plan
terraform apply
```

- `plan` should report **12 to add**. Read it before you apply.
- Type `yes` at the `apply` prompt.
- Wait 1 to 2 minutes after `apply`: the instance needs time to install Docker and start the container.
- Open the `app_url` output in a browser. You should see the Flask app's JSON message.

## Verify

```bash
terraform output
curl "$(terraform output -raw app_url)"
```

In the AWS console, check the VPC, the EC2 instance (state **running**), the security group rules, and the S3 bucket (**Block all public access** is on).

## Clean up (important)

```bash
terraform destroy
```

Type `yes`, then confirm in the AWS console that the EC2 instance, VPC, and S3 bucket are gone. Leftover resources can cost money. Take your screenshots **before** destroying.

## Screenshots

<!-- Save your screenshots in the docs/ folder with these names -->

**`terraform plan`: 12 resources to add**

![Terraform plan](docs/terraform-plan.png)

**`terraform apply`: complete, with outputs**

![Terraform apply](docs/terraform-apply.png)

**App running at the EC2 public IP**

![App in browser](docs/app-browser.png)

**VPC and subnet in the AWS console**

![VPC](docs/aws-vpc.png)

**EC2 instance running in the AWS console**

![EC2](docs/aws-ec2.png)

**S3 bucket with public access blocked**

![S3](docs/aws-s3.png)

**`terraform destroy`: everything removed**

![Terraform destroy](docs/terraform-destroy.png)

## Troubleshooting

| Problem | Likely cause and fix |
|---------|----------------------|
| `terraform init` fails with `x509: certificate signed by unknown authority` | A network firewall is re-signing HTTPS traffic. Run `init` on a different network connection; the providers are cached in `.terraform/` afterwards |
| `No valid credential sources found` | Run `aws configure` again and check `aws sts get-caller-identity` |
| `UnauthorizedOperation` | The IAM user lacks permission for that service |
| `InvalidParameterValue` for the instance type | The type is not available in that region or zone; try `t2.micro` or another type |
| App URL does not load | Wait 2 minutes; check the security group allows port 80; check the image name is correct and public |
| `BucketAlreadyExists` | Bucket names are global; run `apply` again so a new random suffix is generated, or change `project_name` |
| `VcpuLimitExceeded` or account verification errors | A new AWS account may need verification or a quota increase |

## What I learned

- Building a VPC with a public subnet, internet gateway, and route table in code
- How security groups control traffic, and why SSH should be closed or restricted
- Using data sources (latest AMI) instead of hard-coding IDs
- Variables with validation, outputs, `default_tags`, and `dynamic` blocks
- Hardening choices: IMDSv2, encrypted volumes, private S3 with versioning
- Why `terraform destroy` and a billing alert are essential habits

## Possible improvements

- Store state remotely in S3 with DynamoDB locking
- Split the code into reusable modules (network, compute, storage)
- Add an Application Load Balancer and an Auto Scaling group across two zones
- Replace the broad IAM policy with a least-privilege one
- Run `terraform fmt`, `validate`, and a Checkov security scan in GitHub Actions
- Use an instance profile and SSM Session Manager instead of SSH

## Author

**Nilesh Katalkar**
[LinkedIn](https://linkedin.com/in/nilesh-katalkar-984385195/) · [GitHub](https://github.com/nileshkatalkar)
