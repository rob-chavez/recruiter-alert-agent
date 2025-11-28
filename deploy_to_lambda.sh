#!/bin/bash
# Deploy Recruiter Agent to AWS Lambda

set -e

echo "================================================"
echo "Deploying Recruiter Agent to AWS Lambda"
echo "================================================"

# Configuration
FUNCTION_NAME="recruiter-email-agent"
REGION="${AWS_REGION:-us-east-1}"
RUNTIME="python3.10"
HANDLER="lambda_handler.lambda_handler"
TIMEOUT=300  # 5 minutes
MEMORY=512   # MB

# Check if AWS CLI is installed
if ! command -v aws &> /dev/null; then
    echo "Error: AWS CLI is not installed"
    echo "Install it with: brew install awscli"
    exit 1
fi

# Check if required files exist
if [ ! -f ".env" ]; then
    echo "Error: .env file not found"
    exit 1
fi

if [ ! -f "credentials.json" ]; then
    echo "Error: credentials.json (Gmail) not found"
    exit 1
fi

if [ ! -f "token.json" ]; then
    echo "Error: token.json not found. Please run 'python recruiter_agent.py' first to authenticate"
    exit 1
fi

# Load environment variables
source .env

# Check required variables
if [ -z "$ANTHROPIC_API_KEY" ] || [ -z "$TWILIO_ACCOUNT_SID" ] || [ -z "$TWILIO_AUTH_TOKEN" ]; then
    echo "Error: Missing required environment variables in .env"
    exit 1
fi

echo ""
echo "Step 1: Creating S3 bucket for token storage..."
S3_BUCKET="${FUNCTION_NAME}-tokens-$(date +%s)"
aws s3 mb "s3://${S3_BUCKET}" --region "$REGION" 2>/dev/null || echo "Bucket already exists or creation failed"

echo ""
echo "Step 2: Uploading Gmail credentials and tokens to S3..."
aws s3 cp credentials.json "s3://${S3_BUCKET}/gmail_credentials.json"
aws s3 cp token.json "s3://${S3_BUCKET}/gmail_token.json"

if [ -f "processed_emails.json" ]; then
    aws s3 cp processed_emails.json "s3://${S3_BUCKET}/processed_emails.json"
fi

echo ""
echo "Step 3: Creating deployment package..."
mkdir -p lambda_package
cd lambda_package

# Copy Python files
cp ../recruiter_agent.py .
cp ../lambda_handler.py .

# Install dependencies
echo "Installing Python dependencies..."
pip install -r ../requirements.txt -t . --platform manylinux2014_x86_64 --only-binary=:all: --quiet

# Create zip file
echo "Creating deployment package..."
zip -r ../lambda_deployment.zip . -q

cd ..
rm -rf lambda_package

echo ""
echo "Step 4: Creating/Updating IAM role for Lambda..."
ROLE_NAME="${FUNCTION_NAME}-role"

# Create trust policy
cat > /tmp/trust-policy.json <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": {
        "Service": "lambda.amazonaws.com"
      },
      "Action": "sts:AssumeRole"
    }
  ]
}
EOF

# Create role if it doesn't exist
aws iam get-role --role-name "$ROLE_NAME" 2>/dev/null || \
aws iam create-role \
    --role-name "$ROLE_NAME" \
    --assume-role-policy-document file:///tmp/trust-policy.json

# Attach basic Lambda execution policy
aws iam attach-role-policy \
    --role-name "$ROLE_NAME" \
    --policy-arn "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"

# Create S3 access policy
cat > /tmp/s3-policy.json <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "s3:GetObject",
        "s3:PutObject"
      ],
      "Resource": "arn:aws:s3:::${S3_BUCKET}/*"
    }
  ]
}
EOF

# Create and attach S3 policy
POLICY_NAME="${FUNCTION_NAME}-s3-policy"
POLICY_ARN=$(aws iam create-policy \
    --policy-name "$POLICY_NAME" \
    --policy-document file:///tmp/s3-policy.json \
    --query 'Policy.Arn' \
    --output text 2>/dev/null) || \
POLICY_ARN=$(aws iam list-policies --query "Policies[?PolicyName=='${POLICY_NAME}'].Arn" --output text)

aws iam attach-role-policy \
    --role-name "$ROLE_NAME" \
    --policy-arn "$POLICY_ARN"

# Get role ARN
ROLE_ARN=$(aws iam get-role --role-name "$ROLE_NAME" --query 'Role.Arn' --output text)

echo "Waiting for IAM role to propagate..."
sleep 10

echo ""
echo "Step 5: Creating/Updating Lambda function..."

# Check if function exists
if aws lambda get-function --function-name "$FUNCTION_NAME" --region "$REGION" 2>/dev/null; then
    echo "Updating existing function..."
    aws lambda update-function-code \
        --function-name "$FUNCTION_NAME" \
        --zip-file fileb://lambda_deployment.zip \
        --region "$REGION"

    aws lambda update-function-configuration \
        --function-name "$FUNCTION_NAME" \
        --timeout "$TIMEOUT" \
        --memory-size "$MEMORY" \
        --environment "Variables={
            ANTHROPIC_API_KEY=${ANTHROPIC_API_KEY},
            TWILIO_ACCOUNT_SID=${TWILIO_ACCOUNT_SID},
            TWILIO_AUTH_TOKEN=${TWILIO_AUTH_TOKEN},
            TWILIO_PHONE_NUMBER=${TWILIO_PHONE_NUMBER},
            YOUR_PHONE_NUMBER=${YOUR_PHONE_NUMBER},
            S3_BUCKET_NAME=${S3_BUCKET}
        }" \
        --region "$REGION"
else
    echo "Creating new function..."
    aws lambda create-function \
        --function-name "$FUNCTION_NAME" \
        --runtime "$RUNTIME" \
        --role "$ROLE_ARN" \
        --handler "$HANDLER" \
        --zip-file fileb://lambda_deployment.zip \
        --timeout "$TIMEOUT" \
        --memory-size "$MEMORY" \
        --environment "Variables={
            ANTHROPIC_API_KEY=${ANTHROPIC_API_KEY},
            TWILIO_ACCOUNT_SID=${TWILIO_ACCOUNT_SID},
            TWILIO_AUTH_TOKEN=${TWILIO_AUTH_TOKEN},
            TWILIO_PHONE_NUMBER=${TWILIO_PHONE_NUMBER},
            YOUR_PHONE_NUMBER=${YOUR_PHONE_NUMBER},
            S3_BUCKET_NAME=${S3_BUCKET}
        }" \
        --region "$REGION"
fi

echo ""
echo "Step 6: Setting up EventBridge (CloudWatch Events) hourly schedule..."

# Create EventBridge rule
RULE_NAME="${FUNCTION_NAME}-hourly"
aws events put-rule \
    --name "$RULE_NAME" \
    --schedule-expression "rate(1 hour)" \
    --state ENABLED \
    --region "$REGION"

# Get rule ARN
RULE_ARN=$(aws events describe-rule --name "$RULE_NAME" --region "$REGION" --query 'Arn' --output text)

# Add permission for EventBridge to invoke Lambda
aws lambda add-permission \
    --function-name "$FUNCTION_NAME" \
    --statement-id "${RULE_NAME}-permission" \
    --action 'lambda:InvokeFunction' \
    --principal events.amazonaws.com \
    --source-arn "$RULE_ARN" \
    --region "$REGION" 2>/dev/null || echo "Permission already exists"

# Add Lambda as target for the rule
aws events put-targets \
    --rule "$RULE_NAME" \
    --targets "Id=1,Arn=arn:aws:lambda:${REGION}:$(aws sts get-caller-identity --query Account --output text):function:${FUNCTION_NAME}" \
    --region "$REGION"

echo ""
echo "================================================"
echo "✓ Deployment Complete!"
echo "================================================"
echo ""
echo "S3 Bucket: $S3_BUCKET"
echo "Lambda Function: $FUNCTION_NAME"
echo "Region: $REGION"
echo "Schedule: Every hour"
echo ""
echo "To test the function now:"
echo "  aws lambda invoke --function-name $FUNCTION_NAME --region $REGION output.json"
echo ""
echo "To view logs:"
echo "  aws logs tail /aws/lambda/$FUNCTION_NAME --follow --region $REGION"
echo ""
echo "To disable the hourly schedule:"
echo "  aws events disable-rule --name $RULE_NAME --region $REGION"
echo ""
echo "To delete everything:"
echo "  ./cleanup_lambda.sh"
echo ""
