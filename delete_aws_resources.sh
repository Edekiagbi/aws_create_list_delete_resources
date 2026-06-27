#!/bin/bash

# ============================================
# AWS RESOURCE CLEANUP SCRIPT
# ============================================

set -euo pipefail

echo "======================================"
echo "AWS RESOURCE CLEANUP STARTING"
echo "======================================"

# ============================================
# VARIABLES
# ============================================

INSTANCE_IDS=(
    "i-08081769a61f4172c"
)

BUCKET_NAME="abraham-dev-bucket-001"
IAM_USER="abraham-dev-user"
RDS_ID="mysqlserver01"

# ============================================
# 1. TERMINATE EC2 INSTANCES
# ============================================

echo ""
echo "Checking EC2 instances..."

EXISTING_INSTANCES=()

for INSTANCE_ID in "${INSTANCE_IDS[@]}"; do
    if aws ec2 describe-instances \
        --instance-ids "$INSTANCE_ID" \
        --query "Reservations[].Instances[].State.Name" \
        --output text >/dev/null 2>&1; then

        EXISTING_INSTANCES+=("$INSTANCE_ID")
    else
        echo "Instance $INSTANCE_ID does not exist."
    fi
done

if [ ${#EXISTING_INSTANCES[@]} -gt 0 ]; then

    echo "Terminating EC2 instances..."

    aws ec2 terminate-instances \
        --instance-ids "${EXISTING_INSTANCES[@]}"

    echo "Waiting for EC2 termination..."

    aws ec2 wait instance-terminated \
        --instance-ids "${EXISTING_INSTANCES[@]}"

    echo "EC2 instances terminated."

fi

# ============================================
# 2. DELETE RDS INSTANCE
# ============================================

echo ""
echo "Checking RDS instance..."

if aws rds describe-db-instances \
    --db-instance-identifier "$RDS_ID" >/dev/null 2>&1; then

    echo "Deleting RDS instance..."

    aws rds delete-db-instance \
        --db-instance-identifier "$RDS_ID" \
        --skip-final-snapshot

    echo "Waiting for RDS deletion..."

    aws rds wait db-instance-deleted \
        --db-instance-identifier "$RDS_ID"

    echo "RDS instance deleted."

else

    echo "RDS instance does not exist."

fi

# ============================================
# 3. DELETE S3 BUCKET
# ============================================

echo ""
echo "Checking S3 bucket..."

if aws s3api head-bucket --bucket "$BUCKET_NAME" 2>/dev/null; then

    VERSIONING=$(aws s3api get-bucket-versioning \
        --bucket "$BUCKET_NAME" \
        --query Status \
        --output text 2>/dev/null || echo "None")

    if [[ "$VERSIONING" == "Enabled" || "$VERSIONING" == "Suspended" ]]; then

        echo "Versioned bucket detected."

        aws s3api list-object-versions \
            --bucket "$BUCKET_NAME" \
            --output json \
            --query='{Objects: Versions[].{Key:Key,VersionId:VersionId}}' \
        | jq '.Objects |= map(select(.Key != null))' \
        | jq 'select(.Objects | length > 0)' \
        | aws s3api delete-objects \
            --bucket "$BUCKET_NAME" \
            --delete file:///dev/stdin || true

        aws s3api list-object-versions \
            --bucket "$BUCKET_NAME" \
            --output json \
            --query='{Objects: DeleteMarkers[].{Key:Key,VersionId:VersionId}}' \
        | jq '.Objects |= map(select(.Key != null))' \
        | jq 'select(.Objects | length > 0)' \
        | aws s3api delete-objects \
            --bucket "$BUCKET_NAME" \
            --delete file:///dev/stdin || true

    else

        echo "Emptying bucket..."

        aws s3 rm "s3://$BUCKET_NAME" --recursive

    fi

    echo "Deleting bucket..."

    aws s3api delete-bucket \
        --bucket "$BUCKET_NAME"

    echo "S3 bucket deleted."

else

    echo "Bucket does not exist."

fi

# ============================================
# 4. CLEAN IAM USER
# ============================================

echo ""
echo "Checking IAM user..."

if aws iam get-user \
    --user-name "$IAM_USER" >/dev/null 2>&1; then

    echo "Cleaning IAM user..."

    # Delete access keys
    for key in $(aws iam list-access-keys \
        --user-name "$IAM_USER" \
        --query 'AccessKeyMetadata[].AccessKeyId' \
        --output text); do

        aws iam delete-access-key \
            --user-name "$IAM_USER" \
            --access-key-id "$key"

        echo "Deleted access key: $key"
    done

    # Delete login profile
    aws iam delete-login-profile \
        --user-name "$IAM_USER" 2>/dev/null || true

    # Detach managed policies
    for policy in $(aws iam list-attached-user-policies \
        --user-name "$IAM_USER" \
        --query 'AttachedPolicies[].PolicyArn' \
        --output text); do

        aws iam detach-user-policy \
            --user-name "$IAM_USER" \
            --policy-arn "$policy"

        echo "Detached policy: $policy"
    done

    # Delete inline policies
    for policy in $(aws iam list-user-policies \
        --user-name "$IAM_USER" \
        --query 'PolicyNames[]' \
        --output text); do

        aws iam delete-user-policy \
            --user-name "$IAM_USER" \
            --policy-name "$policy"

        echo "Deleted inline policy: $policy"
    done

    # Remove from groups
    for group in $(aws iam list-groups-for-user \
        --user-name "$IAM_USER" \
        --query 'Groups[].GroupName' \
        --output text); do

        aws iam remove-user-from-group \
            --group-name "$group" \
            --user-name "$IAM_USER"

        echo "Removed from group: $group"
    done

    # Delete SSH keys
    for key in $(aws iam list-ssh-public-keys \
        --user-name "$IAM_USER" \
        --query 'SSHPublicKeys[].SSHPublicKeyId' \
        --output text); do

        aws iam delete-ssh-public-key \
            --user-name "$IAM_USER" \
            --ssh-public-key-id "$key"
    done

    # Delete signing certificates
    for cert in $(aws iam list-signing-certificates \
        --user-name "$IAM_USER" \
        --query 'Certificates[].CertificateId' \
        --output text); do

        aws iam delete-signing-certificate \
            --user-name "$IAM_USER" \
            --certificate-id "$cert"
    done

    # Delete service-specific credentials
    for cred in $(aws iam list-service-specific-credentials \
        --user-name "$IAM_USER" \
        --query 'ServiceSpecificCredentials[].ServiceSpecificCredentialId' \
        --output text 2>/dev/null); do

        aws iam delete-service-specific-credential \
            --user-name "$IAM_USER" \
            --service-specific-credential-id "$cred"
    done

    # Deactivate MFA devices
    for serial in $(aws iam list-mfa-devices \
        --user-name "$IAM_USER" \
        --query 'MFADevices[].SerialNumber' \
        --output text); do

        aws iam deactivate-mfa-device \
            --user-name "$IAM_USER" \
            --serial-number "$serial"
    done

    echo "Deleting IAM user..."

    aws iam delete-user \
        --user-name "$IAM_USER"

    echo "IAM user deleted."

else

    echo "IAM user does not exist."

fi

echo ""
echo "======================================"
echo "AWS CLEANUP COMPLETE"
echo "======================================"