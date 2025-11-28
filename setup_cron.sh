#!/bin/bash
# Helper script to set up cron job for the recruiter agent

# Get the directory where this script is located
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
PYTHON_PATH="$SCRIPT_DIR/venv/bin/python"

# Check if virtual environment exists
if [ ! -f "$PYTHON_PATH" ]; then
    echo "Error: Virtual environment not found at $PYTHON_PATH"
    echo "Please run: python3 -m venv venv && source venv/bin/activate && pip install -r requirements.txt"
    exit 1
fi

# Check if credentials are set up
if [ ! -f "$SCRIPT_DIR/.env" ]; then
    echo "Error: .env file not found"
    echo "Please copy .env.example to .env and fill in your credentials"
    exit 1
fi

echo "Setting up cron job for Recruiter Email Agent"
echo "=============================================="
echo ""
echo "Current directory: $SCRIPT_DIR"
echo "Python path: $PYTHON_PATH"
echo ""
echo "The agent will run daily at 9:00 AM"
echo ""

# Create the cron job command
CRON_CMD="0 9 * * * cd $SCRIPT_DIR && $PYTHON_PATH recruiter_agent.py >> $SCRIPT_DIR/agent.log 2>&1"

# Check if cron job already exists
if crontab -l 2>/dev/null | grep -q "recruiter_agent.py"; then
    echo "Warning: A cron job for recruiter_agent.py already exists"
    echo ""
    echo "Current cron jobs:"
    crontab -l | grep "recruiter_agent.py"
    echo ""
    read -p "Do you want to replace it? (y/n) " -n 1 -r
    echo ""
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        echo "Setup cancelled"
        exit 0
    fi
    # Remove old cron job
    crontab -l | grep -v "recruiter_agent.py" | crontab -
fi

# Add new cron job
(crontab -l 2>/dev/null; echo "$CRON_CMD") | crontab -

echo ""
echo "✓ Cron job installed successfully!"
echo ""
echo "The agent will run daily at 9:00 AM"
echo "Logs will be written to: $SCRIPT_DIR/agent.log"
echo ""
echo "To view current cron jobs:"
echo "  crontab -l"
echo ""
echo "To view logs:"
echo "  tail -f $SCRIPT_DIR/agent.log"
echo ""
echo "To test the agent now:"
echo "  python recruiter_agent.py"
echo ""
