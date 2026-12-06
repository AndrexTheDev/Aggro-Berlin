class_name AuditBreadcrumb
extends RefCounted
## Datei-Breadcrumbs fuer CI-Diagnose: ueberleben einen timeout-Kill,
## anders als stdout (block-gepuffert, geht beim Kill verloren).
## Jede mark()-Meldung haengt eine Zeile an user://audit_progress.log an,
## mit explizitem close() pro Zeile (kein Puffer).
const LOG := "user://audit_progress.log"


static func mark(msg: String) -> void:
    var f := FileAccess.open(LOG, FileAccess.READ_WRITE)
    if f == null:
        f = FileAccess.open(LOG, FileAccess.WRITE)
    if f == null:
        return
    f.seek_end()
    f.store_line("%d  %s" % [Time.get_ticks_msec(), msg])
    f.close()


static func reset() -> void:
    var f := FileAccess.open(LOG, FileAccess.WRITE)
    if f != null:
        f.close()
