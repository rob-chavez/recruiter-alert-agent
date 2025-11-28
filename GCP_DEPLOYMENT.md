# Google Cloud Platform Deployment Guide

Deploy your Recruiter Email Agent to Google Cloud Platform using Cloud Functions and Cloud Scheduler to run automatically every hour.

## Architecture

- **Cloud Functions**: Runs the agent code serverless (Gen 2)
- **Cloud Scheduler**: Triggers the function every hour
- **Cloud Storage (GCS)**: Stores Gmail OAuth tokens and tracking data
- **Cloud Build**: Builds and deploys the function
- **IAM**: Manages permissions

## Cost Estimate

With hourly execution (720 times/month):
- **Cloud Functions**: Free (within free tier: 2M invocations + 400,000 GB-seconds)
- **Cloud Storage**: ~$0.01/month (minimal storage)
- **Cloud Scheduler**: ~$0.10/month (3 jobs free, then $0.10/job/month)
- **Cloud Build**: Free (120 build-minutes/day)
- **Total GCP**: ~$0.11/month ✨

Plus API costs:
- **Claude API**: ~$2.16/month (720 checks × $0.003 per email)
- **Twilio SMS**: Variable based on recruiter emails found

## Prerequisites

1. **Google Cloud SDK (gcloud) installed and configured**
   ```bash
   # Install gcloud CLI
   # Visit: https://cloud.google.com/sdk/docs/install

   # Or on macOS with Homebrew:
   brew install --cask google-cloud-sdk

   # Initialize and login
   gcloud init
   ```

2. **GCP Project** with billing enabled
   ```bash
   # Create a new project (optional)
   gcloud projects create your-project-id --name="Recruiter Agent"

   # Set the project
   gcloud config set project your-project-id

   # Enable billing
   # Visit: https://console.cloud.google.com/billing
   ```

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

### Step 2: Set Your GCP Project

```bash
# List available projects
gcloud projects list

# Set your project
gcloud config set project YOUR_PROJECT_ID

# Verify
gcloud config get-value project
```

### Step 3: Deploy to GCP

Run the deployment script:

```bash
./deploy_to_gcp.sh
```

This script will:
1. Enable required GCP APIs (Cloud Functions, Cloud Scheduler, Cloud Build)
2. Create a GCS bucket for storing OAuth tokens
3. Upload your Gmail credentials and tokens to GCS
4. Deploy your code as a Cloud Function (Gen 2)
5. Set up Cloud Scheduler to trigger every hour
6. Configure all environment variables

**Note**: The first deployment may take 5-10 minutes as it sets up App Engine (required for Cloud Scheduler).

### Step 4: Verify Deployment

Test the Cloud Function manually:

```bash
gcloud functions call recruiter-email-agent \
  --region=us-central1 \
  --gen2
```

Or test via HTTP:
```bash
# Get the function URL
FUNCTION_URL=$(gcloud functions describe recruiter-email-agent \
  --region=us-central1 \
  --gen2 \
  --format="value(serviceConfig.uri)")

# Call it
curl "$FUNCTION_URL"
```

### Step 5: Monitor Logs

Watch the logs in real-time:

```bash
gcloud functions logs read recruiter-email-agent \
  --region=us-central1 \
  --gen2 \
  --limit=50
```

Or view in GCP Console:
https://console.cloud.google.com/functions/list

## Customization

### Change Schedule

Edit the `deploy_to_gcp.sh` script and modify this line (around line 115):

```bash
# Run every hour (current)
SCHEDULE="0 * * * *"

# Run every 30 minutes
SCHEDULE="*/30 * * * *"

# Run every 6 hours
SCHEDULE="0 */6 * * *"

# Run daily at 9 AM EST (2 PM UTC)
SCHEDULE="0 14 * * *"

# Run twice daily (9 AM and 6 PM EST)
SCHEDULE="0 14,23 * * *"
```

Cloud Scheduler uses standard cron format: `minute hour day month weekday`

Then redeploy:
```bash
./deploy_to_gcp.sh
```

### Change Region

Set the GCP_REGION environment variable:

```bash
export GCP_REGION=us-west1
./deploy_to_gcp.sh
```

Available regions:
- `us-central1` (Iowa) - Default
- `us-east1` (South Carolina)
- `us-west1` (Oregon)
- `europe-west1` (Belgium)
- `asia-east1` (Taiwan)

### Update Code

After making changes to `recruiter_agent.py` or `main.py`:

```bash
./deploy_to_gcp.sh
```

The script automatically updates the existing function.

### Update Environment Variables

To update credentials without redeploying:

```bash
gcloud functions deploy recruiter-email-agent \
  --gen2 \
  --region=us-central1 \
  --update-env-vars="ANTHROPIC_API_KEY=new-key,TWILIO_ACCOUNT_SID=new-sid"
```

Or use the console:
https://console.cloud.google.com/functions/details/us-central1/recruiter-email-agent

## Management

### Pause Hourly Execution

To temporarily stop the agent without deleting it:

```bash
gcloud scheduler jobs pause recruiter-email-agent-hourly \
  --location=us-central1
```

### Resume Execution

```bash
gcloud scheduler jobs resume recruiter-email-agent-hourly \
  --location=us-central1
```

### Manually Trigger a Run

```bash
gcloud scheduler jobs run recruiter-email-agent-hourly \
  --location=us-central1
```

### View Function Details

```bash
gcloud functions describe recruiter-email-agent \
  --region=us-central1 \
  --gen2
```

### Check Cloud Scheduler Jobs

```bash
gcloud scheduler jobs list --location=us-central1
```

### View Recent Invocations

In the GCP Console, go to:
https://console.cloud.google.com/logs/query

Use this query:
```
resource.type="cloud_function"
resource.labels.function_name="recruiter-email-agent"
```

## Troubleshooting

### Gmail Token Expired

If you get authentication errors, refresh the token locally and re-upload:

```bash
# Run locally to refresh token
python recruiter_agent.py

# Upload to GCS
gsutil cp token.json gs://YOUR-BUCKET-NAME/gmail_token.json
```

### App Engine Required Error

Cloud Scheduler requires App Engine. If you get an error about App Engine:

```bash
gcloud app create --region=us-central1
```

Choose a region close to your Cloud Function region.

### Permission Denied Errors

Ensure APIs are enabled:

```bash
gcloud services enable cloudfunctions.googleapis.com
gcloud services enable cloudscheduler.googleapis.com
gcloud services enable cloudbuild.googleapis.com
```

### Function Timeout

If the function times out, increase the timeout in `deploy_to_gcp.sh`:

```bash
TIMEOUT=600  # 10 minutes instead of 5
```

### Check Function Logs

```bash
# Last 50 log entries
gcloud functions logs read recruiter-email-agent \
  --region=us-central1 \
  --gen2 \
  --limit=50

# Follow logs in real-time
gcloud functions logs read recruiter-email-agent \
  --region=us-central1 \
  --gen2 \
  --limit=100 \
  --format="value(log)" \
  | tail -f
```

### Build Failures

If deployment fails during build:

1. Check Cloud Build logs:
   ```bash
   gcloud builds list --limit=5
   ```

2. View specific build:
   ```bash
   gcloud builds log BUILD_ID
   ```

3. Common issues:
   - Missing dependencies in `requirements_gcp.txt`
   - Syntax errors in Python code
   - Insufficient permissions

### Test Locally with GCP Environment

Simulate Cloud Functions environment locally:

```bash
export GCS_BUCKET_NAME=your-bucket-name
python -c "from main import recruiter_check; import types; req = types.SimpleNamespace(); recruiter_check(req)"
```

## Security Best Practices

1. **Rotate API Keys**: Regularly rotate your Anthropic and Twilio API keys

2. **Use Secret Manager** (Recommended):
   ```bash
   # Create secrets
   echo -n "your-api-key" | gcloud secrets create anthropic-api-key --data-file=-

   # Grant access to Cloud Functions
   gcloud secrets add-iam-policy-binding anthropic-api-key \
     --member="serviceAccount:PROJECT_ID@appspot.gserviceaccount.com" \
     --role="roles/secretmanager.secretAccessor"
   ```

3. **Enable VPC Service Controls**: For production deployments

4. **Enable Audit Logging**:
   ```bash
   gcloud logging read "resource.type=cloud_function" --limit=10
   ```

5. **Restrict Function Access**:
   ```bash
   # Remove public access
   gcloud functions remove-iam-policy-binding recruiter-email-agent \
     --region=us-central1 \
     --gen2 \
     --member="allUsers" \
     --role="roles/cloudfunctions.invoker"
   ```

6. **Enable GCS Encryption**:
   ```bash
   gsutil encryption set -k projects/PROJECT_ID/locations/LOCATION/keyRings/KEYRING/cryptoKeys/KEY gs://BUCKET_NAME
   ```

## Cleanup / Uninstall

To completely remove everything from GCP:

```bash
./cleanup_gcp.sh
```

This deletes:
- Cloud Function
- GCS bucket and all contents
- Cloud Scheduler job

**Note**: This does NOT delete your GCP project or App Engine app.

## Advanced: Using Cloud Deploy

For more sophisticated deployments with CI/CD:

### Set Up Cloud Build Trigger

1. Connect your GitHub repo to Cloud Build
2. Create `cloudbuild.yaml`:

```yaml
steps:
  - name: 'gcr.io/cloud-builders/gcloud'
    args:
      - functions
      - deploy
      - recruiter-email-agent
      - --gen2
      - --runtime=python310
      - --region=us-central1
      - --source=.
      - --entry-point=recruiter_check
      - --trigger-http
```

3. Trigger builds on push:
   ```bash
   gcloud builds triggers create github \
     --repo-name=your-repo \
     --branch-pattern="^main$" \
     --build-config=cloudbuild.yaml
   ```

## Monitoring & Alerts

### Set Up Email Alerts

1. Create an alerting policy in Cloud Console:
   https://console.cloud.google.com/monitoring/alerting

2. Configure alert for function errors:
   - **Metric**: Cloud Function execution count
   - **Filter**: status != "ok"
   - **Condition**: Any time series violates
   - **Threshold**: > 0

### Create Custom Dashboard

```bash
# View metrics in console
https://console.cloud.google.com/monitoring/dashboards
```

Create a dashboard with:
- Function invocation count
- Execution time
- Error rate
- Memory usage

### Set Up Budget Alerts

```bash
# Create a budget
gcloud billing budgets create \
  --billing-account=BILLING_ACCOUNT_ID \
  --display-name="Recruiter Agent Budget" \
  --budget-amount=10USD \
  --threshold-rule=percent=50 \
  --threshold-rule=percent=90
```

## Comparison: GCP vs AWS

| Feature | GCP Cloud Functions | AWS Lambda |
|---------|-------------------|------------|
| **Free Tier** | 2M invocations | 1M invocations |
| **Price (720/mo)** | ~$0.11/month | ~$0.01/month |
| **Setup** | Requires App Engine | Simpler |
| **Logs** | Cloud Logging | CloudWatch |
| **Scheduler** | Cloud Scheduler | EventBridge |
| **Storage** | Cloud Storage | S3 |
| **Cold Start** | ~1-2s | ~1-2s |

**Both are excellent choices!** GCP has slightly higher cost but integrates better if you're already using Google Workspace.

## Support

For issues:
1. Check Cloud Functions logs first
2. Verify IAM permissions and API enablement
3. Test locally before debugging in cloud
4. Check GCS bucket for token files

## Next Steps

- Set up Cloud Monitoring dashboards
- Configure budget alerts
- Add error notifications
- Consider using Secret Manager for credentials
- Set up Cloud Build for CI/CD
