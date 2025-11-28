"""
Google Cloud Functions handler for Recruiter Email Alert Agent
"""

import os
import json
from datetime import datetime
from google.cloud import storage
from recruiter_agent import RecruiterEmailAgent

# Initialize GCS client for storing OAuth tokens
storage_client = storage.Client()
BUCKET_NAME = os.getenv('GCS_BUCKET_NAME')
TOKEN_BLOB_NAME = 'gmail_token.json'
PROCESSED_EMAILS_BLOB_NAME = 'processed_emails.json'


def download_from_gcs(blob_name, local_path):
    """Download file from GCS to local Cloud Functions storage"""
    try:
        bucket = storage_client.bucket(BUCKET_NAME)
        blob = bucket.blob(blob_name)
        blob.download_to_filename(local_path)
        return True
    except Exception as e:
        print(f"Error downloading {blob_name} from GCS: {e}")
        return False


def upload_to_gcs(local_path, blob_name):
    """Upload file from local Cloud Functions storage to GCS"""
    try:
        bucket = storage_client.bucket(BUCKET_NAME)
        blob = bucket.blob(blob_name)
        blob.upload_from_filename(local_path)
        return True
    except Exception as e:
        print(f"Error uploading {blob_name} to GCS: {e}")
        return False


def recruiter_check(request):
    """
    HTTP Cloud Function entry point
    Triggered by Cloud Scheduler

    Args:
        request (flask.Request): HTTP request object
    Returns:
        The response text or any set of values that can be turned into a
        Response object using `make_response`
    """
    print(f"[{datetime.now().strftime('%Y-%m-%d %H:%M:%S')}] Cloud Function execution started")

    try:
        # Download Gmail token from GCS if it exists
        token_path = '/tmp/token.json'
        if download_from_gcs(TOKEN_BLOB_NAME, token_path):
            print("Gmail token downloaded from GCS")
        else:
            print("No existing Gmail token found in GCS - initial setup required")
            return ('Gmail token not found. Please run initial setup.', 500)

        # Download processed emails tracking file
        processed_path = '/tmp/processed_emails.json'
        download_from_gcs(PROCESSED_EMAILS_BLOB_NAME, processed_path)

        # Download credentials.json from GCS
        credentials_path = '/tmp/credentials.json'
        if not download_from_gcs('gmail_credentials.json', credentials_path):
            print("Gmail credentials not found in GCS")
            return ('Gmail credentials not found in GCS', 500)

        # Change working directory to /tmp
        os.chdir('/tmp')

        # Run the recruiter agent
        agent = RecruiterEmailAgent()
        agent.run()

        # Upload updated token back to GCS (in case it was refreshed)
        if os.path.exists(token_path):
            upload_to_gcs(token_path, TOKEN_BLOB_NAME)
            print("Updated token uploaded to GCS")

        # Upload updated processed emails list
        if os.path.exists(processed_path):
            upload_to_gcs(processed_path, PROCESSED_EMAILS_BLOB_NAME)
            print("Updated processed emails list uploaded to GCS")

        return ('Recruiter email check completed successfully', 200)

    except Exception as e:
        print(f"Error in recruiter_check: {e}")
        import traceback
        traceback.print_exc()
        return (f'Error: {str(e)}', 500)
