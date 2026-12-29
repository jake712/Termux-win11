cat > ~/setup-complete.sh << 'MAINEOF'
#!/data/data/com.termux/files/usr/bin/bash
set -e
GREEN='\033[0;32m'; YELLOW='\033[1;33m'; RED='\033[0;31m'; NC='\033[0m'
step(){ echo -e "${GREEN}==> $1${NC}"; }
warn(){ echo -e "${YELLOW}!!  $1${NC}"; }

echo -e "${GREEN}"
echo "╔══════════════════════════════════════════════╗"
echo "║  Termux 一鍵安裝：Ubuntu + XFCE + Win11 風格 ║"
echo "║  xset 控制：start/stop/desktop/uninstall...  ║"
echo "╚══════════════════════════════════════════════╝"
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
# 4. xset 控制指令（含 uninstall / backup）
# ============================================================
step "4/5 建立 xset 控制指令"
mkdir -p ~/.local/bin

cat > ~/.local/bin/xset << 'XSETEOF'
#!/data/data/com.termux/files/usr/bin/bash
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; NC='\033[0m'

case "$1" in

  start)
    echo "==> 啟動 X11 伺服器..."
    pkill -f termux-x11 2>/dev/null; sleep 1
    termux-x11 :0 &
    sleep 2
    pgrep -f termux-x11 > /dev/null \
      && echo -e "${GREEN}✔ X11 已啟動${NC}（進容器: xset shell / 開桌面: xset desktop）" \
      || echo -e "${RED}✘ 啟動失敗，確認已安裝 termux-x11 App${NC}"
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
    pgrep -f termux-x11 > /dev/null \
      && echo "狀態: X11 執行中 (PID $(pgrep -f termux-x11 | head -1))" \
      || echo "狀態: X11 未執行"
    ;;

  backup)
    BK=~/xset-backup-$(date +%Y%m%d-%H%M%S).tar.gz
    echo "==> 備份 XFCE 設定到 $BK ..."
    proot-distro login ubuntu --shared-tmp -- bash -c "
      tar czf /tmp/xfce-backup.tar.gz -C /root .config/xfce4 2>/dev/null
    "
    proot-distro login ubuntu --shared-tmp -- \
      cat /tmp/xfce-backup.tar.gz > "$BK"
    proot-distro login ubuntu --shared-tmp -- \
      rm -f /tmp/xfce-backup.tar.gz
    echo -e "${GREEN}✔ 備份完成: $BK${NC}"
    echo "  還原: proot-distro login ubuntu --shared-tmp -- tar xzf /dev/stdin -C /root < $BK"
    ;;

  uninstall)
    echo -e "${RED}================ 解除安裝 ================${NC}"
    echo "請選擇解除層級："
    echo "  1) 只移除 Win11 主題與面板設定（保留 XFCE）"
    echo "  2) 移除 XFCE + 主題（保留 Ubuntu 容器與資料）"
    echo "  3) 全部移除（連 Ubuntu 容器一起刪除）⚠️ 資料全失"
    echo -e "${YELLOW}  0) 取消${NC}"
    read -p "輸入選項 [0-3]: " LVL
    case "$LVL" in
      1)
        echo "==> 移除 Win11 主題與面板配置..."
        proot-distro login ubuntu --shared-tmp -- bash -c "
          rm -rf /usr/share/themes/Windows-11 /usr/share/icons/Windows-11-Icons
          rm -f /root/.config/xfce4/xfconf/xfce-perchannel-xml/xfce4-panel.xml
          rm -f /root/.config/xfce4/xfconf/xfce-perchannel-xml/xsettings.xml
          rm -f /root/.config/xfce4/xfconf/xfce-perchannel-xml/xfwm4.xml
        "
        echo -e "${GREEN}✔ 已還原為預設 XFCE 外觀${NC}"
        ;;
      2)
        echo "==> 移除 XFCE 桌面與主題（保留容器）..."
        proot-distro login ubuntu --shared-tmp -- bash -c "
          apt purge -y xfce4* xfwm4* thunar* mousepad ristretto xfce4-taskmanager 2>/dev/null
          apt autoremove -y
          rm -rf /usr/share/themes/Windows-11 /usr/share/icons/Windows-11-Icons
          rm -rf /root/.config/xfce4
        "
        echo -e "${GREEN}✔ XFCE 已移除，容器保留${NC}"
        ;;
      3)
        read -p "⚠️ 將刪除 Ubuntu 容器內所有資料，確定? 輸入 yes 確認: " OK
        if [ "$OK" = "yes" ]; then
          echo "==> 關閉程序並刪除容器..."
          "$0" stop
          proot-distro remove ubuntu -f
          rm -f ~/start-w11.sh
          echo -ne "${YELLOW}是否一併移除 xset 指令? [y/N]: ${NC}"
          read RM
          [ "$RM" = "y" ] && rm -f ~/.local/bin/xset && echo "✔ xset 已移除"
        else
          echo "已取消"
        fi
        ;;
      *)
        echo "已取消"
        ;;
    esac
    ;;

  *)
    echo "用法: xset <指令>"
    echo ""
    echo "  start      啟動 X11 伺服器"
    echo "  stop       關閉 X11"
    echo "  restart    重啟 X11"
    echo "  status     查看狀態"
    echo "  shell      進入 Ubuntu 容器終端"
    echo "  desktop    一鍵啟動完整 XFCE 桌面（最常用）"
    echo "  backup     備份 XFCE 設定"
    echo "  uninstall  解除安裝（三種層級可選）"
    ;;
esac
XSETEOF
chmod +x ~/.local/bin/xset

grep -q '.local/bin' ~/.bashrc 2>/dev/null || \
  echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.bashrc

# ============================================================
# 5. 備用啟動腳本
# ============================================================
step "5/5 建立備用啟動腳本 start-w11.sh"
cat > ~/start-w11.sh << 'STEOF'
#!/data/data/com.termux/files/usr/bin/bash
exec ~/.local/bin/xset desktop
STEOF
chmod +x ~/start-w11.sh

echo -e "${GREEN}"
echo "╔══════════════════════════════════════════╗"
echo "║               安裝完成！                 ║"
echo "╠══════════════════════════════════════════╣"
echo "║  開桌面:      xset desktop               ║"
echo "║  關桌面:      xset stop                  ║"
echo "║  進終端:      xset shell                 ║"
echo "║  查狀態:      xset status                ║"
echo "║  備份設定:    xset backup                ║"
echo "║  解除安裝:    xset uninstall             ║"
echo "╚══════════════════════════════════════════╝"
echo -e "${NC}"
echo "提醒：開新分頁或執行 source ~/.bashrc 使 PATH 生效"
echo "提醒：termux-x11 的 App 本體需另行從 GitHub Releases 安裝 (arm64-v8a)"
MAINEOF
chmod +x ~/setup-complete.sh
bash ~/setup-complete.sh
