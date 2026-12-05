#Requires AutoHotkey v2.0
#SingleInstance Off

; ============================================================
; Lightroom Classic helper macros
;  Ctrl+Alt+F12 : select existing subject mask
;  Ctrl+Alt+F10 : copy ONLY Basic panel settings
;                 (paste is native Ctrl+Shift+V)
;  Ctrl+Alt+F9  : calibrate copy dialog (real clicks x3)
;  Ctrl+Alt+F8  : create a NEW subject mask
; Mask macros locate UI elements with ImageSearch against the
; tpl_*.png templates next to this script (no stored coords,
; so panel layout shifts do not break them). Only the copy
; macro still uses coords, in coords.ini next to this script.
; A small always-on-top button panel mirrors the hotkeys.
;
; Loupedeck buttons: use the "launch application" action with
; the run_*.vbs files next to this script. They start this
; script one-shot with an argument (select/create/copy) and
; exit without touching the resident instance. Keyboard
; shortcuts from Loupedeck buttons do NOT work: verified
; 2026-12-05, Loupedeck button presses produce no OS key
; events at all (actions run through the Lightroom plugin
; path with its default command set instead).
; ============================================================

IniPath := A_ScriptDir "\coords.ini"
TplDir := A_ScriptDir

; ---------- one-shot mode (Loupedeck direct launch) ----------
if (A_Args.Length >= 1) {
    switch A_Args[1] {
        case "select", "go": RunInLr(DoSelect)
        case "create": RunInLr(CreateSubject)
        case "copy": RunInLr(CopyBasics)
        case "calibcopy": RunInLr(CalibrateCopy)
        case "ping": FileAppend("ping " A_Now "`n", A_ScriptDir "\oneshot-test.log")
    }
    ExitApp
}

; ---------- resident mode ----------
; #SingleInstance is Off (so one-shots can run), so guard
; against a second resident by checking for the panel window.
if WinExist("LrC ahk_class AutoHotkeyGUI")
    ExitApp

#HotIf WinActive("ahk_exe Lightroom.exe")
^!F12:: DoSelect()
^!F10:: CopyBasics()
^!F9:: CalibrateCopy()
^!F8:: CreateSubject()
#HotIf

TrayTip("LrC macros ready", "Panel buttons or F12 mask / F10 copy")

; ---------- button panel ----------

Panel := Gui("+AlwaysOnTop +ToolWindow", "LrC")
Panel.SetFont("s10")
Panel.AddButton("x6 y6 w118 h36", "マスク選択").OnEvent("Click", (*) => RunInLr(DoSelect))
Panel.AddButton("x130 y6 w118 h36", "基本コピー").OnEvent("Click", (*) => RunInLr(CopyBasics))
Panel.AddButton("x6 y48 w118 h36", "被写体作成").OnEvent("Click", (*) => RunInLr(CreateSubject))
Panel.AddButton("x130 y48 w118 h36", "コピー座標").OnEvent("Click", (*) => RunInLr(CalibrateCopy))
Panel.OnEvent("Close", (*) => Panel.Hide())
A_TrayMenu.Add("パネル表示", (*) => Panel.Show())
A_TrayMenu.Default := "パネル表示"
Panel.Show("x8 y8 NoActivate")

RunInLr(fn) {
    if !WinExist("ahk_exe Lightroom.exe") {
        ToolTip("Lightroom が起動していません")
        SetTimer(() => ToolTip(), -2500)
        return
    }
    WinActivate("ahk_exe Lightroom.exe")
    if WinWaitActive("ahk_exe Lightroom.exe", , 2)
        fn()
}

; ---------- image search helpers ----------

FindTpl(file, w, h, x1, y1, x2, y2, &cx, &cy) {
    global TplDir
    if ImageSearch(&fx, &fy, x1, y1, x2, y2, "*20 " TplDir "\" file) {
        cx := fx + w // 2
        cy := fy + h // 2
        return true
    }
    return false
}

; Opens the floating mask panel if needed. Returns false on failure.
OpenMaskPanel() {
    CoordMode("Pixel", "Screen")
    CoordMode("Mouse", "Screen")
    ; already open? (icon in selected state)
    if FindTpl("tpl_icon_on.png", 44, 44, 3250, 690, 3800, 880, &cx, &cy)
        return true
    if !FindTpl("tpl_icon.png", 44, 44, 3250, 690, 3800, 880, &cx, &cy) {
        ToolTip("マスキングアイコンが見つかりません")
        SetTimer(() => ToolTip(), -3000)
        return false
    }
    Click(cx, cy)
    Sleep(800)
    return true
}

FindPlus(&cx, &cy) {
    if FindTpl("tpl_plus.png", 52, 52, 2800, 60, 3450, 480, &px, &py) {
        cx := px
        cy := py
        return true
    }
    ToolTip("マスクパネル（＋）が見つかりません")
    SetTimer(() => ToolTip(), -3000)
    return false
}

; ---------- subject mask (image-recognition) ----------

DoSelect() {
    CoordMode("Mouse", "Screen")
    MouseGetPos(&curX, &curY)
    if !OpenMaskPanel()
        return
    if !FindPlus(&px, &py)
        return
    ; first mask row sits at a fixed offset from the + button
    Click(px + 61, py + 67)
    MouseMove(curX, curY, 0)
}

CreateSubject() {
    CoordMode("Mouse", "Screen")
    MouseGetPos(&curX, &curY)
    if !OpenMaskPanel()
        return
    if !FindPlus(&px, &py)
        return
    Click(px, py)
    Sleep(700)
    if !FindTpl("tpl_subject.png", 170, 36, 2950, 120, 3500, 450, &sx, &sy) {
        ToolTip("「被写体を選択」が見つかりません")
        SetTimer(() => ToolTip(), -3000)
        return
    }
    Click(sx, sy)
    MouseMove(curX, curY, 0)
}

; ---------- copy Basic panel only ----------

CopyBasics() {
    global IniPath
    nx := IniRead(IniPath, "copy", "noneX", "")
    ny := IniRead(IniPath, "copy", "noneY", "")
    bx := IniRead(IniPath, "copy", "basicX", "")
    by := IniRead(IniPath, "copy", "basicY", "")
    cx := IniRead(IniPath, "copy", "copyX", "")
    cy := IniRead(IniPath, "copy", "copyY", "")
    if (nx = "" || bx = "" || cx = "") {
        ToolTip("Copy macro not calibrated yet. Open the Copy Settings dialog (Ctrl+Shift+C), then press Ctrl+Alt+F9.")
        SetTimer(() => ToolTip(), -4000)
        return
    }
    CoordMode("Mouse", "Screen")
    MouseGetPos(&curX, &curY)
    Send("^+c")
    SetTitleMatchMode(2)
    if WinWaitActive("設定をコピー", , 2) || WinWaitActive("Copy Settings", , 1)
        Sleep(150)
    else
        Sleep(900)
    Click(nx, ny)
    Sleep(120)
    Click(bx, by)
    Sleep(120)
    Click(cx, cy)
    Sleep(150)
    MouseMove(curX, curY, 0)
}

CalibrateCopy() {
    global IniPath
    CoordMode("Mouse", "Screen")
    steps := ["1/3: Click CHECK NONE (for real).", "2/3: Click the BASIC checkbox.", "3/3: Click the COPY button."]
    pts := []
    for _, label in steps {
        ToolTip("Copy calibration " label " (Esc = cancel)")
        if !WaitClick() {
            ToolTip()
            return
        }
        MouseGetPos(&px, &py)
        pts.Push([px, py])
        Sleep(250)
    }
    IniWrite(pts[1][1], IniPath, "copy", "noneX")
    IniWrite(pts[1][2], IniPath, "copy", "noneY")
    IniWrite(pts[2][1], IniPath, "copy", "basicX")
    IniWrite(pts[2][2], IniPath, "copy", "basicY")
    IniWrite(pts[3][1], IniPath, "copy", "copyX")
    IniWrite(pts[3][2], IniPath, "copy", "copyY")
    ToolTip("Copy coords saved. Ctrl+Alt+F10 = copy Basic only.")
    SetTimer(() => ToolTip(), -3000)
}

; ---------- shared wait helpers ----------

WaitClick() {
    Loop {
        if GetKeyState("Esc", "P")
            return false
        if GetKeyState("LButton", "P") {
            KeyWait("LButton")
            return true
        }
        Sleep(30)
    }
}
