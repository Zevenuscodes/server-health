# server-health
# 🖥️ Server Health Monitor  

A lightweight **Bash script** that monitors server CPU, memory, disk usage, load average, and network connectivity — and sends alerts via **Telegram** when thresholds are breached.  

## 🚀 Features  
- ✅ **CPU usage monitoring**  
- ✅ **Memory usage monitoring**  
- ✅ **Disk usage checks** (custom mount points supported)  
- ✅ **Load average tracking**  
- ✅ **Ping test for network health**  
- ✅ **Telegram alerts** with real-time status updates  
- ✅ Configurable thresholds in one place  

---

## 📂 Project Structure  
## ⚙️ Configuration  

Open the bash script file and set your desired thresholds
CPU_THRESHOLD=80       # in %
MEM_THRESHOLD=80       # in %
DISK_MOUNT="/"         # mount point
DISK_THRESHOLD=85      # in %
LOAD_THRESHOLD=5       # 1-min load average
PING_TARGET="8.8.8.8"  # target to check network connectivity
📡 Telegram Setup

Create a bot via BotFather and copy the bot token.

Get your Chat ID by sending /start to your bot and visiting:

https://api.telegram.org/bot<YOUR_BOT_TOKEN>/getUpdates


Set the environment variables:

export TELEGRAM_BOT_TOKEN="your_bot_token"
export TELEGRAM_CHAT_ID="your_chat_id"

▶️ Usage
# Make the script executable
chmod +x healthserver.sh

# Run with custom thresholds
CPU_THRESHOLD=90 bash healthserver.sh


Or run it normally:

./healthserver.sh

🛠️ Example Output
[ALERT] CPU usage at 92%
[ALERT] Memory usage at 85%
[INFO] Disk usage: 72% (Threshold: 85%)
[INFO] Ping to 8.8.8.8 successful
Example of Output:
<img width="691" height="283" alt="image" src="https://github.com/user-attachments/assets/ac8c58dd-ffda-44a0-9d17-80603c2ff5d7" />

📌 Notes

Tested on Ubuntu 20.04+ and Debian servers.

Recommended to run via cron for continuous monitoring:

*/5 * * * * /path/to/healthserver.sh >> /var/log/server_health.log 2>&1
