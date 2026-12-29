#!/data/data/com.termux/files/usr/bin/bash
# ============================================================
#  pc — Termux 桌面虛擬機管理腳本（修改版）
#  指令：
#    開桌面:  pc start     關桌面:  pc stop
#    進終端:  pc shell     查狀態:  pc status
#    備份設定: pc backup   解除安裝: pc uninstall
# ============================================================

VM_DIR="$PREFIX/var/pc-vm"
VM_DISK="$VM_DIR/windows.img"
PID_FILE="$VM_DIR/vm.pid"
LOG_FILE="$VM_DIR/vm.log"
BACKUP_DIR="$HOME/pc-backup"

mkdir -p "$VM_DIR"

# ---------- 工具函數 ----------
vm_running() {
    [ -f "$PID_FILE" ] && kill -0 "$(cat "$PID_FILE")" 2>/dev/null
}

# ---------- 開桌面 ----------
pc_start() {
    if vm_running; then
        echo "⚠️  桌面已在執行中 (PID: $(cat "$PID_FILE"))"
        return 1
    fi
    [ -f "$VM_DISK" ] || { echo "❌ 找不到磁碟映像：$VM_DISK，請先安裝"; return 1; }

    echo "🚀 正在啟動桌面…"
    nohup qemu-system-x86_64 \
        -m 4G -smp 4 \
        -hda "$VM_DISK" \
        -netdev user,id=net0 -device e1000,netdev=net0 \
        -vnc :1 \
        -daemonize -pidfile "$PID_FILE" \
        >> "$LOG_FILE" 2>&1

    sleep 2
    if vm_running; then
        echo "✅ 桌面已啟動 (PID: $(cat "$PID_FILE"))"
        echo "📺 使用 VNC 客戶端連線：127.0.0.1:5902"
    else
        echo "❌ 啟動失敗，請查看日誌：pc status / cat $LOG_FILE"
        return 1
    fi
}

# ---------- 關桌面 ----------
pc_stop() {
    if ! vm_running; then
        echo "ℹ️  桌面目前未執行"
        return 0
    fi
    PID=$(cat "$PID_FILE")
    echo "🛑 正在關閉桌面 (PID: $PID)…"
    kill "$PID" 2>/dev/null
    for i in $(seq 1 10); do
        kill -0 "$PID" 2>/dev/null || break
        sleep 1
    done
    kill -9 "$PID" 2>/dev/null
    rm -f "$PID_FILE"
    echo "✅ 桌面已關閉"
}

# ---------- 進終端 ----------
pc_shell() {
    echo "🖥️  進入管理終端（輸入 exit 離開）"
    bash
}

# ---------- 查狀態 ----------
pc_status() {
    echo "══════════ PC 狀態 ══════════"
    if vm_running; then
        echo "狀態   : 🟢 執行中 (PID: $(cat "$PID_FILE"))"
    else
        echo "狀態   : 🔴 已停止"
    fi
    echo "磁碟   : $VM_DISK"
    [ -f "$VM_DISK" ] && du -h "$VM_DISK" | awk '{print "大小   : " $1}'
    echo "日誌   : $LOG_FILE"
    [ -f "$LOG_FILE" ] && echo "最近日誌：" && tail -n 5 "$LOG_FILE"
    echo "═════════════════════════════"
}

# ---------- 備份設定 ----------
pc_backup() {
    mkdir -p "$BACKUP_DIR"
    STAMP=$(date +%Y%m%d_%H%M%S)
    OUT="$BACKUP_DIR/pc-backup_$STAMP.tar.gz"
    echo "💾 正在備份設定與磁碟映像到 $OUT …"
    tar -czf "$OUT" -C "$(dirname "$VM_DIR")" "$(basename "$VM_DIR")" 2>/dev/null
    if [ -f "$OUT" ]; then
        echo "✅ 備份完成：" && du -h "$OUT"
    else
        echo "❌ 備份失敗"
        return 1
    fi
}

# ---------- 解除安裝 ----------
pc_uninstall() {
    echo "⚠️  這將刪除虛擬機磁碟與所有設定（備份不會刪除）"
    read -rp "確定要解除安裝嗎？(y/N): " ans
    [ "$ans" = "y" ] || [ "$ans" = "Y" ] || { echo "已取消"; return 0; }
    pc_stop
    rm -rf "$VM_DIR"
    echo "✅ 已解除安裝（備份保留於 $BACKUP_DIR）"
}

# ---------- 主選單 ----------
case "$1" in
    start)      pc_start ;;
    stop)       pc_stop ;;
    shell)      pc_shell ;;
    status)     pc_status ;;
    backup)     pc_backup ;;
    uninstall)  pc_uninstall ;;
    *)
        echo "╔══════════ PC 管理工具 ══════════╗"
        echo "║ 開桌面:   pc start    關桌面:   pc stop      ║"
        echo "║ 進終端:   pc shell                                  ║"
        echo "║ 查狀態:   pc status                                 ║"
        echo "║ 備份設定: pc backup                                 ║"
        echo "║ 解除安裝: pc uninstall                              ║"
        echo "╚═══════════════════════════════════╝"
        ;;
esac
