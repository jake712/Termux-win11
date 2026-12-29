cat > ~/setup-w11-desktop.sh << 'MAINEOF'
#!/data/data/com.termux/files/usr/bin/bash
set -e
GREEN='\033[0;32m'; RED='\033[0;31m'; NC='\033[0m'
step(){ echo -e "${GREEN}==> $1${NC}"; }

# ========== 1. Termux 側基礎 ==========
step "1/4 安裝 Termux 基礎工具"
pkg update -y && pkg upgrade -y
pkg install proot-distro termux-x11-nightly pulseaudio wget git -y

# ========== 2. Ubuntu 容器 ==========
step "2/4 安裝 Ubuntu 容器"
proot-distro install ubuntu || true

# ========== 3. 容器內：XFCE + Win11 主題 ==========
step "3/4 安裝 XFCE 與 Windows 11 風格"
proot-distro login ubuntu --shared-tmp -- bash << 'UBEOF'
set -e
export DEBIAN_FRONTEND=noninteractive
apt update && apt upgrade -y

# XFCE 核心 + 中文
apt install -y xfce4 xfce4-panel xfce4-terminal thunar dbus-x11 \
  language-pack-zh-hans fonts-noto-cjk locales \
  pulseaudio-utils novnc websockify x11vnc || true
apt install -y xfce4-goodies mousepad xfce4-taskmanager ristretto -y

# 中文環境
sed -i 's/# zh_CN.UTF-8/zh_CN.UTF-8/' /etc/locale.gen && locale-gen

# Windows 11 風格：GTK 主題 + 圖示 (B00merang 專案)
mkdir -p /usr/share/themes /usr/share/icons
git clone --depth 1 https://github.com/B00merang-Project/Windows-11.git /usr/share/themes/Windows-11 || true
git clone --depth 1 https://github.com/B00merang-Project/Windows-11-Icons.git /usr/share/icons/Windows-11-Icons || true

# 面板佈局：底部居中、像 Win11 工作列
P="$HOME/.config/xfce4/xfconf/xfce-perchannel-xml"
mkdir -p "$P"

cat > "$P/xfce4-panel.xml" << 'PANEL'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfce4-panel" version="1.0">
  <property name="configver" type="int" value="2"/>
  <property name="panels" type="array">
    <value type="int" value="1"/>
    <property name="panel-1" type="empty">
      <property name="position" type="string" value="p=6;x=0;y=0"/> <!-- 底部 -->
      <property name="size" type="uint" value="48"/>
      <property name="length" type="uint" value="60"/> <!-- 60% 寬，居中 -->
      <property name="length-adjust" type="bool" value="false"/>
      <property name="position-locked" type="bool" value="true"/>
      <property name="autohide" type="bool" value="false"/>
      <property name="background-style" type="uint" value="1"/>
      <property name="background-rgba" type="string" value="rgba(32,32,32,0.85)"/>
      <property name="plugin-ids" type="array">
        <value type="int" value="1"/> <!-- 開始按鈕 -->
        <value type="int" value="2"/> <!-- 任務按鈕 -->
        <value type="int" value="3"/> <!-- 系統匣 -->
        <value type="int" value="4"/> <!-- 時鐘 -->
      </property>
    </property>
  </property>
  <property name="plugins" type="empty">
    <property name="plugin-1" type="string" value="whiskermenu"/>
    <property name="plugin-2" type="string" value="windowmenu"/> <!-- 類 Win11 任務列 -->
    <property name="plugin-3" type="string" value="systray"/>
    <property name="plugin-4" type="string" value="clock"/>
  </property>
</channel>
PANEL

cat > "$P/xsettings.xml" << 'XSET'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xsettings" version="1.0">
  <property name="Net" type="empty">
    <property name="ThemeName" type="string" value="Windows-11"/>
    <property name="IconThemeName" type="string" value="Windows-11-Icons"/>
  </property>
</channel>
XSET

cat > "$P/xfwm4.xml" << 'WM'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfwm4" version="1.0">
  <property name="theme" type="string" value="Windows-11"/>
</channel>
WM

echo "容器內安裝完成"
UBEOF

# ========== 4. 建立 pc 指令（取代 start-w11.sh） ==========
step "4/4 建立 pc 指令"
cat > $PREFIX/bin/pc << 'STEOF'
#!/data/data/com.termux/files/usr/bin/bash
GREEN='\033[0;32m'; RED='\033[0;31m'; NC='\033[0m'

case "$1" in
  start)
    echo -e "${GREEN}==> 正在啟動 Windows 11 桌面...${NC}"
    pkill -f termux-x11 2>/dev/null; pkill pulseaudio 2>/dev/null; sleep 1
    termux-x11 :0 &
    sleep 2
    pulseaudio --start \
      --load="module-native-protocol-tcp auth-ip-acl=127.0.0.1 auth-anonymous=1" \
      --exit-idle-time=-1 2>/dev/null
    proot-distro login ubuntu --shared-tmp -- bash -c "
      export DISPLAY=:0
      export PULSE_SERVER=127.0.0.1
      export LANG=zh_CN.UTF-8
      dbus-launch --exit-with-session startxfce4
    "
    echo -e "${GREEN}==> 桌面已結束。${NC}"
    ;;
  stop)
    echo -e "${RED}==> 正在關閉桌面...${NC}"
    pkill -f termux-x11 2>/dev/null
    pkill pulseaudio 2>/dev/null
    echo -e "${GREEN}==> 已全部關閉。${NC}"
    ;;
  *)
    echo "用法: pc start  (啟動桌面)"
    echo "      pc stop   (關閉桌面)"
    ;;
esac
STEOF
chmod +x $PREFIX/bin/pc

echo -e "${GREEN}================ 安裝完成 ================${NC}"
echo "啟動桌面： pc start"
echo "關閉桌面： pc stop"
MAINEOF
chmod +x ~/setup-w11-desktop.sh
bash ~/setup-w11-desktop.sh
