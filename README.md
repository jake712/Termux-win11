# Termux-win11
Termux + XFCE + Windows 11 風格主題

1.下載termux: https://github.com/termux/termux-app/releases/

2.下載termux-x11:https://github.com/termux/termux-x11/releases/

3.複制run.sh 指令在termux 一鍵安裝

```
# 進容器
cd /tmp

# 1. 下載（GitHub 直連失敗就用 ghproxy 加速）
wget https://github.com/vinceliuice/Fluent-gtk-theme/archive/refs/tags/2026-12-26.zip -O fluent.zip
# 若失敗改用：
# wget https://mirror.ghproxy.com/https://github.com/vinceliuice/Fluent-gtk-theme/archive/refs/tags/2026-12-26.zip -O fluent.zip

# 2. 解壓
unzip -o fluent.zip

# 3. 進目錄（解壓後資料夾名會帶版本號）
cd Fluent-gtk-theme-2026-12-26

# 4. 安裝（預設淺色藍色）
./install.sh --libadwaita
```



