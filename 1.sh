cat > ~/setup-complete.sh << 'MAINEOF'
#!/data/data/com.termux/files/usr/bin/bash
set -e
GREEN='\033[0;32m'; YELLOW='\033[1;33m'; RED='\033[0;31m'; NC='\033[0m'
step(){ echo -e "${GREEN}==> $1${NC}"; }
warn(){ echo -e "${YELLOW}!!  $1${NC}"; }

echo -e "${GREEN}"
echo "╔══════════════════════════════════════════════╗"
echo "║  Termux 一鍵安裝：Ubuntu + XFCE + Win11 風格 ║"
echo "║  pc 控制：start/stop/shell/appstore/...      ║"
echo "╚══════════════════════════════════════════════╝"
echo -e "${NC}"

# ============================================================
# 1. Termux 側基礎套件
# ============================================================
step "1/5 安裝 Termux 基礎工具"
pkg clean
pkg update -y && pkg upgrade -y

# TUR 源（termux-x11-nightly 在這個第三方源）
pkg install tur-repo -y
pkg install x11-repo -y
pkg update -y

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

# XFCE 核心 + 中文 + 【修正】補上 wget / unzip / sassc / git
apt install -y xfce4 xfce4-panel xfce4-terminal thunar dbus-x11 \
  language-pack-zh-hans fonts-noto-cjk locales \
  wget unzip ca-certificates sassc git \
  pulseaudio-utils novnc websockify x11vnc || true
apt install -y xfce4-goodies mousepad xfce4-taskmanager ristretto -y

# 中文環境
sed -i 's/# zh_CN.UTF-8/zh_CN.UTF-8/' /etc/locale.gen && locale-gen

# ------------------------------------------------------------
# Fluent (Win11 風格) GTK 主題
# 【修正】改抓 master 分支 + 鏡像備援（原 tags/2026-12-26 不一定存在）
# 【修正】明確裝到 /usr/share/themes，名稱確定為 Fluent / Fluent-Dark
# ------------------------------------------------------------
cd /tmp
rm -f fluent.zip
wget https://github.com/vinceliuice/Fluent-gtk-theme/archive/refs/heads/master.zip -O fluent.zip \
  || wget https://mirror.ghproxy.com/https://github.com/vinceliuice/Fluent-gtk-theme/archive/refs/heads/master.zip -O fluent.zip
unzip -o fluent.zip
cd Fluent-gtk-theme-master
./install.sh -d /usr/share/themes -c light -c dark

# ------------------------------------------------------------
# 【修正】安裝 Windows 11 圖示主題（原腳本只設定、從未安裝）
# 來源：yeyupiaoling/Win11-icon-theme
# ------------------------------------------------------------
git clone --depth 1 https://github.com/yeyupiaoling/Win11-icon-theme.git /tmp/icon-theme
ICON_SRC=$(find /tmp/icon-theme -maxdepth 2 -name index.theme -printf '%h\n' | head -1)
if [ -n "$ICON_SRC" ]; then
  rm -rf /usr/share/icons/Win11
  cp -r "$ICON_SRC" /usr/share/icons/Win11
  echo "圖示主題已安裝: $ICON_SRC -> /usr/share/icons/Win11"
fi
rm -rf /tmp/icon-theme

# 【修正】xfconf-query 在 xfconfd 未啟動時會報錯，加上 || true 防止 set -e 中斷
xfconf-query -c xsettings -p /Net/ThemeName    -s "Fluent" --create -t string || true
xfconf-query -c xsettings -p /Net/IconThemeName -s "Win11"  --create -t string || true

# ------------------------------------------------------------
# XFCE 面板佈局：底部居中、Win11 工作列風格
# 【修正】xsettings 改為實際已安裝的 Fluent + Win11（原寫死不存在的 Windows-11）
# 【修正】移除 xfwm4.xml（Fluent 不含 xfwm4 邊框主題，寫不存在的名稱只會回退預設）
# ------------------------------------------------------------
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
    <property name="ThemeName" type="string" value="Fluent"/>
    <property name="IconThemeName" type="string" value="Win11"/>
  </property>
</channel>
XSET

echo "容器內安裝完成"
UBEOF

# ============================================================
# 4. pc 控制指令（含 uninstall / backup / appstore）
# ============================================================
step "4/5 建立 pc 控制指令"
mkdir -p ~/.local/bin

cat > ~/.local/bin/pc << 'PCEOF'
#!/data/data/com.termux/files/usr/bin/bash
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; NC='\033[0m'

case "$1" in

  start)
    echo "==> 一鍵啟動 X11 + 音效 + XFCE 桌面..."
    pkill -f termux-x11 2>/dev/null; sleep 1
    termux-x11 :0 &
    sleep 2
    if ! pgrep -f termux-x11 > /dev/null; then
      echo -e "${RED}✘ X11 啟動失敗，確認已安裝 termux-x11 App（APK 本體）${NC}"
      exit 1
    fi
    echo -e "${GREEN}✔ X11 已啟動${NC}"
    pulseaudio --start \
      --load="module-native-protocol-tcp auth-ip-acl=127.0.0.1 auth-anonymous=1" \
      --exit-idle-time=-1 2>/dev/null
    echo -e "${GREEN}✔ 音效已啟動${NC}（啟動 XFCE 桌面中，請稍候...）"
    proot-distro login ubuntu --shared-tmp -- bash -c "
      export DISPLAY=:0 PULSE_SERVER=127.0.0.1 LANG=zh_CN.UTF-8
      dbus-launch --exit-with-session startxfce4
    "
    ;;

  stop)
    echo "==> 關閉桌面、X11 與音效..."
    pkill -f termux-x11 2>/dev/null
    pkill -f startxfce4 2>/dev/null
    pkill pulseaudio 2>/dev/null
    echo -e "${GREEN}✔ 已全部關閉${NC}"
    ;;

  restart)
    "$0" stop; sleep 1; "$0" start
    ;;

  status)
    pgrep -f termux-x11 > /dev/null \
      && echo "狀態: 桌面執行中 (X11 PID $(pgrep -f termux-x11 | head -1))" \
      || echo "狀態: 桌面未執行"
    ;;

  shell)
    proot-distro login ubuntu --shared-tmp -- bash -c "
      export DISPLAY=:0 PULSE_SERVER=127.0.0.1 LANG=zh_CN.UTF-8
      exec bash
    "
    ;;

  appstore)
    echo "==> 安裝軟體商店（Synaptic）與瀏覽器..."
    proot-distro login ubuntu --shared-tmp -- bash -c "
      export DEBIAN_FRONTEND=noninteractive
      apt update
      apt install -y synaptic curl
      curl -fsS https://dl.brave.com/install.deb.sh | bash || true
      apt update
      apt install -y brave-browser firefox-esr --no-install-recommends || true
      apt autoremove -y
      sed -i 's|Exec=/usr/bin/brave-browser-stable|Exec=/usr/bin/brave-browser-stable --no-sandbox --disable-gpu|' /usr/share/applications/brave-browser.desktop 2>/dev/null
      echo '✔ 商店（Synaptic）與瀏覽器（Brave / Firefox）安裝完成'
    "
    ;;

  backup)
    BK=~/pc-backup-$(date +%Y%m%d-%H%M%S).tar.gz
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
          rm -rf /usr/share/themes/Fluent /usr/share/themes/Fluent-Dark /usr/share/icons/Win11
          rm -f /root/.config/xfce4/xfconf/xfce-perchannel-xml/xfce4-panel.xml
          rm -f /root/.config/xfce4/xfconf/xfce-perchannel-xml/xsettings.xml
        "
        echo -e "${GREEN}✔ 已還原為預設 XFCE 外觀${NC}"
        ;;
      2)
        echo "==> 移除 XFCE 桌面與主題（保留容器）..."
        proot-distro login ubuntu --shared-tmp -- bash -c "
          apt purge -y xfce4* xfwm4* thunar* mousepad ristretto xfce4-taskmanager 2>/dev/null
          apt autoremove -y
          rm -rf /usr/share/themes/Fluent /usr/share/themes/Fluent-Dark /usr/share/icons/Win11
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
          echo -ne "${YELLOW}是否一併移除 pc 指令? [y/N]: ${NC}"
          read RM
          [ "$RM" = "y" ] && rm -f ~/.local/bin/pc && echo "✔ pc 已移除"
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
    echo "用法: pc <指令>"
    echo ""
    echo "  start      一鍵啟動完整桌面（X11+音效+XFCE，最常用）"
    echo "  stop       關閉桌面"
    echo "  restart    重啟桌面"
    echo "  status     查看狀態"
    echo "  shell      進入 Ubuntu 容器終端"
    echo "  appstore   安裝軟體商店 + Brave + Firefox 瀏覽器"
    echo "  backup     備份 XFCE 設定"
    echo "  uninstall  解除安裝（三種層級可選）"
    ;;
esac
PCEOF
chmod +x ~/.local/bin/pc

grep -q '.local/bin' ~/.bashrc 2>/dev/null || \
  echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.bashrc

# ============================================================
# 5. 清理舊版殘留 + 備用腳本
# ============================================================
step "5/5 清理舊版並建立備用腳本"
[ -f ~/.local/bin/xset ] && rm -f ~/.local/bin/xset && warn "已移除舊的 xset 指令"

cat > ~/start-w11.sh << 'STEOF'
#!/data/data/com.termux/files/usr/bin/bash
exec ~/.local/bin/pc start
STEOF
chmod +x ~/start-w11.sh

echo -e "${GREEN}"
echo "╔══════════════════════════════════════════╗"
echo "║               安裝完成！                 ║"
echo "╠══════════════════════════════════════════╣"
echo "║  開桌面:       pc start                   ║"
echo "║  關桌面:       pc stop                    ║"
echo "║  進終端:       pc shell                   ║"
echo "║  查狀態:       pc status                  ║"
echo "║  裝商店瀏覽器: pc appstore                ║"
echo "║  備份設定:     pc backup                  ║"
echo "║  解除安裝:     pc uninstall               ║"
echo "╚══════════════════════════════════════════╝"
echo -e "${NC}"
echo "提醒：開新分頁或執行 source ~/.bashrc 使 PATH 生效"
echo ""
echo -e "${YELLOW}⚠️  手動步驟（一定要做）：${NC}"
echo "  1. 到 https://github.com/termux/termux-x11/releases"
echo "     下載 app-arm64-v8a-debug.apk 並安裝到手機，打開 App 一次授予權限"
echo ""
echo -e "${YELLOW}⚠️  Android 12 以上：${NC}"
echo "  若桌面常被系統自動關閉，是「phantom process killer」所為，"
echo "  開發者選項中關閉，或用 adb 執行："
echo "  adb shell device_config put activity_manager max_phantom_processes 2147483647"
MAINEOF
chmod +x ~/setup-complete.sh
bash ~/setup-complete.sh
source ~/.bashrc

