# Quick Start: Deploy to Google Cloud Platform

Deploy your recruiter email agent to GCP Cloud Functions in 5 minutes. It will run automatically every hour.

## Prerequisites

1. **Google Cloud SDK installed**
   ```bash
   brew install --cask google-cloud-sdk
   gcloud init  # Login and set up project
   ```

2. **GCP Project with billing enabled**
   ```bash
   gcloud config set project YOUR_PROJECT_ID
   ```

3. **Local agent works** (you've run `python recruiter_agent.py` successfully at least once)

## Deployment (2 Commands)

### 1. Set your GCP project
```bash
gcloud config set project YOUR_PROJECT_ID
```

### 2. Run the deployment script
```bash
cd /Users/blackbox/Projects/claude/recruiter-alert-agent
./deploy_to_gcp.sh
```

This takes 5-10 minutes (first time only - sets up App Engine) and automatically:
- Enables required APIs (Cloud Functions, Cloud Scheduler, Cloud Build)
- Creates GCS bucket for token storage
- Uploads your Gmail credentials and tokens
- Deploys Cloud Function with all dependencies
- Sets up hourly Cloud Scheduler trigger
- Configures all environment variables

### 3. Test it
```bash
gcloud functions call recruiter-email-agent --region=us-central1 --gen2
```

## That's It!

Your agent now runs every hour automatically. You'll get SMS alerts whenever recruiter emails arrive.

## Monitor Logs

```bash
gcloud functions logs read recruiter-email-agent \
  --region=us-central1 \
  --gen2 \
  --limit=50
```

Or view in console:
https://console.cloud.google.com/functions/list

## Change Schedule

Edit `deploy_to_gcp.sh` line 115:

```bash
# Every 30 minutes
SCHEDULE="*/30 * * * *"

# Every 6 hours
SCHEDULE="0 */6 * * *"

# Daily at 9 AM EST (2 PM UTC)
SCHEDULE="0 14 * * *"

# Twice daily (9 AM and 6 PM EST)
SCHEDULE="0 14,23 * * *"
```

Then run `./deploy_to_gcp.sh` again.

## Pause/Resume

Temporarily disable:
```bash
gcloud scheduler jobs pause recruiter-email-agent-hourly \
  --location=us-central1
```

Re-enable:
```bash
gcloud scheduler jobs resume recruiter-email-agent-hourly \
  --location=us-central1
```

## Delete Everything

```bash
./cleanup_gcp.sh
```

## Cost

- **GCP**: ~$0.11/month
- **Claude API**: ~$2.16/month (for hourly checks)
- **Twilio SMS**: Pay per message sent

**Total: ~$2.27/month** plus SMS costs

## Troubleshooting

**Deployment fails with "App Engine required"?**
- Cloud Scheduler needs App Engine:
  ```bash
  gcloud app create --region=us-central1
  ```

**APIs not enabled?**
```bash
gcloud services enable cloudfunctions.googleapis.com
gcloud services enable cloudscheduler.googleapis.com
gcloud services enable cloudbuild.googleapis.com
```

**Not receiving alerts?**
- Check logs:
  ```bash
  gcloud functions logs read recruiter-email-agent \
    --region=us-central1 \
    --gen2 \
    --limit=50
  ```
- Test locally: `python recruiter_agent.py`

**Gmail auth expired?**
- Run locally: `python recruiter_agent.py` (refreshes token)
- Re-upload:
  ```bash
  gsutil cp token.json gs://YOUR-BUCKET-NAME/gmail_token.json
  ```

## Regions

Change region by setting environment variable before deployment:

```bash
export GCP_REGION=us-west1  # Oregon
export GCP_REGION=us-east1  # South Carolina
export GCP_REGION=europe-west1  # Belgium
./deploy_to_gcp.sh
```

## View in Console

- **Cloud Functions**: https://console.cloud.google.com/functions/list
- **Cloud Scheduler**: https://console.cloud.google.com/cloudscheduler
- **Cloud Storage**: https://console.cloud.google.com/storage/browser
- **Logs**: https://console.cloud.google.com/logs/query

## Full Documentation

See [GCP_DEPLOYMENT.md](GCP_DEPLOYMENT.md) for detailed information.

## GCP vs AWS

Both work great! Choose based on your preference:

| | GCP | AWS |
|---|-----|-----|
| **Cost** | ~$0.11/month | ~$0.01/month |
| **Setup Time** | 5-10 min (first time) | 2-3 min |
| **Free Tier** | 2M invocations | 1M invocations |
| **Best For** | Google Workspace users | AWS ecosystem users |

**Recommendation**: If you already use Gmail/Google Workspace, GCP is a natural fit. If you prefer cheaper costs, go with AWS.
