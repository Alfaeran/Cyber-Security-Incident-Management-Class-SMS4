#!/usr/bin/env bash
# =============================================================
# MITIGATION ARCHITECTURE
# DDoS + Malware Detection & Blocking Strategy
# =============================================================

# ============================================================
# LAYER ARCHITECTURE
# ============================================================
#
# LAYER 1: DETECTION (Rules)
#   └─ Detects malicious activity & generates alerts
#   └─ Files: local_rules.xml (Rule IDs: 100100-100207)
#   └─ Examples: HTTP flood, suspicious process, trojan beacon
#
# LAYER 2: AUTOMATIC RESPONSE (Active Response)
#   └─ Executes mitigation actions automatically
#   └─ Actions: firewall-drop (block IP), kill-process (terminate malware)
#   └─ Config: ossec.conf (active-response blocks)
#   └─ Timeout: 300-1800 seconds (5-30 minutes)
#
# LAYER 3: ALERTING (Integration)
#   └─ Notifies teams via Discord/Slack/Shuffle
#   └─ Config: ossec-soar-snippet.xml
#   └─ Allows manual intervention if auto-response insufficient
#
# ============================================================

# DDoS MITIGATION FLOW:
# 
#  Alert Rule 100100      → Auto-block IP for 10 min
#  (HTTP flood detected)     (firewall-drop active response)
#                          → Discord notification
#                          → Manual review if needed

# MALWARE MITIGATION FLOW:
#
#  Alert Rule 100200       → Kill suspicious process
#  (Exec from /tmp)           (kill-process active response)
#                          → Discord alert (critical)
#                          → Manual isolation/analysis
#
#  Alert Rule 100206       → Block external IP for 30 min
#  (Trojan beacon)            (trojan_beacon → firewall-drop)
#                          → Discord critical alert
#                          → Manual response

# ============================================================
# CONFIGURATION DEPLOYMENT
# ============================================================

echo "📋 MITIGATION CONFIGURATION CHECKLIST"
echo ""
echo "✅ Step 1: Deploy Rules"
echo "   sudo bash scripts/deploy-malware-rules.sh"
echo ""
echo "✅ Step 2: Copy Active Response Config"
echo "   cat wazuh/ossec-soar-snippet.xml"
echo "   # Copy <command> & <active-response> blocks to /var/ossec/etc/ossec.conf"
echo ""
echo "✅ Step 3: Add Discord Integration"
echo "   # Replace webhook URLs in ossec-soar-snippet.xml"
echo "   # Copy <integration> blocks to /var/ossec/etc/ossec.conf"
echo ""
echo "✅ Step 4: Restart Wazuh Manager"
echo "   sudo systemctl restart wazuh-manager"
echo ""

# ============================================================
# VERIFICATION
# ============================================================

echo "📊 VERIFICATION COMMANDS"
echo ""
echo "1. Check if rules loaded:"
echo "   sudo grep -c '100[0-2][0-9][0-9]' /var/ossec/etc/rules/local_rules.xml"
echo ""
echo "2. Check if active response enabled:"
echo "   sudo grep -A3 '<active-response>' /var/ossec/etc/ossec.conf"
echo ""
echo "3. Monitor Wazuh logs in real-time:"
echo "   sudo tail -f /var/ossec/logs/alerts.log | grep -i 'DDoS\|malware\|trojan'"
echo ""
echo "4. Test with demo:"
echo "   sudo bash scripts/10-trojan-demo.sh"
echo ""

# ============================================================
# MITIGATION ACTIONS EXPLAINED
# ============================================================

echo "🛡️  MITIGATION ACTIONS"
echo ""
echo "firewall-drop (Rule: 100100, 100101, 100102, 100103, 100206)"
echo "  └─ Action: Block attacker IP using iptables/firewall"
echo "  └─ Duration: 10 min (DDoS), 30 min (trojan beacon)"
echo "  └─ Recovery: Auto-unblock after timeout"
echo ""
echo "kill-process (Rule: 100200, 100202, 100203)"
echo "  └─ Action: Terminate malicious process"
echo "  └─ Duration: 5 minutes"
echo "  └─ Safety: Only on alerts > level 11"
echo ""

# ============================================================
# MANUAL INTERVENTION
# ============================================================

echo "👨‍💻 MANUAL OVERRIDE COMMANDS"
echo ""
echo "Block IP manually:"
echo "  sudo iptables -I INPUT -s <ATTACKER_IP> -j DROP"
echo ""
echo "Unblock IP manually:"
echo "  sudo iptables -D INPUT -s <ATTACKER_IP> -j DROP"
echo ""
echo "Kill process manually:"
echo "  sudo pkill -f '<SUSPICIOUS_PATTERN>'"
echo ""
echo "Check active firewall rules:"
echo "  sudo iptables -L -n | grep DROP"
echo ""
