#!/bin/sh
#==============================================================================
# run_8mf.sh - Unified wrapper for 8MF Batch (update or view)
# Usage: run_8mf.sh [update|view]
#==============================================================================

# Informix environment
INFORMIXDIR=/mnt1/informix
INFORMIXSERVER=prod_shm
ONCONFIG=onconfig.prod
INFORMIXSQLHOSTS="${INFORMIXDIR}/etc/sqlhosts"
PATH="${INFORMIXDIR}/bin:${PATH}"

export INFORMIXDIR INFORMIXSERVER ONCONFIG INFORMIXSQLHOSTS
export PATH

# Application settings
APP_HOME=/opt/sisdb
BIN_DIR="${APP_HOME}/bin"
LOG_DIR="${APP_HOME}/logs"
REPORT_DIR="${APP_HOME}/reports"
BATCH_USER="ujang"
BATCH_CMPY="SA"

# Mode selection
MODE="${1:-update}"   # default to update

case "${MODE}" in
    view)
        PROGRAM="8MF_VIEW_BATCH.4gi"
        LOG_SUFFIX="view"
        ;;
    update|*)
        PROGRAM="8MF_BATCH.4gi"
        LOG_SUFFIX="batch"
        ;;
esac

DATE_STAMP=$(date +%Y%m%d_%H%M%S)
LOG_FILE="${LOG_DIR}/8mf_${LOG_SUFFIX}_${DATE_STAMP}.log"
ERR_FILE="${LOG_DIR}/8mf_${LOG_SUFFIX}_${DATE_STAMP}.err"

mkdir -p "${LOG_DIR}" 2>/dev/null
mkdir -p "${REPORT_DIR}" 2>/dev/null

log_message() {
    _msg="$1"
    _timestamp=$(date +'%Y-%m-%d %H:%M:%S')
    echo "${_timestamp} - ${_msg}" >> "${LOG_FILE}"
}

# Send email alert (optional)
send_alert() {
    _subject="$1"
    _body="$2"
    _to="${ALERT_EMAIL:-}"
    if [ -n "${_to}" ] && command -v mail >/dev/null 2>&1; then
        echo "${_body}" | mail -s "${_subject}" "${_to}" 2>/dev/null
    fi
}

log_message "=========================================="
log_message "8MF ${MODE} job starting"
log_message "Company: ${BATCH_CMPY}"
log_message "User: ${BATCH_USER}"
log_message "Program: ${PROGRAM}"
log_message "Log file: ${LOG_FILE}"
log_message "=========================================="

cd "${BIN_DIR}" 2>/dev/null || {
    log_message "ERROR: Cannot change to ${BIN_DIR}"
    exit 1
}

# Export environment variables needed by 4GL
export BATCH_MODE=Y
export BATCH_CMPY
export BATCH_USER
export DEBUG_MODE="${DEBUG_MODE:-N}"
export LOG_FILE

# Execute the chosen program
fglgo "${PROGRAM}" >> "${LOG_FILE}" 2>> "${ERR_FILE}"
EXIT_CODE=$?

if [ "${EXIT_CODE}" -eq 0 ]; then
    log_message "SUCCESS: ${MODE} completed"
else
    log_message "FAILURE: ${MODE} failed with code ${EXIT_CODE}"
    if [ -f "${ERR_FILE}" ]; then
        _ERR_TAIL=$(tail -5 "${ERR_FILE}" 2>/dev/null)
        log_message "Last error: ${_ERR_TAIL}"
        send_alert "8MF ${MODE} FAILED (code ${EXIT_CODE})" "${_ERR_TAIL}"
    fi
fi

log_message "=========================================="
log_message "8MF ${MODE} ended (exit: ${EXIT_CODE})"
log_message "=========================================="

exit ${EXIT_CODE}
