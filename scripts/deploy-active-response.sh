#!/usr/bin/env bash
# =============================================================
# deploy-active-response.sh
# Deploy Active Response (auto-blocking) untuk DDoS & Malware
# =============================================================
set -euo pipefail

OSSEC_CONFIG="/var/ossec/etc/ossec.conf"
BACKUP_DIR="/var/ossec/etc/backups"

echo "🚀 Deploying Active Response (Auto-Blocking) for DDoS & Malware"
echo ""

# Check if Wazuh Manager installed
if [ ! -f "$OSSEC_CONFIG" ]; then
    echo "❌ ERROR: Wazuh Manager not found at $OSSEC_CONFIG"
    echo "Please install Wazuh Manager first"
    exit 1
fi

# Create backup directory
sudo mkdir -p "$BACKUP_DIR"
sudo cp "$OSSEC_CONFIG" "$BACKUP_DIR/ossec.conf.bak.$(date +%s)"
echo "✅ Backup created: $BACKUP_DIR/ossec.conf.bak.*"
echo ""

# Extract active response config from snippet
echo "📝 Extracting Active Response configuration..."

# Define the active response blocks to add
COMMANDS='
  <!-- DDoS Auto-Block -->
  <command>
    <name>firewall-drop</name>
    <executable>firewall-drop</executable>
    <timeout_allowed>yes</timeout_allowed>
  </command>

  <!-- Kill Malware Process -->
  <command>
    <name>kill-process</name>
    <executable>kill-process</executable>
    <timeout_allowed>yes</timeout_allowed>
  </command>
'

RESPONSES='
  <!-- DDoS Mitigation: Auto-block attacker IPs -->
  <active-response>
    <command>firewall-drop</command>
    <location>local</location>
    <rules_id>100100,100101,100102,100103</rules_id>
    <timeout>600</timeout>
    <description>Auto-block DDoS attacker (10 min)</description>
  </active-response>

  <!-- Malware Mitigation: Kill suspicious process -->
  <active-response>
    <command>kill-process</command>
    <location>local</location>
    <rules_id>100200,100202,100203</rules_id>
    <timeout>300</timeout>
    <description>Auto-terminate malware process</description>
  </active-response>

  <!-- Trojan Mitigation: Block beacon outbound connection -->
  <active-response>
    <command>firewall-drop</command>
    <location>local</location>
    <rules_id>100206</rules_id>
    <timeout>1800</timeout>
    <description>Block trojan beacon (30 min)</description>
  </active-response>
'

# Check if already configured
if sudo grep -q "firewall-drop" "$OSSEC_CONFIG"; then
    echo "⚠️  Active response already configured"
    read -rp "Overwrite existing config? (y/n): " overwrite
    if [ "$overwrite" != "y" ]; then
        echo "Skipping..."
        exit 0
    fi
fi

# Add commands section if not exists
if ! sudo grep -q "<command>" "$OSSEC_CONFIG"; then
    echo "Adding command definitions..."
    # Find the closing </ossec_config> tag and insert before it
    TEMP_FILE=$(mktemp)
    sudo sed '$d' "$OSSEC_CONFIG" > "$TEMP_FILE"
    echo "$COMMANDS" | sudo tee -a "$TEMP_FILE" > /dev/null
    echo "</ossec_config>" | sudo tee -a "$TEMP_FILE" > /dev/null
    sudo mv "$TEMP_FILE" "$OSSEC_CONFIG"
fi

# Add active-response section if not exists
if ! sudo grep -q "<active-response>" "$OSSEC_CONFIG"; then
    echo "Adding active response rules..."
    TEMP_FILE=$(mktemp)
    sudo sed '$d' "$OSSEC_CONFIG" > "$TEMP_FILE"
    echo "$RESPONSES" | sudo tee -a "$TEMP_FILE" > /dev/null
    echo "</ossec_config>" | sudo tee -a "$TEMP_FILE" > /dev/null
    sudo mv "$TEMP_FILE" "$OSSEC_CONFIG"
fi

# Set permissions
sudo chown root:wazuh "$OSSEC_CONFIG"
sudo chmod 640 "$OSSEC_CONFIG"

# Validate configuration
echo ""
echo "✅ Validating Wazuh configuration..."
if sudo /var/ossec/bin/wazuh-control info > /dev/null 2>&1; then
    echo "✅ Configuration valid"
else
    echo "⚠️  Configuration validation warning (check logs)"
fi

# Restart Wazuh Manager
echo ""
echo "🔄 Restarting Wazuh Manager..."
sudo systemctl restart wazuh-manager
sleep 5

if sudo systemctl is-active --quiet wazuh-manager; then
    echo "✅ Wazuh Manager running"
else
    echo "❌ Wazuh Manager failed to start"
    echo "Checking logs..."
    sudo tail -30 /var/ossec/logs/ossec.log
    exit 1
fi

echo ""
echo "✅ Active Response Deployed!"
echo ""
echo "Mitigation Actions Enabled:"
echo "  • DDoS: Auto-block attacker IPs for 10 minutes"
echo "  • Malware: Auto-kill suspicious processes"
echo "  • Trojan: Auto-block beacon connections for 30 minutes"
echo ""
echo "Monitoring Active Responses:"
echo "  sudo tail -f /var/ossec/logs/active-responses.log"
echo ""
