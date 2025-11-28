"""
AWS Lambda handler for Recruiter Email Alert Agent
"""

import os
import json
import boto3
from datetime import datetime
from recruiter_agent import RecruiterEmailAgent

# Initialize S3 client for storing OAuth tokens
s3_client = boto3.client('s3')
S3_BUCKET = os.getenv('S3_BUCKET_NAME')
TOKEN_S3_KEY = 'gmail_token.json'
PROCESSED_EMAILS_S3_KEY = 'processed_emails.json'


def download_from_s3(key, local_path):
    """Download file from S3 to local Lambda storage"""
    try:
        s3_client.download_file(S3_BUCKET, key, local_path)
        return True
    except s3_client.exceptions.NoSuchKey:
        return False
    except Exception as e:
        print(f"Error downloading {key} from S3: {e}")
        return False


def upload_to_s3(local_path, key):
    """Upload file from local Lambda storage to S3"""
    try:
        s3_client.upload_file(local_path, S3_BUCKET, key)
        return True
    except Exception as e:
        print(f"Error uploading {key} to S3: {e}")
        return False


def lambda_handler(event, context):
    """
    AWS Lambda handler function
    Triggered by EventBridge (CloudWatch Events) on a schedule
    """
    print(f"[{datetime.now().strftime('%Y-%m-%d %H:%M:%S')}] Lambda execution started")

    try:
        # Download Gmail token from S3 if it exists
        token_path = '/tmp/token.json'
        if download_from_s3(TOKEN_S3_KEY, token_path):
            print("Gmail token downloaded from S3")
        else:
            print("No existing Gmail token found in S3 - initial setup required")
            return {
                'statusCode': 500,
                'body': json.dumps('Gmail token not found. Please run initial setup.')
            }

        # Download processed emails tracking file
        processed_path = '/tmp/processed_emails.json'
        download_from_s3(PROCESSED_EMAILS_S3_KEY, processed_path)

        # Download credentials.json from S3
        credentials_path = '/tmp/credentials.json'
        if not download_from_s3('gmail_credentials.json', credentials_path):
            print("Gmail credentials not found in S3")
            return {
                'statusCode': 500,
                'body': json.dumps('Gmail credentials not found in S3')
            }

        # Change working directory to /tmp for Lambda
        os.chdir('/tmp')

        # Run the recruiter agent
        agent = RecruiterEmailAgent()
        agent.run()

        # Upload updated token back to S3 (in case it was refreshed)
        if os.path.exists(token_path):
            upload_to_s3(token_path, TOKEN_S3_KEY)
            print("Updated token uploaded to S3")

        # Upload updated processed emails list
        if os.path.exists(processed_path):
            upload_to_s3(processed_path, PROCESSED_EMAILS_S3_KEY)
            print("Updated processed emails list uploaded to S3")

        return {
            'statusCode': 200,
            'body': json.dumps('Recruiter email check completed successfully')
        }

    except Exception as e:
        print(f"Error in lambda_handler: {e}")
        import traceback
        traceback.print_exc()
        return {
            'statusCode': 500,
            'body': json.dumps(f'Error: {str(e)}')
        }
