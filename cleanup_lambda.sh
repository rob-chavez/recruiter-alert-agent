#!/bin/bash
# Clean up AWS Lambda deployment

set -e

FUNCTION_NAME="recruiter-email-agent"
REGION="${AWS_REGION:-us-east-1}"
ROLE_NAME="${FUNCTION_NAME}-role"
RULE_NAME="${FUNCTION_NAME}-hourly"
POLICY_NAME="${FUNCTION_NAME}-s3-policy"

echo "Cleaning up AWS Lambda deployment..."
echo ""

# Get S3 bucket name from Lambda environment
S3_BUCKET=$(aws lambda get-function-configuration \
    --function-name "$FUNCTION_NAME" \
    --region "$REGION" \
    --query 'Environment.Variables.S3_BUCKET_NAME' \
    --output text 2>/dev/null) || S3_BUCKET=""

# Remove EventBridge rule targets
echo "Removing EventBridge targets..."
aws events remove-targets \
    --rule "$RULE_NAME" \
    --ids "1" \
    --region "$REGION" 2>/dev/null || echo "No targets to remove"

# Delete EventBridge rule
echo "Deleting EventBridge rule..."
aws events delete-rule \
    --name "$RULE_NAME" \
    --region "$REGION" 2>/dev/null || echo "Rule not found"

# Delete Lambda function
echo "Deleting Lambda function..."
aws lambda delete-function \
    --function-name "$FUNCTION_NAME" \
    --region "$REGION" 2>/dev/null || echo "Function not found"

# Empty and delete S3 bucket
if [ -n "$S3_BUCKET" ]; then
    echo "Emptying S3 bucket..."
    aws s3 rm "s3://${S3_BUCKET}" --recursive 2>/dev/null || echo "Bucket already empty"

    echo "Deleting S3 bucket..."
    aws s3 rb "s3://${S3_BUCKET}" 2>/dev/null || echo "Bucket not found"
fi

# Detach and delete IAM policies
echo "Detaching IAM policies..."
POLICY_ARN=$(aws iam list-policies --query "Policies[?PolicyName=='${POLICY_NAME}'].Arn" --output text)

if [ -n "$POLICY_ARN" ]; then
    aws iam detach-role-policy \
        --role-name "$ROLE_NAME" \
        --policy-arn "$POLICY_ARN" 2>/dev/null || echo "Policy already detached"

    aws iam delete-policy \
        --policy-arn "$POLICY_ARN" 2>/dev/null || echo "Policy already deleted"
fi

aws iam detach-role-policy \
    --role-name "$ROLE_NAME" \
    --policy-arn "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole" 2>/dev/null || echo "Basic execution policy already detached"

# Delete IAM role
echo "Deleting IAM role..."
aws iam delete-role \
    --role-name "$ROLE_NAME" 2>/dev/null || echo "Role not found"

# Clean up local files
echo "Cleaning up local files..."
rm -f lambda_deployment.zip
rm -f output.json
rm -rf lambda_package

echo ""
echo "✓ Cleanup complete!"
