# Quick Guide: Push to GitHub Safely

Follow these steps to push your recruiter agent to GitHub without exposing secrets.

## Before You Start

Your project is already configured with:
- ✅ Enhanced `.gitignore` (blocks all sensitive files)
- ✅ `.env.example` (safe template without real credentials)
- ✅ Security scanner script
- ✅ Comprehensive documentation

## Step-by-Step Push (5 Minutes)

### 1. Run Security Scan

```bash
cd /Users/blackbox/Projects/claude/recruiter-alert-agent
./scan_for_secrets.sh
```

**Expected output:** `✓ All checks passed! Safe to commit.`

If you see errors, fix them before continuing!

### 2. Initialize Git (if not done)

```bash
git init
```

### 3. Add All Files

```bash
git add .
```

The `.gitignore` will automatically exclude:
- `.env` (your real API keys)
- `credentials.json` (Gmail secrets)
- `token.json` (Gmail access token)
- `processed_emails.json` (tracking data)
- Log files
- Deployment artifacts

### 4. Verify What's Being Committed

```bash
# See what files will be committed
git status

# You should see things like:
# - *.py files
# - *.sh scripts
# - *.md documentation
# - .env.example
# - requirements.txt

# You should NOT see:
# - .env
# - credentials.json
# - token.json
```

### 5. Create First Commit

```bash
git commit -m "Initial commit: AI-powered recruiter email alert agent

Features:
- Claude AI for intelligent email detection
- SMS alerts via Twilio
- AWS Lambda & GCP Cloud Functions deployment
- Local cron support
- Comprehensive security and documentation"
```

### 6. Create GitHub Repository

**Option A: Using GitHub Website**

1. Go to https://github.com/new
2. Repository name: `recruiter-alert-agent`
3. Choose: **Private** (recommended) or Public
4. DO NOT initialize with README (you have one)
5. Click "Create repository"
6. Copy the URL shown

**Option B: Using GitHub CLI (Easier)**

```bash
# Install GitHub CLI if needed
brew install gh

# Login
gh auth login

# Create private repository and push
gh repo create recruiter-alert-agent --private --source=. --push

# Done! Your repo is created and code is pushed
```

### 7. Push to GitHub (if using Option A)

```bash
# Add GitHub as remote
git remote add origin https://github.com/YOUR_USERNAME/recruiter-alert-agent.git

# Set main branch
git branch -M main

# Push
git push -u origin main
```

## Done! 🎉

Your code is now safely on GitHub without any secrets exposed.

## Verify Security

Check your GitHub repository:

1. Go to your repository URL
2. Look at the files - you should see:
   - ✅ README.md
   - ✅ Python scripts
   - ✅ .env.example (template)
   - ❌ NO .env file
   - ❌ NO credentials.json
   - ❌ NO token.json

## For Future Commits

Every time you make changes:

```bash
# 1. Run security scan
./scan_for_secrets.sh

# 2. Add and commit
git add .
git commit -m "Your commit message"

# 3. Push
git push
```

## If You Want to Make It Public

Initially creating it private? You can make it public later:

```bash
# Via GitHub CLI
gh repo edit --visibility public

# Or via website:
# Settings → Danger Zone → Change visibility → Make public
```

## Invite Collaborators (Private Repo)

```bash
# Via GitHub CLI
gh repo add-collaborator USERNAME

# Or via website:
# Settings → Collaborators → Add people
```

## Clone on Another Machine

```bash
# Clone your repository
git clone https://github.com/YOUR_USERNAME/recruiter-alert-agent.git
cd recruiter-alert-agent

# Create .env file with your credentials
cp .env.example .env
nano .env  # Add your real API keys

# Set up Gmail credentials
# (Download credentials.json from Google Cloud Console)

# Run initial setup
python3 -m venv venv
source venv/bin/activate
pip install -r requirements.txt
python recruiter_agent.py  # Creates token.json
```

## What's Safe to Share?

### ✅ Safe to commit:
- All `.py` files
- All `.sh` scripts
- All `.md` documentation
- `.gitignore`
- `requirements.txt`
- `.env.example` (template with NO real values)
- Screenshots/images (if no sensitive info)

### ❌ NEVER commit:
- `.env` - Real API keys
- `credentials.json` - Gmail OAuth secrets
- `token.json` - Gmail access token
- Any file with real phone numbers/emails
- Log files with sensitive data
- `processed_emails.json` - Personal tracking

## Emergency: I Accidentally Pushed Secrets!

### If you JUST pushed (< 1 minute ago):

```bash
# 1. Delete last commit locally
git reset --hard HEAD~1

# 2. Force push
git push --force

# 3. Rotate ALL credentials immediately!
```

### If it's been longer:

1. **Immediately rotate ALL credentials:**
   - Anthropic API key: https://console.anthropic.com/settings/keys
   - Twilio credentials: https://console.twilio.com/
   - Gmail OAuth: Delete and recreate in Google Cloud Console

2. **Clean git history:**
   ```bash
   brew install bfg
   bfg --delete-files credentials.json
   git reflog expire --expire=now --all
   git gc --prune=now --aggressive
   git push --force
   ```

3. **Update deployments** with new credentials

4. **Monitor for suspicious activity**

## GitHub Actions (Optional)

Want to auto-deploy on push? See the documentation for setting up CI/CD pipelines.

## Questions?

See full documentation: [GITHUB_SECURITY.md](GITHUB_SECURITY.md)

## Quick Commands

```bash
# Scan before committing
./scan_for_secrets.sh

# See what will be committed
git status
git diff --cached --name-only

# Verify sensitive files are ignored
git check-ignore .env credentials.json token.json

# Create and push (using GitHub CLI)
gh repo create recruiter-alert-agent --private --source=. --push

# Regular workflow
./scan_for_secrets.sh && git add . && git commit -m "Update" && git push
```

---

**Remember:** When in doubt, run `./scan_for_secrets.sh` before pushing!
