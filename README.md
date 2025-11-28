# Recruiter Email Alert Agent

An AI-powered agent that automatically monitors your Gmail inbox for recruiter messages and sends SMS alerts to your phone using Claude AI and Twilio.

## Features

- Monitors Gmail inbox for new recruiter emails
- Uses Claude AI to intelligently identify recruiter messages
- Sends SMS alerts via Twilio with email summary
- Runs automatically on your schedule (hourly, daily, etc.)
- Tracks processed emails to avoid duplicate alerts
- Deploy locally (cron) or to AWS Lambda (serverless)

## Prerequisites

- Python 3.8 or higher
- Gmail account
- Google Cloud project with Gmail API enabled
- Anthropic API key (for Claude AI)
- Twilio account with SMS capability

## Setup Instructions

### 1. Install Dependencies

```bash
cd recruiter-alert-agent
python3 -m venv venv
source venv/bin/activate  # On Windows: venv\Scripts\activate
pip install -r requirements.txt
```

### 2. Set Up Gmail API

1. Go to [Google Cloud Console](https://console.cloud.google.com/)
2. Create a new project or select an existing one
3. Enable the Gmail API:
   - Go to "APIs & Services" > "Library"
   - Search for "Gmail API" and click "Enable"
4. Create credentials:
   - Go to "APIs & Services" > "Credentials"
   - Click "Create Credentials" > "OAuth client ID"
   - Choose "Desktop app" as application type
   - Download the credentials file
5. Rename the downloaded file to `credentials.json` and place it in this directory

### 3. Get Anthropic API Key

1. Sign up at [Anthropic Console](https://console.anthropic.com/)
2. Navigate to API Keys section
3. Create a new API key and copy it

### 4. Set Up Twilio

1. Sign up at [Twilio](https://www.twilio.com/)
2. Get a phone number with SMS capability
3. Note your Account SID and Auth Token from the dashboard

### 5. Configure Environment Variables

1. Copy the example environment file:
   ```bash
   cp .env.example .env
   ```

2. Edit `.env` and fill in your credentials:
   ```bash
   ANTHROPIC_API_KEY=sk-ant-xxxxx
   TWILIO_ACCOUNT_SID=ACxxxxx
   TWILIO_AUTH_TOKEN=xxxxx
   TWILIO_PHONE_NUMBER=+1234567890
   YOUR_PHONE_NUMBER=+1234567890
   ```

### 6. First Run and Authentication

Run the script manually for the first time to authenticate with Gmail:

```bash
python recruiter_agent.py
```

This will:
- Open a browser window for Gmail authentication
- Save credentials to `token.json` for future runs
- Check your recent emails and send alerts if recruiter emails are found

### 7. Set Up Automation

Choose your deployment method:

**Option A: AWS Lambda** - Serverless, runs every hour, ~$0.01/month
→ See [QUICK_START_AWS.md](QUICK_START_AWS.md) for simple 3-command deployment
→ See [AWS_DEPLOYMENT.md](AWS_DEPLOYMENT.md) for full documentation

**Option B: Google Cloud Platform** - Serverless, runs every hour, ~$0.11/month
→ See [QUICK_START_GCP.md](QUICK_START_GCP.md) for simple 2-command deployment
→ See [GCP_DEPLOYMENT.md](GCP_DEPLOYMENT.md) for full documentation

**Option C: Local Cron Job** - Runs on your Mac, free
→ Continue below for setup instructions

**Need help deciding?** See [DEPLOYMENT_COMPARISON.md](DEPLOYMENT_COMPARISON.md) for a detailed comparison.

---

#### Option C: Local Cron Setup (macOS/Linux)

1. Get the full path to your Python executable:
   ```bash
   which python
   # Example output: /Users/blackbox/Projects/claude/recruiter-alert-agent/venv/bin/python
   ```

2. Get the full path to the script directory:
   ```bash
   pwd
   # Example output: /Users/blackbox/Projects/claude/recruiter-alert-agent
   ```

3. Open crontab editor:
   ```bash
   crontab -e
   ```

4. Add this line (runs daily at 9 AM):
   ```
   0 9 * * * cd /Users/blackbox/Projects/claude/recruiter-alert-agent && /Users/blackbox/Projects/claude/recruiter-alert-agent/venv/bin/python recruiter_agent.py >> /Users/blackbox/Projects/claude/recruiter-alert-agent/agent.log 2>&1
   ```

   To run multiple times per day (e.g., 9 AM and 6 PM):
   ```
   0 9,18 * * * cd /Users/blackbox/Projects/claude/recruiter-alert-agent && /Users/blackbox/Projects/claude/recruiter-alert-agent/venv/bin/python recruiter_agent.py >> /Users/blackbox/Projects/claude/recruiter-alert-agent/agent.log 2>&1
   ```

5. Save and exit (in vim: press `Esc`, type `:wq`, press `Enter`)

6. Verify the cron job is set:
   ```bash
   crontab -l
   ```

#### On Windows (using Task Scheduler):

1. Open Task Scheduler
2. Click "Create Basic Task"
3. Name: "Recruiter Email Agent"
4. Trigger: Daily at your preferred time
5. Action: Start a program
   - Program: `C:\Path\To\venv\Scripts\python.exe`
   - Arguments: `recruiter_agent.py`
   - Start in: `C:\Path\To\recruiter-alert-agent`
6. Finish and test the task

## Usage

### Manual Run
```bash
python recruiter_agent.py
```

### Check Logs (if using cron)
```bash
tail -f agent.log
```

### Test SMS (optional test script)

Create a test file to verify Twilio is working:

```python
from twilio.rest import Client
from dotenv import load_dotenv
import os

load_dotenv()

client = Client(os.getenv('TWILIO_ACCOUNT_SID'), os.getenv('TWILIO_AUTH_TOKEN'))

message = client.messages.create(
    body="Test message from Recruiter Alert Agent",
    from_=os.getenv('TWILIO_PHONE_NUMBER'),
    to=os.getenv('YOUR_PHONE_NUMBER')
)

print(f"Test message sent: {message.sid}")
```

## How It Works

1. **Email Fetching**: Connects to Gmail API and fetches unread emails from the current day only
2. **AI Analysis**: Sends each email to Claude AI to determine if it's from a recruiter
3. **Smart Detection**: Claude analyzes subject, sender, and content to identify:
   - Job opportunities
   - Interview invitations
   - Recruiter outreach
   - Career opportunities
4. **SMS Alert**: Sends a text message with email summary and sender info
5. **Tracking**: Saves processed email IDs to avoid duplicate alerts

## Customization

### Customize AI Detection

Modify the prompt in `recruiter_agent.py:163-182` to adjust what types of emails trigger alerts.

### Add Email Filters

Modify the Gmail search query in `recruiter_agent.py:91`:
```python
query = f'after:{today} is:unread -from:noreply'  # Exclude noreply addresses
```

### Run Multiple Times Per Day

The agent only checks today's emails, so you can safely run it multiple times per day. Edit your cron job to run more frequently:
```bash
# Run at 9 AM and 6 PM
0 9,18 * * * cd /path/to/recruiter-alert-agent && /path/to/venv/bin/python recruiter_agent.py >> agent.log 2>&1
```

## Troubleshooting

### Gmail Authentication Issues
- Delete `token.json` and run the script again to re-authenticate
- Ensure Gmail API is enabled in Google Cloud Console

### No Emails Found
- Check that you have unread emails from today
- Verify Gmail API permissions in your Google account settings

### SMS Not Sending
- Verify Twilio credentials in `.env`
- Check Twilio account balance
- Ensure your phone number is verified in Twilio (trial accounts)

### Cron Job Not Running
- Check cron logs: `grep CRON /var/log/syslog` (Linux) or `log show --predicate 'process == "cron"' --last 1d` (macOS)
- Ensure full paths are used in crontab
- Check `agent.log` for errors

## Security Notes

- Never commit `.env`, `credentials.json`, or `token.json` to version control
- Keep your API keys secure and rotate them periodically
- Review Gmail API scopes - this uses read-only access
- Consider using app-specific passwords if you have 2FA enabled

## Cost Considerations

- **Gmail API**: Free (quota: 1 billion requests/day)
- **Claude API**: Pay per use (~$0.003 per email analyzed)
- **Twilio SMS**: ~$0.0079 per SMS in the US

For 10 recruiter emails/day: ~$0.03/day for Claude + ~$0.08/day for SMS = ~$3.30/month

## License

MIT License - feel free to modify and use as needed.
