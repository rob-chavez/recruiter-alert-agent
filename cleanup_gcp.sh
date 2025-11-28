#!/bin/bash
# Clean up Google Cloud deployment

set -e

FUNCTION_NAME="recruiter-email-agent"
REGION="${GCP_REGION:-us-central1}"
JOB_NAME="${FUNCTION_NAME}-hourly"

echo "Cleaning up Google Cloud deployment..."
echo ""

# Get current project
PROJECT_ID=$(gcloud config get-value project 2>/dev/null)
if [ -z "$PROJECT_ID" ]; then
    echo "Error: No GCP project set"
    exit 1
fi

echo "Using GCP Project: $PROJECT_ID"
echo ""

# Get bucket name from function environment
BUCKET_NAME=$(gcloud functions describe "$FUNCTION_NAME" \
    --region="$REGION" \
    --gen2 \
    --format="value(serviceConfig.environmentVariables.GCS_BUCKET_NAME)" \
    --project="$PROJECT_ID" 2>/dev/null) || BUCKET_NAME="${FUNCTION_NAME}-tokens-${PROJECT_ID}"

# Delete Cloud Scheduler job
echo "Deleting Cloud Scheduler job..."
gcloud scheduler jobs delete "$JOB_NAME" \
    --location="$REGION" \
    --project="$PROJECT_ID" \
    --quiet 2>/dev/null || echo "Job not found"

# Delete Cloud Function
echo "Deleting Cloud Function..."
gcloud functions delete "$FUNCTION_NAME" \
    --region="$REGION" \
    --gen2 \
    --project="$PROJECT_ID" \
    --quiet 2>/dev/null || echo "Function not found"

# Empty and delete GCS bucket
if [ -n "$BUCKET_NAME" ]; then
    echo "Emptying GCS bucket..."
    gsutil -m rm -r "gs://${BUCKET_NAME}/**" 2>/dev/null || echo "Bucket already empty"

    echo "Deleting GCS bucket..."
    gsutil rb "gs://${BUCKET_NAME}" 2>/dev/null || echo "Bucket not found"
fi

# Clean up local files
echo "Cleaning up local files..."
rm -rf gcp_deploy
rm -f output.txt

echo ""
echo "✓ Cleanup complete!"
