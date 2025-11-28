#!/bin/bash
# Deploy Recruiter Agent to Google Cloud Functions

set -e

echo "================================================"
echo "Deploying Recruiter Agent to Google Cloud"
echo "================================================"

# Configuration
FUNCTION_NAME="recruiter-email-agent"
REGION="${GCP_REGION:-us-central1}"
RUNTIME="python310"
ENTRY_POINT="recruiter_check"
TIMEOUT=300  # 5 minutes
MEMORY=512   # MB

# Check if gcloud CLI is installed
if ! command -v gcloud &> /dev/null; then
    echo "Error: gcloud CLI is not installed"
    echo "Install it from: https://cloud.google.com/sdk/docs/install"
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

# Get current project
PROJECT_ID=$(gcloud config get-value project 2>/dev/null)
if [ -z "$PROJECT_ID" ]; then
    echo "Error: No GCP project set. Run: gcloud config set project YOUR_PROJECT_ID"
    exit 1
fi

echo "Using GCP Project: $PROJECT_ID"
echo ""

echo "Step 1: Enabling required APIs..."
gcloud services enable cloudfunctions.googleapis.com --project="$PROJECT_ID"
gcloud services enable cloudscheduler.googleapis.com --project="$PROJECT_ID"
gcloud services enable cloudbuild.googleapis.com --project="$PROJECT_ID"

echo ""
echo "Step 2: Creating GCS bucket for token storage..."
BUCKET_NAME="${FUNCTION_NAME}-tokens-${PROJECT_ID}"
gsutil mb -p "$PROJECT_ID" -l "$REGION" "gs://${BUCKET_NAME}" 2>/dev/null || echo "Bucket already exists"

echo ""
echo "Step 3: Uploading Gmail credentials and tokens to GCS..."
gsutil cp credentials.json "gs://${BUCKET_NAME}/gmail_credentials.json"
gsutil cp token.json "gs://${BUCKET_NAME}/gmail_token.json"

if [ -f "processed_emails.json" ]; then
    gsutil cp processed_emails.json "gs://${BUCKET_NAME}/processed_emails.json"
fi

echo ""
echo "Step 4: Preparing deployment package..."
mkdir -p gcp_deploy
cp main.py gcp_deploy/
cp recruiter_agent.py gcp_deploy/
cp requirements_gcp.txt gcp_deploy/requirements.txt

cd gcp_deploy

echo ""
echo "Step 5: Deploying Cloud Function..."
gcloud functions deploy "$FUNCTION_NAME" \
    --gen2 \
    --runtime="$RUNTIME" \
    --region="$REGION" \
    --source=. \
    --entry-point="$ENTRY_POINT" \
    --trigger-http \
    --allow-unauthenticated \
    --timeout="${TIMEOUT}s" \
    --memory="${MEMORY}MB" \
    --set-env-vars="ANTHROPIC_API_KEY=${ANTHROPIC_API_KEY},TWILIO_ACCOUNT_SID=${TWILIO_ACCOUNT_SID},TWILIO_AUTH_TOKEN=${TWILIO_AUTH_TOKEN},TWILIO_PHONE_NUMBER=${TWILIO_PHONE_NUMBER},YOUR_PHONE_NUMBER=${YOUR_PHONE_NUMBER},GCS_BUCKET_NAME=${BUCKET_NAME}" \
    --project="$PROJECT_ID"

cd ..
rm -rf gcp_deploy

# Get the function URL
FUNCTION_URL=$(gcloud functions describe "$FUNCTION_NAME" \
    --region="$REGION" \
    --gen2 \
    --format="value(serviceConfig.uri)" \
    --project="$PROJECT_ID")

echo ""
echo "Step 6: Setting up Cloud Scheduler for hourly execution..."

# Check if App Engine app exists (required for Cloud Scheduler)
if ! gcloud app describe --project="$PROJECT_ID" >/dev/null 2>&1; then
    echo "Creating App Engine app (required for Cloud Scheduler)..."
    echo "This may take a few minutes..."
    gcloud app create --region="$REGION" --project="$PROJECT_ID" || echo "App Engine setup needed"
fi

# Create or update Cloud Scheduler job
JOB_NAME="${FUNCTION_NAME}-hourly"
SCHEDULE="0 * * * *"  # Every hour

if gcloud scheduler jobs describe "$JOB_NAME" --location="$REGION" --project="$PROJECT_ID" >/dev/null 2>&1; then
    echo "Updating existing Cloud Scheduler job..."
    gcloud scheduler jobs update http "$JOB_NAME" \
        --location="$REGION" \
        --schedule="$SCHEDULE" \
        --uri="$FUNCTION_URL" \
        --http-method=GET \
        --project="$PROJECT_ID"
else
    echo "Creating new Cloud Scheduler job..."
    gcloud scheduler jobs create http "$JOB_NAME" \
        --location="$REGION" \
        --schedule="$SCHEDULE" \
        --uri="$FUNCTION_URL" \
        --http-method=GET \
        --project="$PROJECT_ID"
fi

echo ""
echo "================================================"
echo "✓ Deployment Complete!"
echo "================================================"
echo ""
echo "Project ID: $PROJECT_ID"
echo "GCS Bucket: gs://$BUCKET_NAME"
echo "Cloud Function: $FUNCTION_NAME"
echo "Region: $REGION"
echo "Function URL: $FUNCTION_URL"
echo "Schedule: Every hour"
echo ""
echo "To test the function now:"
echo "  gcloud functions call $FUNCTION_NAME --region=$REGION --gen2"
echo ""
echo "Or test via HTTP:"
echo "  curl \"$FUNCTION_URL\""
echo ""
echo "To view logs:"
echo "  gcloud functions logs read $FUNCTION_NAME --region=$REGION --gen2 --limit=50"
echo ""
echo "To pause the hourly schedule:"
echo "  gcloud scheduler jobs pause $JOB_NAME --location=$REGION"
echo ""
echo "To resume the hourly schedule:"
echo "  gcloud scheduler jobs resume $JOB_NAME --location=$REGION"
echo ""
echo "To delete everything:"
echo "  ./cleanup_gcp.sh"
echo ""
