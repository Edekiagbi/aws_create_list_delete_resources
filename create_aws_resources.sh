#!/bin/bash

#Authors: Abraham/Kate

#Date: 2026-06-27

# ==============================
# AWS RESOURCE CREATION SCRIPT
# ==============================

set -e  # stop if anything fails

echo " Starting AWS resource creation..."

# ==============================
# VARIABLES
# ==============================

REGION="us-east-1"

INSTANCE_ID=""
BUCKET_NAME="abraham-dev-bucket-001"
IAM_USER="abraham-dev-user"
RDS_ID="mysqlserver01"

# ==============================
# 1. CREATE EC2 INSTANCE
# ==============================

echo " Creating EC2 instance..."

INSTANCE_ID=$(aws ec2 run-instances \
  --image-id ami-00798defc9b82317f \
  --instance-type t3.micro \
  --key-name amikey \
  --query "Instances[0].InstanceId" \
  --output text)

echo "EC2 Created: $INSTANCE_ID"

# ==============================
# 2. CREATE S3 BUCKET
# ==============================

echo "Creating S3 bucket..."

aws s3api create-bucket \
  --bucket $BUCKET_NAME \
  --region $REGION

echo "S3 Bucket Created: $BUCKET_NAME"

# ==============================
# 3. CREATE IAM USER
# ==============================

echo "Creating IAM user..."

aws iam create-user \
  --user-name $IAM_USER

echo "IAM User Created: $IAM_USER"

# ==============================
# 4. CREATE IAM ACCESS KEY
# ==============================

echo "Creating access key..."

aws iam create-access-key \
  --user-name $IAM_USER > access-key.json

echo "Access key saved in access-key.json"

# ==============================
# 5. CREATE RDS INSTANCE
# ==============================

echo "Creating RDS instance..."

aws rds create-db-instance \
  --db-instance-identifier $RDS_ID \
  --db-instance-class db.t3.micro \
  --engine mysql \
  --allocated-storage 20 \
  --master-username admin \
  --master-user-password MySecretPassword123

echo "RDS creation started: $RDS_ID"

# ==============================
# DONE
# ==============================

echo "ALL RESOURCES CREATION INITIATED SUCCESSFULLY"
echo "--------------------------------------------"
echo "EC2 Instance: $INSTANCE_ID"
echo "S3 Bucket: $BUCKET_NAME"
echo "IAM User: $IAM_USER"
echo "RDS: $RDS_ID (still creating)"
echo "--------------------------------------------"