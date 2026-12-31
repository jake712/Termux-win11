# Termux-win11
Termux + XFCE + Windows 11 風格主題

1.下載termux: https://github.com/termux/termux-app/releases/

2.下載termux-x11:https://github.com/termux/termux-x11/releases/

3.複制run.sh 指令在termux 一鍵安裝

```
# 看裝了哪些主題名
ls ~/.themes/ 2>/dev/null || ls /usr/share/themes/ | grep -i fluent

# 設定（名稱以實際列出為準，一般是 Fluent、Fluent-Dark 等）
xfconf-query -c xsettings -p /Net/ThemeName -s "Fluent" --create -t string
xfconf-query -c xsettings -p /Net/IconThemeName -s "Windows-11-Icons" --create -t string

```



