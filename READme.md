AWS Bash Automation Project (EC2 + AMI + S3 + IAM + RDS + NGINX)

Overview
This project automates AWS infrastructure using Bash scripts and AWS CLI. It covers full DevOps lifecycle:

EC2 provisioning
Nginx web server setup
AMI creation
S3 storage
IAM users & access keys
RDS database
Resource listing
Resource cleanup

Prerequisites
1. Install AWS CLI
curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o "awscliv2.zip"
unzip awscliv2.zip
sudo ./aws/install

2. Configure AWS credentials
aws configure

AWS Access Key ID
AWS Secret Access Key
Region: us-east-1
Output format: json

3. Verify setup
aws sts get-caller-identity

STEP 1: Create Key Pair (EC2 SSH Access)
aws ec2 create-key-pair \
  --key-name amikey \
  --query 'KeyMaterial' \
  --output text > amikey.pem
chmod 400 amikey.pem

STEP 2: Launch EC2 Instance (from AMI)
aws ec2 run-instances \
  --image-id ami-08b8063987f92602d \
  --instance-type t3.micro \
  --key-name amikey

STEP 3: Install NGINX (Web Server)
sudo apt update -y
sudo apt install nginx -y
sudo systemctl start nginx
sudo systemctl enable nginx

aws configure list
aws sts get-caller-identity