#!/bin/bash

set -euo pipefail

#############################################
# AWS RESOURCE CLEANUP SCRIPT
#############################################

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1"
}

#############################################
# VARIABLES
#############################################

INSTANCE_IDS=(
    "i-08081769a61f4172c"
)

RDS_ID="mysqlserver01"
BUCKET_NAME="abraham-dev-bucket-001"
IAM_USER="abraham-dev-user"

#############################################
# EC2
#############################################

log "Checking EC2 instances..."

for INSTANCE_ID in "${INSTANCE_IDS[@]}"; do

    STATE=$(aws ec2 describe-instances \
        --instance-ids "$INSTANCE_ID" \
        --query "Reservations[].Instances[].State.Name" \
        --output text 2>/dev/null || true)

    if [[ -z "$STATE" || "$STATE" == "None" ]]; then
        log "EC2 $INSTANCE_ID does not exist."
        continue
    fi

    if [[ "$STATE" == "terminated" ]]; then
        log "EC2 $INSTANCE_ID already terminated."
        continue
    fi

    log "Terminating $INSTANCE_ID..."

    aws ec2 terminate-instances \
        --instance-ids "$INSTANCE_ID"

    aws ec2 wait instance-terminated \
        --instance-ids "$INSTANCE_ID"

    log "$INSTANCE_ID terminated."

done

#############################################
# RDS
#############################################

log "Checking RDS..."

if aws rds describe-db-instances \
    --db-instance-identifier "$RDS_ID" >/dev/null 2>&1
then

    log "Deleting RDS..."

    aws rds delete-db-instance \
        --db-instance-identifier "$RDS_ID" \
        --skip-final-snapshot

    aws rds wait db-instance-deleted \
        --db-instance-identifier "$RDS_ID"

    log "RDS deleted."

else

    log "RDS does not exist."

fi

#############################################
# S3
#############################################

log "Checking S3 bucket..."

if aws s3api head-bucket \
    --bucket "$BUCKET_NAME" >/dev/null 2>&1
then

    log "Emptying bucket..."

    aws s3 rm "s3://$BUCKET_NAME" \
        --recursive || true

    VERSION_IDS=$(aws s3api list-object-versions \
        --bucket "$BUCKET_NAME" \
        --query 'Versions[].{Key:Key,VersionId:VersionId}' \
        --output json)

    if [[ "$VERSION_IDS" != "[]" ]]; then

        aws s3api delete-objects \
            --bucket "$BUCKET_NAME" \
            --delete "{\"Objects\":$VERSION_IDS}" || true

    fi

    DELETE_MARKERS=$(aws s3api list-object-versions \
        --bucket "$BUCKET_NAME" \
        --query 'DeleteMarkers[].{Key:Key,VersionId:VersionId}' \
        --output json)

    if [[ "$DELETE_MARKERS" != "[]" ]]; then

        aws s3api delete-objects \
            --bucket "$BUCKET_NAME" \
            --delete "{\"Objects\":$DELETE_MARKERS}" || true

    fi

    aws s3api delete-bucket \
        --bucket "$BUCKET_NAME"

    log "Bucket deleted."

else

    log "Bucket does not exist."

fi

#############################################
# IAM
#############################################

log "Checking IAM user..."

if aws iam get-user \
    --user-name "$IAM_USER" >/dev/null 2>&1
then

    log "Cleaning IAM user..."

    for key in $(aws iam list-access-keys \
        --user-name "$IAM_USER" \
        --query 'AccessKeyMetadata[].AccessKeyId' \
        --output text); do

        aws iam delete-access-key \
            --user-name "$IAM_USER" \
            --access-key-id "$key"

    done

    aws iam delete-login-profile \
        --user-name "$IAM_USER" 2>/dev/null || true

    for policy in $(aws iam list-attached-user-policies \
        --user-name "$IAM_USER" \
        --query 'AttachedPolicies[].PolicyArn' \
        --output text); do

        aws iam detach-user-policy \
            --user-name "$IAM_USER" \
            --policy-arn "$policy"

    done

    for policy in $(aws iam list-user-policies \
        --user-name "$IAM_USER" \
        --query 'PolicyNames[]' \
        --output text); do

        aws iam delete-user-policy \
            --user-name "$IAM_USER" \
            --policy-name "$policy"

    done

    for group in $(aws iam list-groups-for-user \
        --user-name "$IAM_USER" \
        --query 'Groups[].GroupName' \
        --output text); do

        aws iam remove-user-from-group \
            --group-name "$group" \
            --user-name "$IAM_USER"

    done

    aws iam delete-user \
        --user-name "$IAM_USER"

    log "IAM user deleted."

else

    log "IAM user does not exist."

fi

#############################################
# DONE
#############################################

log "AWS CLEANUP COMPLETE"