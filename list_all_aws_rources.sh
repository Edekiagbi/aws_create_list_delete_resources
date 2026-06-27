#!/bin/bash

# ==============================
# AWS RESOURCE LIST SCRIPT
# ==============================

set -e

echo "======================================"
echo "AWS RESOURCE INVENTORY"
echo "======================================"

# ==============================
# 1. EC2 INSTANCES
# ==============================

echo ""
echo "EC2 INSTANCES"
echo "--------------------------------------"

aws ec2 describe-instances \
  --query "Reservations[*].Instances[*].[InstanceId,State.Name,PublicIpAddress]" \
  --output table

# ==============================
# 2. S3 BUCKETS
# ==============================

echo ""
echo "S3 BUCKETS"
echo "--------------------------------------"

aws s3 ls

# ==============================
# 3. IAM USERS
# ==============================

echo ""
echo "IAM USERS"
echo "--------------------------------------"

aws iam list-users \
  --query "Users[*].[UserName,CreateDate]" \
  --output table

# ==============================
# 4. RDS INSTANCES
# ==============================

echo ""
echo "RDS DATABASES"
echo "--------------------------------------"

aws rds describe-db-instances \
  --query "DBInstances[*].[DBInstanceIdentifier,DBInstanceStatus,Engine]" \
  --output table

# ==============================
# DONE
# ==============================

echo ""
echo "======================================"
echo "AWS RESOURCE LIST COMPLETE"
echo "======================================"