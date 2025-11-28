#!/usr/bin/env python3
"""
Recruiter Email Alert Agent
Monitors Gmail for recruiter messages and sends SMS alerts via Twilio
"""

import os
import json
import pickle
from datetime import datetime, timedelta
from pathlib import Path
from typing import List, Dict, Optional

from google.auth.transport.requests import Request
from google.oauth2.credentials import Credentials
from google_auth_oauthlib.flow import InstalledAppFlow
from googleapiclient.discovery import build
from googleapiclient.errors import HttpError

from anthropic import Anthropic
from twilio.rest import Client
from dotenv import load_dotenv

# Load environment variables
load_dotenv()

# Gmail API scopes
SCOPES = ['https://www.googleapis.com/auth/gmail.readonly']

# File to track processed emails
PROCESSED_EMAILS_FILE = 'processed_emails.json'


class RecruiterEmailAgent:
    def __init__(self):
        self.anthropic_client = Anthropic(api_key=os.getenv('ANTHROPIC_API_KEY'))
        self.twilio_client = Client(
            os.getenv('TWILIO_ACCOUNT_SID'),
            os.getenv('TWILIO_AUTH_TOKEN')
        )
        self.twilio_number = os.getenv('TWILIO_PHONE_NUMBER')
        self.your_number = os.getenv('YOUR_PHONE_NUMBER')
        self.gmail_service = None
        self.processed_emails = self.load_processed_emails()

    def load_processed_emails(self) -> set:
        """Load set of already processed email IDs"""
        if Path(PROCESSED_EMAILS_FILE).exists():
            with open(PROCESSED_EMAILS_FILE, 'r') as f:
                return set(json.load(f))
        return set()

    def save_processed_emails(self):
        """Save processed email IDs to file"""
        with open(PROCESSED_EMAILS_FILE, 'w') as f:
            json.dump(list(self.processed_emails), f)

    def authenticate_gmail(self):
        """Authenticate with Gmail API"""
        creds = None

        # Load saved credentials
        if Path('token.json').exists():
            creds = Credentials.from_authorized_user_file('token.json', SCOPES)

        # If no valid credentials, authenticate
        if not creds or not creds.valid:
            if creds and creds.expired and creds.refresh_token:
                creds.refresh(Request())
            else:
                if not Path('credentials.json').exists():
                    raise FileNotFoundError(
                        "credentials.json not found. Please download it from Google Cloud Console."
                    )
                flow = InstalledAppFlow.from_client_secrets_file('credentials.json', SCOPES)
                creds = flow.run_local_server(port=8080)

            # Save credentials for next run
            with open('token.json', 'w') as token:
                token.write(creds.to_json())

        self.gmail_service = build('gmail', 'v1', credentials=creds)

    def get_todays_emails(self) -> List[Dict]:
        """Fetch emails from today only"""
        try:
            # Get today's date in YYYY/MM/DD format for Gmail search
            today = datetime.now().strftime('%Y/%m/%d')

            # Search query for today's unread emails
            query = f'after:{today} is:unread'

            results = self.gmail_service.users().messages().list(
                userId='me',
                q=query,
                maxResults=50
            ).execute()

            messages = results.get('messages', [])

            emails = []
            for message in messages:
                # Skip if already processed
                if message['id'] in self.processed_emails:
                    continue

                # Get full message details
                msg = self.gmail_service.users().messages().get(
                    userId='me',
                    id=message['id'],
                    format='full'
                ).execute()

                emails.append(self.parse_email(msg))

            return emails

        except HttpError as error:
            print(f'An error occurred: {error}')
            return []

    def parse_email(self, message: Dict) -> Dict:
        """Parse Gmail API message into a structured format"""
        headers = message['payload']['headers']

        email_data = {
            'id': message['id'],
            'subject': '',
            'from': '',
            'date': '',
            'snippet': message.get('snippet', ''),
            'body': ''
        }

        # Extract headers
        for header in headers:
            name = header['name'].lower()
            if name == 'subject':
                email_data['subject'] = header['value']
            elif name == 'from':
                email_data['from'] = header['value']
            elif name == 'date':
                email_data['date'] = header['value']

        # Extract body
        if 'parts' in message['payload']:
            for part in message['payload']['parts']:
                if part['mimeType'] == 'text/plain':
                    import base64
                    body_data = part['body'].get('data', '')
                    if body_data:
                        email_data['body'] = base64.urlsafe_b64decode(body_data).decode('utf-8')
                        break
        elif 'body' in message['payload'] and 'data' in message['payload']['body']:
            import base64
            body_data = message['payload']['body']['data']
            email_data['body'] = base64.urlsafe_b64decode(body_data).decode('utf-8')

        return email_data

    def is_recruiter_email(self, email: Dict) -> tuple[bool, Optional[str]]:
        """Use Claude AI to determine if email is from a recruiter"""
        prompt = f"""Analyze this email and determine if it's from a recruiter or about a job opportunity.

Subject: {email['subject']}
From: {email['from']}
Body snippet: {email['snippet']}

Respond with JSON in this exact format:
{{"is_recruiter": true/false, "reason": "brief explanation", "job_title": "title if mentioned or null"}}

Consider it a recruiter email if it:
- Is from a recruiter, hiring manager, or talent acquisition person
- Contains job opportunities, interview invitations, or career opportunities
- Mentions specific job openings or roles
- Is from LinkedIn, Indeed, or other job platforms with opportunities

Do not consider it a recruiter email if it's:
- Marketing emails from job sites
- Generic newsletters
- Automated notifications about profile views
- Spam or promotional content"""

        try:
            message = self.anthropic_client.messages.create(
                model="claude-sonnet-4-5-20250929",
                max_tokens=300,
                messages=[{"role": "user", "content": prompt}]
            )

            response_text = message.content[0].text
            print(f"  AI Response: {response_text}")

            # Strip markdown code blocks if present
            if response_text.strip().startswith('```'):
                # Remove ```json or ``` from start and ``` from end
                response_text = response_text.strip()
                response_text = response_text.split('```')[1]
                if response_text.startswith('json'):
                    response_text = response_text[4:]
                response_text = response_text.strip()

            # Parse JSON response
            result = json.loads(response_text)

            if result['is_recruiter']:
                job_info = f" - {result['job_title']}" if result.get('job_title') else ""
                summary = f"{result['reason']}{job_info}"
                return True, summary

            return False, None

        except Exception as e:
            print(f"  ✗ Error analyzing email: {e}")
            return False, None

    def send_sms_alert(self, email: Dict, summary: str):
        """Send SMS alert via Twilio"""
        message_body = f"""New Recruiter Email!

From: {email['from']}
Subject: {email['subject']}

{summary}

Check your email for details."""

        try:
            message = self.twilio_client.messages.create(
                body=message_body,
                from_=self.twilio_number,
                to=self.your_number
            )
            print(f"SMS sent successfully: {message.sid}")
        except Exception as e:
            print(f"Error sending SMS: {e}")

    def run(self):
        """Main execution flow"""
        print(f"[{datetime.now().strftime('%Y-%m-%d %H:%M:%S')}] Starting recruiter email check...")

        # Authenticate with Gmail
        self.authenticate_gmail()

        # Get today's emails
        emails = self.get_todays_emails()
        print(f"Found {len(emails)} unprocessed emails from today to check")

        recruiter_count = 0

        # Check each email
        for email in emails:
            print(f"\nChecking: {email['subject'][:50]}...")
            print(f"  From: {email['from'][:50]}...")
            print(f"  Snippet: {email['snippet'][:80]}...")

            is_recruiter, summary = self.is_recruiter_email(email)

            if is_recruiter:
                print(f"  ✓ Recruiter email detected!")
                print(f"  Summary: {summary}")
                self.send_sms_alert(email, summary)
                recruiter_count += 1
            else:
                print(f"  ✗ Not identified as recruiter email")

            # Mark as processed
            self.processed_emails.add(email['id'])

        # Save processed emails
        self.save_processed_emails()

        print(f"Check complete: {recruiter_count} recruiter email(s) found")
        print("-" * 60)


def main():
    agent = RecruiterEmailAgent()
    agent.run()


if __name__ == '__main__':
    main()
