#!/bin/bash
set -e

LABEL="com.uedasoft.datachannelcli"
PLIST_PATH="/Library/LaunchDaemons/${LABEL}.plist"
TMP_JSON="/tmp/${LABEL}.json"

# スクリプト自身のディレクトリと実行ユーザーを自動取得
WORK_DIR="$(cd "$(dirname "$0")" && pwd)"
EXEC_PATH="${WORK_DIR}/DataChannelCli"
RUN_USER="$(id -un)"

OUT_LOG="/tmp/DataChannelCli.out.log"
ERR_LOG="/tmp/DataChannelCli.err.log"

show_help() {
    cat << EOF
Usage: ./$(basename "$0") <command>

Commands:
  setup       .plist を生成・配置してシステムデーモンとして自動起動登録します
  kickstart   サービスを強制再起動します（設定変更なしのリスタート用）
  status      現在の稼働状況（PID・終了コード）と直近のログを表示します
  stop        サービスを停止し、自動起動登録を解除します
  log         標準出力・エラーログをリアルタイム表示します (Ctrl+Cで終了)
  help        このヘルプを表示します
EOF
}

cmd_setup() {
    # 仮想環境が activate されている場合はその PATH を引き継ぐ
    if [ -n "$VIRTUAL_ENV" ]; then
        ENV_PATH="${VIRTUAL_ENV}/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
        VENV_JSON="\"VIRTUAL_ENV\": \"${VIRTUAL_ENV}\","
        echo "仮想環境を検出しました: ${VIRTUAL_ENV}"
    else
        ENV_PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
        VENV_JSON=""
        echo "※仮想環境が activate されていません（システム標準の PATH で設定します）"
    fi

    cat << EOF > "${TMP_JSON}"
{
  "Label": "${LABEL}",
  "UserName": "${RUN_USER}",
  "ProgramArguments": [
    "${EXEC_PATH}"
  ],
  "WorkingDirectory": "${WORK_DIR}",
  "EnvironmentVariables": {
    ${VENV_JSON}
    "PATH": "${ENV_PATH}"
  },
  "RunAtLoad": true,
  "KeepAlive": true,
  "ThrottleInterval": 30,
  "StandardOutPath": "${OUT_LOG}",
  "StandardErrorPath": "${ERR_LOG}"
}
EOF

    sudo plutil -convert xml1 -o "${PLIST_PATH}" "${TMP_JSON}"
    rm -f "${TMP_JSON}"

    sudo chown root:wheel "${PLIST_PATH}"
    sudo chmod 644 "${PLIST_PATH}"

    sudo launchctl bootout system "${PLIST_PATH}" 2>/dev/null || true
    sudo launchctl bootstrap system "${PLIST_PATH}"

    echo "✅ セットアップ完了: ${LABEL}"
}

cmd_kickstart() {
    echo "🔄 再起動中..."
    sudo launchctl bootout system "${PLIST_PATH}" 2>/dev/null || true
    sudo launchctl bootstrap system "${PLIST_PATH}"
    echo "✅ 再起動しました"
}

cmd_status() {
    echo "=== Launchd Status (PID / LastExitStatus / Label) ==="
    sudo launchctl list | grep "${LABEL}" || echo "未登録または停止中です"
    echo ""
    echo "=== Recent Logs ==="
    tail -n 10 "${OUT_LOG}" "${ERR_LOG}" 2>/dev/null || echo "ログファイルはまだありません"
}

cmd_stop() {
    sudo launchctl bootout system "${PLIST_PATH}" 2>/dev/null || true
    echo "🛑 サービスを停止・解除しました（.plistファイルは残っています）"
}

cmd_log() {
    tail -f "${OUT_LOG}" "${ERR_LOG}"
}

case "$1" in
    setup)
        cmd_setup
        ;;
    kickstart)
        cmd_kickstart
        ;;
    status)
        cmd_status
        ;;
    stop)
        cmd_stop
        ;;
    log)
        cmd_log
        ;;
    help|"")
        show_help
        ;;
    *)
        echo "不明なコマンドです: $1"
        show_help
        exit 1
        ;;
esac

