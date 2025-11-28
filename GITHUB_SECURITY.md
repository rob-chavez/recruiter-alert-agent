# GitHub Security Guide

A comprehensive guide to safely pushing your recruiter agent to GitHub without exposing credentials.

## Quick Security Checklist

Before pushing to GitHub, verify:
- ✅ `.gitignore` is properly configured
- ✅ No `.env` file is tracked
- ✅ No `credentials.json` or `token.json` files are tracked
- ✅ `.env.example` template is included (safe to commit)
- ✅ README doesn't contain actual API keys
- ✅ Deployment scripts don't hardcode secrets

## Step-by-Step: Safe GitHub Push

### Step 1: Verify .gitignore is Working

```bash
cd /Users/blackbox/Projects/claude/recruiter-alert-agent

# Check what files would be committed
git status

# You should NOT see these files:
# - .env
# - credentials.json
# - token.json
# - processed_emails.json
```

If you see any sensitive files, they're being tracked! Don't commit yet.

### Step 2: Scan for Secrets

Run the security scanner:

```bash
./scan_for_secrets.sh
```

This checks all files for:
- API keys
- Passwords
- Tokens
- Email addresses
- Phone numbers

### Step 3: Create .env.example Template

Your `.env.example` is safe to commit (it has no real values):

```bash
# Verify .env.example has no real credentials
cat .env.example
```

### Step 4: Initialize Git Repository (if not done)

```bash
# Initialize repo
git init

# Add all files (gitignore will exclude secrets)
git add .

# Check what's staged
git status

# Verify no secrets are staged
git diff --cached --name-only
```

### Step 5: Double-Check Before Commit

```bash
# List all staged files
git diff --cached --name-only

# Search staged files for potential secrets
git diff --cached | grep -i -E "(api_key|secret|token|password)" || echo "✓ No obvious secrets found"
```

### Step 6: Commit Safely

```bash
# Create initial commit
git commit -m "Initial commit: Recruiter email alert agent

- AI-powered email monitoring with Claude
- SMS alerts via Twilio
- Supports AWS Lambda, GCP Cloud Functions, and local cron
- Comprehensive deployment scripts and documentation"
```

### Step 7: Create GitHub Repository

Two options:

**Option A: Via GitHub Website**
1. Go to https://github.com/new
2. Create repository (public or private)
3. Don't initialize with README (you already have one)
4. Copy the remote URL

**Option B: Via GitHub CLI**
```bash
# Install GitHub CLI if needed
brew install gh

# Authenticate
gh auth login

# Create repo (private by default)
gh repo create recruiter-alert-agent --private --source=. --push

# Or create public repo
gh repo create recruiter-alert-agent --public --source=. --push
```

### Step 8: Push to GitHub

```bash
# Add remote (if using Option A)
git remote add origin https://github.com/YOUR_USERNAME/recruiter-alert-agent.git

# Push
git branch -M main
git push -u origin main
```

## Files That ARE Safe to Commit

✅ **Safe files:**
- `*.py` (Python scripts)
- `*.sh` (Shell scripts)
- `*.md` (Documentation)
- `.env.example` (Template with no real values)
- `.gitignore`
- `requirements.txt`
- `requirements_gcp.txt`
- README, deployment guides

## Files to NEVER Commit

❌ **NEVER commit:**
- `.env` (contains real API keys!)
- `credentials.json` (Gmail OAuth client secrets)
- `token.json` (Gmail access token)
- `processed_emails.json` (personal tracking data)
- Any file with "secret", "token", "api_key" in name
- Log files (may contain sensitive data)

## If You Accidentally Commit Secrets

### Option 1: Delete Last Commit (if not pushed)

```bash
# Undo last commit (keeps files)
git reset HEAD~1

# Fix .gitignore
# Remove secret files
# Commit again
```

### Option 2: Remove Secret from History (if pushed)

```bash
# Install BFG Repo Cleaner
brew install bfg

# Remove specific file from all history
bfg --delete-files credentials.json

# Or remove text patterns
bfg --replace-text passwords.txt  # File with patterns to remove

# Force push (DANGEROUS - only if repo is not shared)
git push --force
```

### Option 3: Rotate All Credentials

**If secrets were pushed to public repo:**

1. **Immediately rotate ALL credentials:**
   ```bash
   # Anthropic: Generate new API key
   # Visit: https://console.anthropic.com/settings/keys

   # Twilio: Generate new Auth Token
   # Visit: https://console.twilio.com/

   # Gmail: Delete OAuth client, create new one
   # Visit: https://console.cloud.google.com/apis/credentials
   ```

2. Update your local `.env` with new credentials

3. Redeploy to AWS/GCP with new credentials

## GitHub Repository Settings

### Make Repository Private

If your repo is public and you want it private:

```bash
# Via GitHub CLI
gh repo edit --visibility private

# Or via website:
# Settings → Danger Zone → Change visibility → Make private
```

### Add Repository Secrets (for GitHub Actions)

If you set up CI/CD:

```bash
# Via GitHub CLI
gh secret set ANTHROPIC_API_KEY
gh secret set TWILIO_ACCOUNT_SID
gh secret set TWILIO_AUTH_TOKEN

# Or via website:
# Settings → Secrets and variables → Actions → New repository secret
```

## Set Up Pre-Commit Hooks

Automatically check for secrets before committing:

```bash
# Install pre-commit
pip install pre-commit

# Create .pre-commit-config.yaml
cat > .pre-commit-config.yaml <<EOF
repos:
  - repo: https://github.com/pre-commit/pre-commit-hooks
    rev: v4.5.0
    hooks:
      - id: check-added-large-files
      - id: check-merge-conflict
      - id: detect-private-key
      - id: check-json
      - id: check-yaml

  - repo: https://github.com/Yelp/detect-secrets
    rev: v1.4.0
    hooks:
      - id: detect-secrets
        args: ['--baseline', '.secrets.baseline']
EOF

# Install hooks
pre-commit install

# Run manually
pre-commit run --all-files
```

## Scan Repository for Leaked Secrets

### Using git-secrets

```bash
# Install git-secrets
brew install git-secrets

# Set up for repo
cd /Users/blackbox/Projects/claude/recruiter-alert-agent
git secrets --install

# Add patterns to prevent
git secrets --register-aws
git secrets --add 'sk-ant-[a-zA-Z0-9]{40,}'  # Anthropic API keys
git secrets --add 'AC[a-z0-9]{32}'  # Twilio Account SID
git secrets --add '[0-9]{10,}'  # Phone numbers

# Scan repository
git secrets --scan

# Scan history
git secrets --scan-history
```

### Using gitleaks

```bash
# Install gitleaks
brew install gitleaks

# Scan repository
gitleaks detect --source . --verbose

# Scan specific commit
gitleaks detect --log-opts="HEAD~1..HEAD"
```

## Share Your Project Safely

### Public Repository Best Practices

If making your repo public:

1. ✅ Use clear documentation in README
2. ✅ Include setup instructions
3. ✅ Provide `.env.example` template
4. ✅ Add security warnings
5. ✅ Include cost estimates
6. ✅ Document security best practices
7. ❌ Never include actual credentials
8. ❌ Don't commit personal data

### Private Repository

Advantages of keeping it private:
- Extra safety layer
- Can commit more freely (still use .gitignore!)
- Control who can see your code
- Free on GitHub for unlimited repos

### LICENSE Considerations

Add a license if public:

```bash
# MIT License (permissive)
curl https://raw.githubusercontent.com/licenses/license-templates/master/templates/mit.txt > LICENSE

# Add your name and year
```

## Environment Variable Management

### Local Development

```bash
# Keep .env secure
chmod 600 .env

# Never echo or log .env contents
# Bad:  cat .env
# Good: Use environment securely
```

### CI/CD Secrets

For GitHub Actions:
```yaml
# .github/workflows/deploy.yml
env:
  ANTHROPIC_API_KEY: ${{ secrets.ANTHROPIC_API_KEY }}
  TWILIO_ACCOUNT_SID: ${{ secrets.TWILIO_ACCOUNT_SID }}
```

Never hardcode in workflow files!

## Audit Your Repository

### Check for Exposed Secrets

```bash
# Search for potential secrets in tracked files
git grep -i -E "(api_key|secret|token|password)" | grep -v ".env.example" | grep -v ".md"

# Should return nothing or only documentation
```

### Verify .gitignore Works

```bash
# These commands should show: "The following paths are ignored"
git check-ignore .env
git check-ignore credentials.json
git check-ignore token.json

# Should all return the filename if properly ignored
```

### List All Tracked Files

```bash
# See everything that would be pushed
git ls-files

# Verify no secrets in this list!
```

## Recovery: If Secrets Are Already Pushed

### Immediate Actions

1. **Rotate credentials immediately**
2. **Remove from git history**
3. **Force push (if safe)**
4. **Monitor for unauthorized usage**

### GitHub's Secret Scanning

GitHub automatically scans for:
- AWS keys
- Azure credentials
- Google Cloud keys
- Many other providers

If detected, you'll get an email alert.

## Best Practices Summary

✅ **DO:**
- Use `.gitignore` properly
- Commit `.env.example` template
- Use pre-commit hooks
- Scan before pushing
- Keep repository private (for personal projects)
- Document setup clearly
- Rotate credentials regularly

❌ **DON'T:**
- Commit `.env` file
- Hardcode API keys in code
- Push credential files
- Share access tokens
- Commit log files with sensitive data
- Skip security scans

## Additional Resources

- **GitHub Security**: https://docs.github.com/en/code-security
- **Git Secrets**: https://github.com/awslabs/git-secrets
- **Gitleaks**: https://github.com/gitleaks/gitleaks
- **BFG Repo Cleaner**: https://rtyley.github.io/bfg-repo-cleaner/

## Quick Command Reference

```bash
# Before first commit
git add .
git status                          # Check what's staged
./scan_for_secrets.sh              # Scan for secrets
git diff --cached --name-only       # List staged files

# Create repository
gh repo create recruiter-alert-agent --private --source=. --push

# Or push to existing
git remote add origin URL
git push -u origin main

# Verify no secrets
git check-ignore .env credentials.json token.json
git ls-files | grep -E "(\.env|credentials|token)" || echo "✓ Safe"

# If secrets leaked
git reset HEAD~1                    # Undo last commit (local only)
bfg --delete-files credentials.json # Remove from history
# Then rotate ALL credentials!
```

## Questions?

Run `./scan_for_secrets.sh` before every push to be safe!
