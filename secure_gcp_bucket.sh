#!/bin/bash
# Harden GCS bucket security for recruiter agent

set -e

FUNCTION_NAME="recruiter-email-agent"
REGION="${GCP_REGION:-us-central1}"

echo "================================================"
echo "Hardening GCS Bucket Security"
echo "================================================"
echo ""

# Get current project
PROJECT_ID=$(gcloud config get-value project 2>/dev/null)
if [ -z "$PROJECT_ID" ]; then
    echo "Error: No GCP project set"
    exit 1
fi

# Get bucket name from Cloud Function
BUCKET_NAME=$(gcloud functions describe "$FUNCTION_NAME" \
    --region="$REGION" \
    --gen2 \
    --format="value(serviceConfig.environmentVariables.GCS_BUCKET_NAME)" \
    --project="$PROJECT_ID" 2>/dev/null)

if [ -z "$BUCKET_NAME" ]; then
    echo "Error: Could not find bucket name. Is the function deployed?"
    exit 1
fi

echo "Securing bucket: $BUCKET_NAME"
echo ""

echo "Step 1: Removing public access..."
gsutil iam ch -d allUsers "gs://${BUCKET_NAME}" 2>/dev/null || echo "  No allUsers access to remove"
gsutil iam ch -d allAuthenticatedUsers "gs://${BUCKET_NAME}" 2>/dev/null || echo "  No allAuthenticatedUsers access to remove"

echo ""
echo "Step 2: Enforcing private access policy..."
gsutil pap set enforced "gs://${BUCKET_NAME}"

echo ""
echo "Step 3: Enabling uniform bucket-level access..."
gsutil uniformbucketlevelaccess set on "gs://${BUCKET_NAME}"

echo ""
echo "Step 4: Adding object versioning (protects against accidental deletion)..."
gsutil versioning set on "gs://${BUCKET_NAME}"

echo ""
echo "Step 5: Setting lifecycle policy (auto-delete old versions after 30 days)..."
cat > /tmp/lifecycle.json <<EOF
{
  "lifecycle": {
    "rule": [
      {
        "action": {"type": "Delete"},
        "condition": {
          "numNewerVersions": 3,
          "daysSinceNoncurrentTime": 30
        }
      }
    ]
  }
}
EOF

gsutil lifecycle set /tmp/lifecycle.json "gs://${BUCKET_NAME}"
rm /tmp/lifecycle.json

echo ""
echo "Step 6: Enabling encryption at rest..."
echo "  (Already enabled by default with Google-managed keys)"

echo ""
echo "Step 7: Checking current IAM policy..."
echo ""
gsutil iam get "gs://${BUCKET_NAME}"

echo ""
echo "================================================"
echo "✓ Security Hardening Complete!"
echo "================================================"
echo ""
echo "Security features enabled:"
echo "  ✓ No public access"
echo "  ✓ Public access prevention enforced"
echo "  ✓ Uniform bucket-level access"
echo "  ✓ Object versioning (rollback protection)"
echo "  ✓ Lifecycle management (auto-cleanup)"
echo "  ✓ Encryption at rest"
echo ""
echo "Your data is now secure with multiple layers of protection."
echo ""
