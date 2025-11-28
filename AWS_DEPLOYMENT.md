# AWS Lambda Deployment Guide

Deploy your Recruiter Email Agent to AWS Lambda to run automatically every hour (or any schedule you choose).

## Architecture

- **AWS Lambda**: Runs the agent code serverless
- **EventBridge (CloudWatch Events)**: Triggers Lambda every hour
- **S3**: Stores Gmail OAuth tokens and tracking data
- **IAM**: Manages permissions

## Cost Estimate

With hourly execution (720 times/month):
- **Lambda**: Free (within free tier: 1M requests + 400,000 GB-seconds)
- **S3**: ~$0.01/month (minimal storage)
- **EventBridge**: Free
- **Total AWS**: ~$0.01/month ✨

Plus API costs:
- **Claude API**: ~$2.16/month (720 checks × $0.003 per email)
- **Twilio SMS**: Variable based on recruiter emails found

## Prerequisites

1. **AWS CLI installed and configured**
   ```bash
   # Install AWS CLI
   brew install awscli  # macOS

   # Configure with your credentials
   aws configure
   ```

2. **AWS Account** with permissions to create:
   - Lambda functions
   - S3 buckets
   - IAM roles and policies
   - EventBridge rules

3. **Local setup complete** (you should have run the agent successfully at least once)

## Deployment Steps

### Step 1: Ensure Local Setup Works

Before deploying, make sure everything works locally:

```bash
cd /Users/blackbox/Projects/claude/recruiter-alert-agent
source venv/bin/activate
python recruiter_agent.py
```

You should have these files:
- ✓ `.env` with all credentials
- ✓ `credentials.json` (Gmail OAuth client)
- ✓ `token.json` (Gmail OAuth token - created after first run)

### Step 2: Deploy to AWS

Run the deployment script:

```bash
./deploy_to_lambda.sh
```

This script will:
1. Create an S3 bucket for storing OAuth tokens
2. Upload your Gmail credentials and tokens to S3
3. Package your code and dependencies
4. Create an IAM role with necessary permissions
5. Create/update the Lambda function
6. Set up EventBridge to trigger every hour

### Step 3: Verify Deployment

Test the Lambda function manually:

```bash
aws lambda invoke \
  --function-name recruiter-email-agent \
  --region us-east-1 \
  output.json

cat output.json
```

### Step 4: Monitor Logs

Watch the logs in real-time:

```bash
aws logs tail /aws/lambda/recruiter-email-agent --follow --region us-east-1
```

Or view in AWS Console:
https://console.aws.amazon.com/cloudwatch/home?region=us-east-1#logsV2:log-groups/log-group/$252Faws$252Flambda$252Frecruiter-email-agent

## Customization

### Change Schedule

Edit the `deploy_to_lambda.sh` script and modify this line:

```bash
# Run every hour (current)
--schedule-expression "rate(1 hour)"

# Run every 30 minutes
--schedule-expression "rate(30 minutes)"

# Run every 6 hours
--schedule-expression "rate(6 hours)"

# Run daily at 9 AM EST
--schedule-expression "cron(0 14 * * ? *)"  # 14:00 UTC = 9:00 AM EST

# Run twice daily (9 AM and 6 PM EST)
--schedule-expression "cron(0 14,23 * * ? *)"
```

Then redeploy:
```bash
./deploy_to_lambda.sh
```

### Change Region

Set the AWS_REGION environment variable:

```bash
export AWS_REGION=us-west-2
./deploy_to_lambda.sh
```

### Update Code

After making changes to `recruiter_agent.py`:

```bash
./deploy_to_lambda.sh
```

The script automatically updates the existing function.

### Update Environment Variables

To update credentials without redeploying:

```bash
aws lambda update-function-configuration \
  --function-name recruiter-email-agent \
  --environment "Variables={
    ANTHROPIC_API_KEY=your-new-key,
    TWILIO_ACCOUNT_SID=your-sid,
    TWILIO_AUTH_TOKEN=your-token,
    TWILIO_PHONE_NUMBER=your-twilio-number,
    YOUR_PHONE_NUMBER=your-number,
    S3_BUCKET_NAME=your-bucket-name
  }" \
  --region us-east-1
```

## Management

### Disable Hourly Execution

To temporarily stop the agent without deleting it:

```bash
aws events disable-rule \
  --name recruiter-email-agent-hourly \
  --region us-east-1
```

### Re-enable Execution

```bash
aws events enable-rule \
  --name recruiter-email-agent-hourly \
  --region us-east-1
```

### View Recent Invocations

```bash
aws lambda get-function \
  --function-name recruiter-email-agent \
  --region us-east-1 \
  --query 'Configuration.[LastModified,State,LastUpdateStatus]'
```

### Check CloudWatch Metrics

```bash
# View invocation count
aws cloudwatch get-metric-statistics \
  --namespace AWS/Lambda \
  --metric-name Invocations \
  --dimensions Name=FunctionName,Value=recruiter-email-agent \
  --start-time $(date -u -v-1d +%Y-%m-%dT%H:%M:%S) \
  --end-time $(date -u +%Y-%m-%dT%H:%M:%S) \
  --period 3600 \
  --statistics Sum \
  --region us-east-1
```

## Troubleshooting

### Gmail Token Expired

If you get authentication errors, refresh the token locally and re-upload:

```bash
# Run locally to refresh token
python recruiter_agent.py

# Upload to S3
aws s3 cp token.json s3://your-bucket-name/gmail_token.json
```

### Missing S3 Bucket

If deployment fails, manually create the bucket:

```bash
aws s3 mb s3://recruiter-email-agent-tokens-$(date +%s) --region us-east-1
```

### Lambda Timeout

If the function times out, increase the timeout in `deploy_to_lambda.sh`:

```bash
TIMEOUT=600  # 10 minutes instead of 5
```

### Check Lambda Logs

```bash
aws logs tail /aws/lambda/recruiter-email-agent \
  --since 1h \
  --region us-east-1
```

### Test Locally with Lambda Environment

Simulate Lambda environment locally:

```bash
export S3_BUCKET_NAME=your-bucket-name
python -c "from lambda_handler import lambda_handler; lambda_handler({}, {})"
```

## Security Best Practices

1. **Rotate API Keys**: Regularly rotate your Anthropic and Twilio API keys
2. **Use AWS Secrets Manager** (optional): For production, consider using Secrets Manager instead of environment variables
3. **Enable CloudTrail**: Monitor who accesses your Lambda function
4. **Restrict IAM Role**: The deployment creates minimal permissions, but review them
5. **Enable S3 Encryption**: Add encryption to the S3 bucket:
   ```bash
   aws s3api put-bucket-encryption \
     --bucket your-bucket-name \
     --server-side-encryption-configuration '{
       "Rules": [{
         "ApplyServerSideEncryptionByDefault": {
           "SSEAlgorithm": "AES256"
         }
       }]
     }'
   ```

## Cleanup / Uninstall

To completely remove everything from AWS:

```bash
./cleanup_lambda.sh
```

This deletes:
- Lambda function
- S3 bucket and all contents
- IAM role and policies
- EventBridge rule

## Advanced: Using AWS SAM or Terraform

For more sophisticated deployments, consider using:

### AWS SAM (Serverless Application Model)

```yaml
# template.yaml
AWSTemplateFormatVersion: '2010-09-09'
Transform: AWS::Serverless-2016-10-31

Resources:
  RecruiterEmailAgent:
    Type: AWS::Serverless::Function
    Properties:
      Handler: lambda_handler.lambda_handler
      Runtime: python3.10
      Timeout: 300
      MemorySize: 512
      Environment:
        Variables:
          S3_BUCKET_NAME: !Ref TokenBucket
      Events:
        HourlySchedule:
          Type: Schedule
          Properties:
            Schedule: rate(1 hour)
```

Deploy with:
```bash
sam build
sam deploy --guided
```

### Terraform

See `terraform/` directory for Infrastructure as Code deployment (not included in this guide).

## Monitoring & Alerts

### Set Up CloudWatch Alarms

Get notified if the function fails:

```bash
aws cloudwatch put-metric-alarm \
  --alarm-name recruiter-agent-errors \
  --alarm-description "Alert on Lambda errors" \
  --metric-name Errors \
  --namespace AWS/Lambda \
  --statistic Sum \
  --period 3600 \
  --threshold 1 \
  --comparison-operator GreaterThanThreshold \
  --evaluation-periods 1 \
  --dimensions Name=FunctionName,Value=recruiter-email-agent
```

### Create SNS Topic for Notifications

```bash
# Create topic
aws sns create-topic --name recruiter-agent-alerts

# Subscribe your email
aws sns subscribe \
  --topic-arn arn:aws:sns:us-east-1:YOUR_ACCOUNT_ID:recruiter-agent-alerts \
  --protocol email \
  --notification-endpoint your-email@example.com
```

## Support

For issues:
1. Check CloudWatch Logs first
2. Verify IAM permissions
3. Test locally before debugging Lambda
4. Check S3 bucket for token files

## Next Steps

- Set up CloudWatch dashboards for monitoring
- Configure AWS Budgets to track costs
- Add CloudWatch Alarms for error notifications
- Consider using AWS Secrets Manager for credentials
