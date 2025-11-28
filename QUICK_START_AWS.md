# Quick Start: Deploy to AWS Lambda

Deploy your recruiter email agent to AWS Lambda in 5 minutes. It will run automatically every hour.

## Prerequisites

1. **AWS CLI installed**
   ```bash
   brew install awscli
   aws configure  # Enter your AWS credentials
   ```

2. **Local agent works** (you've run `python recruiter_agent.py` successfully at least once)

## Deployment (3 Commands)

### 1. Make sure you're in the project directory
```bash
cd /Users/blackbox/Projects/claude/recruiter-alert-agent
```

### 2. Run the deployment script
```bash
./deploy_to_lambda.sh
```

This takes 2-3 minutes and automatically:
- Creates S3 bucket for token storage
- Uploads your Gmail credentials and tokens
- Creates Lambda function with all dependencies
- Sets up hourly EventBridge trigger
- Configures IAM permissions

### 3. Test it
```bash
aws lambda invoke --function-name recruiter-email-agent output.json
cat output.json
```

## That's It!

Your agent now runs every hour automatically. You'll get SMS alerts whenever recruiter emails arrive.

## Monitor Logs

```bash
aws logs tail /aws/lambda/recruiter-email-agent --follow
```

## Change Schedule

Edit `deploy_to_lambda.sh` line 148:

```bash
# Every 30 minutes
--schedule-expression "rate(30 minutes)"

# Every 6 hours
--schedule-expression "rate(6 hours)"

# Daily at 9 AM EST
--schedule-expression "cron(0 14 * * ? *)"
```

Then run `./deploy_to_lambda.sh` again.

## Pause/Resume

Temporarily disable:
```bash
aws events disable-rule --name recruiter-email-agent-hourly --region us-east-1
```

Re-enable:
```bash
aws events enable-rule --name recruiter-email-agent-hourly --region us-east-1
```

## Delete Everything

```bash
./cleanup_lambda.sh
```

## Cost

- **AWS**: ~$0.01/month (mostly free tier)
- **Claude API**: ~$2.16/month (for hourly checks)
- **Twilio SMS**: Pay per message sent

## Troubleshooting

**Deployment fails?**
- Check AWS credentials: `aws sts get-caller-identity`
- Ensure you have `token.json` file (run locally first)

**Not receiving alerts?**
- Check logs: `aws logs tail /aws/lambda/recruiter-email-agent --since 1h`
- Test locally: `python recruiter_agent.py`

**Gmail auth expired?**
- Run locally: `python recruiter_agent.py` (refreshes token)
- Re-upload: `aws s3 cp token.json s3://YOUR-BUCKET/gmail_token.json`

## Full Documentation

See [AWS_DEPLOYMENT.md](AWS_DEPLOYMENT.md) for detailed information.
