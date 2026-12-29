cat > ~/setup-complete.sh << 'MAINEOF'
#!/data/data/com.termux/files/usr/bin/bash
set -e
GREEN='\033[0;32m'; YELLOW='\033[1;33m'; NC='\033[0m'
step(){ echo -e "${GREEN}==> $1${NC}"; }
warn(){ echo -e "${YELLOW}!!  $1${NC}"; }

echo -e "${GREEN}"
echo "╔══════════════════════════════════════════╗"
echo "║   Termux 一鍵安裝：Ubuntu + XFCE + Win11 ║"
echo "║   含 xset 控制指令（start/stop/desktop）║"
echo "╚══════════════════════════════════════════╝"
echo -e "${NC}"

# ============================================================
# 1. Termux 側基礎套件
# ============================================================
step "1/5 安裝 Termux 基礎工具"
pkg update -y && pkg upgrade -y
pkg install proot-distro termux-x11-nightly pulseaudio wget git -y

# ============================================================
# 2. Ubuntu 容器
# ============================================================
step "2/5 安裝 Ubuntu 容器"
proot-distro install ubuntu || warn "Ubuntu 已存在，跳過"

# ============================================================
# 3. 容器內：XFCE + Win11 主題 + 面板佈局 + 中文
# ============================================================
step "3/5 安裝 XFCE 與 Windows 11 風格"
proot-distro login ubuntu --shared-tmp -- bash << 'UBEOF'
set -e
export DEBIAN_FRONTEND=noninteractive
apt update && apt upgrade -y

# XFCE 核心 + 常用工具
apt install -y xfce4 xfce4-terminal thunar dbus-x11 mousepad \
               xfce4-taskmanager ristretto \
               language-pack-zh-hans fonts-noto-cjk locales \
               pulseaudio-utils

# 中文環境
sed -i 's/# zh_CN.UTF-8/zh_CN.UTF-8/' /etc/locale.gen
locale-gen

# Windows 11 主題 + 圖示（B00merang）
mkdir -p /usr/share/themes /usr/share/icons
[ -d /usr/share/themes/Windows-11 ] || \
  git clone --depth 1 https://github.com/B00merang-Project/Windows-11.git /usr/share/themes/Windows-11 || true
[ -d /usr/share/icons/Windows-11-Icons ] || \
  git clone --depth 1 https://github.com/B00merang-Project/Windows-11-Icons.git /usr/share/icons/Windows-11-Icons || true

# XFCE 面板佈局：底部居中、Win11 工作列風格
P=/root/.config/xfce4/xfconf/xfce-perchannel-xml
mkdir -p "$P"

cat > "$P/xfce4-panel.xml" << 'PANEL'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfce4-panel" version="1.0">
  <property name="configver" type="int" value="2"/>
  <property name="panels" type="array">
    <value type="int" value="1"/>
    <property name="panel-1" type="empty">
      <property name="position" type="string" value="p=6;x=0;y=0"/>
      <property name="size" type="uint" value="48"/>
      <property name="length" type="uint" value="60"/>
      <property name="length-adjust" type="bool" value="false"/>
      <property name="position-locked" type="bool" value="true"/>
      <property name="autohide" type="bool" value="false"/>
      <property name="background-style" type="uint" value="1"/>
      <property name="background-rgba" type="string" value="rgba(32,32,32,0.85)"/>
      <property name="plugin-ids" type="array">
        <value type="int" value="1"/>
        <value type="int" value="2"/>
        <value type="int" value="3"/>
        <value type="int" value="4"/>
        <value type="int" value="5"/>
      </property>
    </property>
  </property>
  <property name="plugins" type="empty">
    <property name="plugin-1" type="string" value="whiskermenu"/>
    <property name="plugin-2" type="string" value="windowmenu"/>
    <property name="plugin-3" type="string" value="systray"/>
    <property name="plugin-4" type="string" value="clock"/>
    <property name="plugin-5" type="string" value="showdesktop"/>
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

# ============================================================
# 4. 建立 xset 控制指令
# ============================================================
step "4/5 建立 xset 控制指令"
mkdir -p ~/.local/bin

cat > ~/.local/bin/xset << 'XSETEOF'
#!/data/data/com.termux/files/usr/bin/bash

case "$1" in
  start)
    echo "==> 啟動 X11 伺服器..."
    pkill -f termux-x11 2>/dev/null; sleep 1
    termux-x11 :0 &
    sleep 2
    if pgrep -f termux-x11 > /dev/null; then
      echo "✔ X11 已啟動 (DISPLAY=:0)"
      echo "  進容器: xset shell / 開桌面: xset desktop"
    else
      echo "✘ 啟動失敗，請確認已安裝 termux-x11 App"
    fi
    ;;
  stop)
    echo "==> 關閉 X11 與音效..."
    pkill -f termux-x11 2>/dev/null
    pkill pulseaudio 2>/dev/null
    echo "✔ 已關閉"
    ;;
  restart)
    "$0" stop; sleep 1; "$0" start
    ;;
  shell)
    proot-distro login ubuntu --shared-tmp -- bash -c "
      export DISPLAY=:0 PULSE_SERVER=127.0.0.1 LANG=zh_CN.UTF-8
      exec bash
    "
    ;;
  desktop)
    echo "==> 一鍵啟動 XFCE 桌面..."
    "$0" start
    pulseaudio --start \
      --load="module-native-protocol-tcp auth-ip-acl=127.0.0.1 auth-anonymous=1" \
      --exit-idle-time=-1 2>/dev/null
    proot-distro login ubuntu --shared-tmp -- bash -c "
      export DISPLAY=:0 PULSE_SERVER=127.0.0.1 LANG=zh_CN.UTF-8
      dbus-launch --exit-with-session startxfce4
    "
    ;;
  status)
    if pgrep -f termux-x11 > /dev/null; then
      echo "狀態: X11 執行中 (PID $(pgrep -f termux-x11 | head -1))"
    else
      echo "狀態: X11 未執行"
    fi
    ;;
  *)
    echo "用法: xset <指令>"
    echo ""
    echo "  start    啟動 X11 伺服器"
    echo "  stop     關閉 X11"
    echo "  restart  重啟 X11"
    echo "  status   查看狀態"
    echo "  shell    進入 Ubuntu 容器終端"
    echo "  desktop  一鍵啟動完整 XFCE 桌面（最常用）"
    ;;
esac
XSETEOF
chmod +x ~/.local/bin/xset

grep -q '.local/bin' ~/.bashrc 2>/dev/null || \
  echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.bashrc

# ============================================================
# 5. 備用啟動腳本（相容之前的用法）
# ============================================================
step "5/5 建立備用啟動腳本 start-w11.sh"
cat > ~/start-w11.sh << 'STEOF'
#!/data/data/com.termux/files/usr/bin/bash
exec ~/.local/bin/xset desktop
STEOF
chmod +x ~/start-w11.sh

echo -e "${GREEN}"
echo "╔══════════════════════════════════════════╗"
echo "║                安裝完成！                ║"
echo "╠══════════════════════════════════════════╣"
echo "║  開桌面:   xset desktop                  ║"
echo "║  關桌面:   xset stop                     ║"
echo "║  進終端:   xset shell                    ║"
echo "║  查狀態:   xset status                   ║"
echo "╚══════════════════════════════════════════╝"
echo -e "${NC}"
echo "提醒：開新分頁或執行 source ~/.bashrc 使 PATH 生效"
echo "提醒：termux-x11 的 App 本體需另行從 GitHub Releases 安裝"
MAINEOF
chmod +x ~/setup-complete.sh
bash ~/setup-complete.sh
