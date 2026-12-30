cat > ~/setup-w11-desktop.sh << 'MAINEOF'
#!/data/data/com.termux/files/usr/bin/bash
set -e
GREEN='\033[0;32m'; YELLOW='\033[1;33m'; RED='\033[0;31m'; NC='\033[0m'
step(){ echo -e "${GREEN}==> $1${NC}"; }
warn(){ echo -e "${YELLOW}!!  $1${NC}"; }

echo -e "${GREEN}"
echo "╔══════════════════════════════════════════════╗"
echo "║  Termux 自適應鏡像：Ubuntu + XFCE + Win11 風格 ║"
echo "╚══════════════════════════════════════════════╝"
echo -e "${NC}"

export DEBIAN_FRONTEND=noninteractive
DPKG_OPTS=(-o Dpkg::Options::="--force-confdef" -o Dpkg::Options::="--force-confold")

# ============================================================
# 0. 自動偵測地區與鏡像測速
# ============================================================
step "0/5 偵測網路環境與鏡像測速"

# 判斷是否中國大陸（透過 IP 地理 API，失敗則視為海外）
REGION="global"
GEO=$(curl -s --max-time 5 https://ipapi.co/country_code 2>/dev/null || \
      curl -s --max-time 5 https://ifconfig.co/country-iso 2>/dev/null || echo "?")
[ "$GEO" = "CN" ] && REGION="cn"
echo "偵測到地區: $GEO ($REGION)"

# 鏡像測速函數：回傳最快的 URL
pick_mirror(){
  local best="" best_time=9999 t url
  for url in "$@"; do
    t=$(curl -s -o /dev/null -w '%{time_total}' --max-time 3 --head "$url" 2>/dev/null || echo 9999)
    echo "  測速 $url → ${t}s"
    awk "BEGIN{exit !($t < $best_time)}" && { best_time=$t; best=$url; }
  done
  echo "$best"
}

# Termux 主源候選
if [ "$REGION" = "cn" ]; then
  TERMUX_MAIN_MIRRORS=(
    "https://mirrors.tuna.tsinghua.edu.cn/termux/apt/termux-main"
    "https://mirrors.aliyun.com/termux/apt/termux-main"
    "https://mirrors.ustc.edu.cn/termux/apt/termux-main"
    "https://mirrors.bfsu.edu.cn/termux/apt/termux-main"
  )
else
  TERMUX_MAIN_MIRRORS=(
    "https://packages.termux.dev/apt/termux-main"
    "https://mirror.grimler.se/termux/apt/termux-main"
    "https://termux.a3li.re/termux-main"
  )
fi

MAIN_MIRROR=$(pick_mirror "${TERMUX_MAIN_MIRRORS[@]}")
[ -z "$MAIN_MIRROR" ] && MAIN_MIRROR="${TERMUX_MAIN_MIRRORS[0]}"
echo -e "${GREEN}✔ 選定 Termux 主源: $MAIN_MIRROR${NC}"

# TUR 源候選
if [ "$REGION" = "cn" ]; then
  TUR_MIRRORS=(
    "https://mirrors.tuna.tsinghua.edu.cn/termux/apt/tur"
    "https://mirrors.aliyun.com/termux/apt/tur"
  )
else
  TUR_MIRRORS=(
    "https://tur.kcubeterm.com"
    "https://packages.termux.dev/apt/tur"
  )
fi
TUR_MIRROR=$(pick_mirror "${TUR_MIRRORS[@]}")
[ -z "$TUR_MIRROR" ] && TUR_MIRROR="${TUR_MIRRORS[0]}"
echo -e "${GREEN}✔ 選定 TUR 源: $TUR_MIRROR${NC}"

# ============================================================
# 1. 寫入 Termux 源 + 基礎套件（失敗自動換源重試）
# ============================================================
step "1/5 配置 Termux 源並安裝基礎工具"
cp $PREFIX/etc/apt/sources.list $PREFIX/etc/apt/sources.list.bak 2>/dev/null || true

apply_main_mirror(){
  local m="$1"
  echo "deb ${m} stable main" > $PREFIX/etc/apt/sources.list
  apt update -y ${DPKG_OPTS[@]} || return 1
}

apply_tur_mirror(){
  local m="$1"
  echo "deb ${m} tur-packages main" > $PREFIX/etc/apt/sources.list.d/tur.list 2>/dev/null || \
  echo "deb ${m} main" > $PREFIX/etc/apt/sources.list.d/tur.list
}

for M in "${TERMUX_MAIN_MIRRORS[@]}"; do
  echo "嘗試主源: $M"
  if apply_main_mirror "$M"; then MAIN_MIRROR="$M"; break; fi
  warn "該源失敗，換下一個..."
done

# 安裝基礎
pkg install proot-distro pulseaudio wget git curl -y ${DPKG_OPTS[@]}

# termux-x11-nightly：優先 TUR，失敗回退 x11-repo 的 termux-x11
X11_OK=0
for M in "${TUR_MIRRORS[@]}"; do
  echo "嘗試 TUR 源: $M"
  apply_tur_mirror "$M"
  if apt update -y ${DPKG_OPTS[@]} && pkg install termux-x11-nightly -y ${DPKG_OPTS[@]}; then
    X11_OK=1; break
  fi
  warn "該 TUR 源失敗，換下一個..."
done
if [ "$X11_OK" != "1" ]; then
  warn "TUR 全部失敗，回退到 x11-repo 的 termux-x11"
  pkg install x11-repo -y ${DPKG_OPTS[@]}
  apt update -y ${DPKG_OPTS[@]}
  pkg install termux-x11 -y ${DPKG_OPTS[@]}
fi
echo -e "${GREEN}✔ Termux 側基礎完成${NC}"

# ============================================================
# 2. Ubuntu 容器
# ============================================================
step "2/5 安裝 Ubuntu 容器"
proot-distro install ubuntu || warn "Ubuntu 已存在，跳過"

# ============================================================
# 3. 容器內：自動換 Ubuntu 鏡像 + XFCE + Win11 主題
# ============================================================
step "3/5 容器內安裝 XFCE 與 Windows 11 風格（含自動選鏡像）"
proot-distro login ubuntu --shared-tmp -- bash << 'UBEOF'
set -e
export DEBIAN_FRONTEND=noninteractive
DPKG_OPTS=(-o Dpkg::Options::="--force-confdef" -o Dpkg::Options::="--force-confold")

# ---------- 自動選 Ubuntu 鏡像 ----------
echo "==> 偵測 Ubuntu 版本代號"
. /etc/os-release
CODENAME="$VERSION_CODENAME"   # 如 jammy / noble

UB_MIRRORS=(
  "https://mirrors.tuna.tsinghua.edu.cn/ubuntu"
  "https://mirrors.aliyun.com/ubuntu"
  "https://mirrors.ustc.edu.cn/ubuntu"
  "http://archive.ubuntu.com/ubuntu"
)

UB_OK=0
for M in "${UB_MIRRORS[@]}"; do
  echo "  嘗試 Ubuntu 鏡像: $M"
  cat > /etc/apt/sources.list << LISTEOF
deb ${M} ${CODENAME} main restricted universe multiverse
deb ${M} ${CODENAME}-updates main restricted universe multiverse
deb ${M} ${CODENAME}-security main restricted universe multiverse
LISTEOF
  if apt update -y "${DPKG_OPTS[@]}" 2>/dev/null; then
    echo "  ✔ 鏡像可用: $M"
    UB_OK=1; break
  fi
  echo "  ✘ 該鏡像失敗，換下一個..."
done
[ "$UB_OK" = "1" ] || { echo "✘ 所有鏡像都失敗"; exit 1; }

apt upgrade -y "${DPKG_OPTS[@]}"

# ---------- XFCE ----------
apt install -y "${DPKG_OPTS[@]}" xfce4 xfce4-panel xfce4-terminal thunar \
               dbus-x11 language-pack-zh-hans fonts-noto-cjk locales \
               pulseaudio-utils mousepad xfce4-taskmanager ristretto

# 中文環境
sed -i 's/# zh_CN.UTF-8/zh_CN.UTF-8/' /etc/locale.gen && locale-gen

# ---------- Win11 主題（下載失敗自動重試） ----------
mkdir -p /usr/share/themes /usr/share/icons
dl(){
  local url="$1" dest="$2" i
  for i in 1 2 3; do
    git clone --depth 1 "$url" "$dest" && return 0
    echo "  重試 $i/3..."
    sleep 2
  done
  # git 全失敗 → 用 tar.gz 下載兜底
  curl -sL "${url%/archive/refs/heads/main.git}/archive/refs/heads/main.tar.gz" \
    | tar xz -C "$(dirname "$dest")" --one-top-level="$(basename "$dest")" 2>/dev/null && return 0
  return 1
}
dl https://github.com/B00merang-Project/Windows-11.git /usr/share/themes/Windows-11 \
  || echo "  ⚠ Windows-11 主題下載失敗（可之後手動補裝）"
dl https://github.com/B00merang-Project/Windows-11-Icons.git /usr/share/icons/Windows-11-Icons \
  || echo "  ⚠ Windows-11 圖示下載失敗（可之後手動補裝）"

# ---------- 面板佈局 ----------
P="$HOME/.config/xfce4/xfconf/xfce-perchannel-xml"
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
      </property>
    </property>
  </property>
  <property name="plugins" type="empty">
    <property name="plugin-1" type="string" value="whiskermenu"/>
    <property name="plugin-2" type="string" value="windowmenu"/>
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

# ============================================================
# 4. 啟動腳本
# ============================================================
step "4/5 建立啟動腳本"
cat > ~/start-w11.sh << 'STEOF'
#!/data/data/com.termux/files/usr/bin/bash
pkill -f termux-x11 2>/dev/null; pkill pulseaudio 2>/dev/null; sleep 1
termux-x11 :0 & sleep 2
pulseaudio --start \
  --load="module-native-protocol-tcp auth-ip-acl=127.0.0.1 auth-anonymous=1" \
  --exit-idle-time=-1 2>/dev/null
proot-distro login ubuntu --shared-tmp -- bash -c "
  export DISPLAY=:0 PULSE_SERVER=127.0.0.1 LANG=zh_CN.UTF-8
  dbus-launch --exit-with-session startxfce4
"
STEOF
chmod +x ~/start-w11.sh

# ============================================================
# 5. 完成
# ============================================================
step "5/5 完成"
echo -e "${GREEN}"
echo "╔══════════════════════════════════════════╗"
echo "║               安裝完成！                 ║"
echo "║  啟動桌面:   bash ~/start-w11.sh         ║"
echo "║  結束桌面:   pkill -f termux-x11         ║"
echo "╚══════════════════════════════════════════╝"
echo -e "${NC}"
echo "⚠️  記得安裝 termux-x11 APK 本體："
echo "    https://github.com/termux/termux-x11/releases"
echo "    下載 app-arm64-v8a-debug.apk 安裝到手机"
MAINEOF
chmod +x ~/setup-w11-desktop.sh
bash ~/setup-w11-desktop.sh
