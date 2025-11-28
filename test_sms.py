#!/usr/bin/env python3
"""
Test script to verify Twilio SMS is working correctly
"""

import os
from twilio.rest import Client
from dotenv import load_dotenv

load_dotenv()

def test_sms():
    print("Testing Twilio SMS configuration...")
    print("-" * 50)

    # Check environment variables
    account_sid = os.getenv('TWILIO_ACCOUNT_SID')
    auth_token = os.getenv('TWILIO_AUTH_TOKEN')
    from_number = os.getenv('TWILIO_PHONE_NUMBER')
    to_number = os.getenv('YOUR_PHONE_NUMBER')

    if not all([account_sid, auth_token, from_number, to_number]):
        print("Error: Missing Twilio credentials in .env file")
        print("\nRequired variables:")
        print(f"  TWILIO_ACCOUNT_SID: {'✓' if account_sid else '✗'}")
        print(f"  TWILIO_AUTH_TOKEN: {'✓' if auth_token else '✗'}")
        print(f"  TWILIO_PHONE_NUMBER: {'✓' if from_number else '✗'}")
        print(f"  YOUR_PHONE_NUMBER: {'✓' if to_number else '✗'}")
        return

    print(f"From: {from_number}")
    print(f"To: {to_number}")
    print("\nSending test message...")

    try:
        client = Client(account_sid, auth_token)

        message = client.messages.create(
            body="Test message from Recruiter Alert Agent! If you receive this, SMS notifications are working correctly.",
            from_=from_number,
            to=to_number
        )

        print(f"\n✓ Success! Message sent with SID: {message.sid}")
        print(f"Status: {message.status}")
        print("\nCheck your phone for the test message!")

    except Exception as e:
        print(f"\n✗ Error sending SMS: {e}")
        print("\nTroubleshooting tips:")
        print("  1. Verify your Twilio credentials are correct")
        print("  2. Ensure your phone number is verified (for trial accounts)")
        print("  3. Check that your Twilio account has sufficient balance")
        print("  4. Verify phone numbers include country code (e.g., +1234567890)")


if __name__ == '__main__':
    test_sms()
