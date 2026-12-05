' SlamVision cable-style grid guide (v1.1).
'
' Every node is created once in GuideInit() from the layout constants in m.G
' and is only repositioned / restyled afterwards. Nothing is created or removed
' per keypress. tools/guide_mock.py reads m.G from this file and draws the same
' layout to a PNG for review, so keep m.G a flat literal of integers.
'
' Layout (FHD 1920x1080, everything inside the 5% safe area 96..1824 x 54..1026):
'   header  : logo, clock, focused program details      | live picture (PIP)
'   chips   : ON DEMAND, key hints
'   ruler   : day label + four 30-minute slots
'   rows    : 6 channel rows, cells sized by duration

sub GuideInit()
    m.G = {
        x0: 96, x1: 1824, y0: 54,
        pipX: 1260, pipY: 58, pipW: 560, pipH: 315, pipB: 4,
        detW: 1128,
        logoY: 46, titleY: 112, metaY: 182, chanY: 226, synY: 268,
        chipY: 392, chipH: 50, odW: 300, chipGap: 12,
        chW: 262, gap: 6,
        rulerY: 456, rulerH: 44,
        rowsY: 506, rowH: 84, rows: 6,
        slots: 4, slotSec: 1800,
        maxCells: 24, minTextW: 84, minSubW: 130, minArrowW: 170, minCellW: 10, padX: 12
    }
    g = m.G
    g.gridX = g.x0 + g.chW + g.gap
    g.gridW = g.x1 - g.gridX
    g.visSec = g.slots * g.slotSec

    m.gC = {
        bg: "0x0A0E18FF", panel: "0x081030FF", chBg: "0x0E1630FF", chFocus: "0x1C2A52FF",
        cellNow: "0x1A2744FF", cellLater: "0x121A2EFF", cellGap: "0x0D1322FF",
        focus: "0xFACC15FF", focusText: "0x0A0E18FF",
        yellow: "0xFACC15FF", blue: "0x8FD3FFFF", white: "0xFFFFFFFF", soft: "0xE2E8F0FF",
        dim: "0x9FB3D9FF", faint: "0x5B6B8CFF"
    }

    m.gRow = 0           ' -1 = chip bar, 0+ = channel index
    m.gPi = 0            ' index into the focused channel's normalized program list
    m.gChip = 0          ' 0 = ON DEMAND (the only chip; when m.gRow = -1)
    m.gLastRow = 0       ' channel row to return to from the chip bar
    m.gTop = 0           ' first visible channel index
    m.gOff = 0           ' unix start of the visible window (half-hour aligned)
    m.gAnchor = 0        ' time the user is browsing; Up/Down keep it
    m.gIndex = {}        ' channel id -> normalized program list (built lazily)
    m.gRendered = false

    fTitle = MakeFont("Oswald-Bold.ttf", 44)
    fMeta = MakeFont("Oswald-Regular.ttf", 30)
    fChan = MakeFont("Oswald-Regular.ttf", 28)
    fSyn = MakeFont("Oswald-Regular.ttf", 26)
    fLogo = MakeFont("Oswald-Bold.ttf", 44)
    fSub = MakeFont("Oswald-Regular.ttf", 26)
    fClock = MakeFont("Oswald-Regular.ttf", 40)
    fChip = MakeFont("Oswald-Bold.ttf", 26)
    fHint = MakeFont("Oswald-Regular.ttf", 24)
    fRuler = MakeFont("Oswald-Bold.ttf", 26)
    fNum = MakeFont("Oswald-Bold.ttf", 36)
    fName = MakeFont("Oswald-Regular.ttf", 22)
    fCellT = MakeFont("Oswald-Bold.ttf", 28)
    fCellS = MakeFont("Oswald-Regular.ttf", 23)

    root = m.top.FindNode("gGrid")
    m.gGrid = root
    c = m.gC
    textW = g.detW

    ' header
    GAddLabel(root, g.x0, g.logoY, 330, 60, "SLAMVISION", fLogo, c.yellow)
    GAddLabel(root, g.x0 + 228, g.logoY + 18, 300, 36, "CHANNEL GUIDE", fSub, c.blue)
    m.gClock = GAddLabel(root, g.x0 + textW - 360, g.logoY + 4, 360, 56, "", fClock, c.blue)
    m.gClock.horizAlign = "right"
    m.gTitle = GAddLabel(root, g.x0, g.titleY, textW, 66, "", fTitle, c.white)
    m.gMeta = GAddLabel(root, g.x0, g.metaY, textW, 40, "", fMeta, c.yellow)
    m.gChan = GAddLabel(root, g.x0, g.chanY, textW, 38, "", fChan, c.blue)
    m.gSyn = GAddLabel(root, g.x0, g.synY, textW, 76, "", fSyn, c.soft)
    m.gSyn.wrap = true
    m.gSyn.maxLines = 2

    ' live picture frame (the Video node itself is positioned by SetVideoRect)
    GAddRect(root, g.pipX - g.pipB, g.pipY - g.pipB, g.pipW + 2 * g.pipB, g.pipH + 2 * g.pipB, c.yellow)
    GAddRect(root, g.pipX, g.pipY, g.pipW, g.pipH, "0x000000FF")

    ' chip bar
    m.gOdBg = GAddRect(root, g.x0, g.chipY, g.odW, g.chipH, c.cellLater)
    m.gOdLbl = GAddLabel(root, g.x0, g.chipY, g.odW, g.chipH, "ON DEMAND", fChip, c.yellow)
    m.gOdLbl.horizAlign = "center"
    m.gOdLbl.vertAlign = "center"
    hintX = g.x0 + g.odW + 24
    m.gHint = GAddLabel(root, hintX, g.chipY, g.x1 - hintX, g.chipH, "", fHint, c.blue)
    m.gHint.horizAlign = "right"
    m.gHint.vertAlign = "center"

    ' time ruler
    GAddRect(root, g.x0, g.rulerY, g.chW, g.rulerH, c.panel)
    m.gDay = GAddLabel(root, g.x0 + g.padX, g.rulerY, g.chW - 2 * g.padX, g.rulerH, "", fRuler, c.yellow)
    m.gDay.vertAlign = "center"
    GAddRect(root, g.gridX, g.rulerY, g.gridW, g.rulerH, c.panel)
    m.gSlotLbl = []
    for s = 0 to g.slots - 1
        sx = GuideX(s * g.slotSec)
        if s > 0 then GAddRect(root, sx, g.rulerY + 8, 2, g.rulerH - 16, c.faint)
        sl = GAddLabel(root, sx + g.padX, g.rulerY, GuideX((s + 1) * g.slotSec) - sx - 2 * g.padX, g.rulerH, "", fRuler, c.yellow)
        sl.vertAlign = "center"
        m.gSlotLbl.Push(sl)
    end for
    m.gLeftMore = GAddLabel(root, g.gridX + 2, g.rulerY, 20, g.rulerH, Chr(8249), fRuler, c.blue)
    m.gLeftMore.vertAlign = "center"
    m.gRightMore = GAddLabel(root, g.x1 - 22, g.rulerY, 20, g.rulerH, Chr(8250), fRuler, c.blue)
    m.gRightMore.vertAlign = "center"
    m.gNowTick = GAddRect(root, g.gridX, g.rulerY + g.rulerH - 5, 4, 5, c.yellow)

    ' channel rows (fixed pool)
    m.gRowN = []
    cellH = g.rowH - g.gap
    for i = 0 to g.rows - 1
        y = g.rowsY + i * g.rowH
        rn = {}
        rn.chBg = GAddRect(root, g.x0, y, g.chW, cellH, c.chBg)
        rn.chBar = GAddRect(root, g.x0, y, 6, cellH, c.yellow)
        rn.num = GAddLabel(root, g.x0 + 16, y, 74, cellH, "", fNum, c.yellow)
        rn.num.vertAlign = "center"
        rn.name = GAddLabel(root, g.x0 + 94, y, g.chW - 94 - g.padX, cellH, "", fName, c.soft)
        rn.name.wrap = true
        rn.name.maxLines = 2
        rn.name.lineSpacing = 0
        rn.name.vertAlign = "center"
        rn.cells = []
        for k = 0 to g.maxCells - 1
            cell = {}
            cell.bg = GAddRect(root, g.gridX, y, 10, cellH, c.cellLater)
            cell.t = GAddLabel(root, g.gridX, y + 8, 10, 36, "", fCellT, c.white)
            cell.s = GAddLabel(root, g.gridX, y + 44, 10, 30, "", fCellS, c.dim)
            cell.bg.visible = false
            cell.t.visible = false
            cell.s.visible = false
            cell.pi = -1
            cell.kind = "later"
            rn.cells.Push(cell)
        end for
        rn.used = 0
        m.gRowN.Push(rn)
    end for

    m.gTick = m.top.FindNode("guideTick")
    if m.gTick <> invalid then m.gTick.ObserveField("fire", "onGuideTick")
end sub

function GAddRect(parent as Object, x as Integer, y as Integer, w as Integer, h as Integer, color as String) as Object
    r = parent.CreateChild("Rectangle")
    r.translation = [x, y]
    r.width = w
    r.height = h
    r.color = color
    return r
end function

function GAddLabel(parent as Object, x as Integer, y as Integer, w as Integer, h as Integer, text as String, font as Object, color as String) as Object
    l = parent.CreateChild("Label")
    l.translation = [x, y]
    l.width = w
    l.height = h
    l.font = font
    l.color = color
    l.text = text
    return l
end function

' x position on screen of a time offset (seconds from m.gOff), integer math so
' neighbouring cells share exact edges.
function GuideX(offSec as Integer) as Integer
    g = m.G
    return g.gridX + Int(offSec * g.gridW / g.visSec)
end function

' ---------- data ----------

sub GuideResetIndex()
    m.gIndex = {}
end sub

' Programs for one channel, sorted, without overlaps, and with "No information"
' fillers in every gap, so the list covers all time with no holes.
function GuideList(chIdx as Integer) as Object
    ch = m.channels[chIdx]
    cid = ToStr(ch.id)
    hit = m.gIndex[cid]
    if hit <> invalid then return hit
    src = ProgramsFor(m.guideData, cid)
    progs = []
    for each p in src
        if ToInt(p.stop) > ToInt(p.start) then progs.Push(p)
    end for
    sorted = true
    for i = 1 to progs.Count() - 1
        if progs[i].start < progs[i - 1].start then sorted = false
    end for
    if not sorted then progs.SortBy("start")
    out = []
    t = 0
    for each p in progs
        ps = ToInt(p.start)
        pe = ToInt(p.stop)
        if ps < t then ps = t
        if pe > ps
            if ps - t >= 60
                out.Push(GuideFiller(t, ps))
            else if ps > t and out.Count() > 0
                out[out.Count() - 1].stop = ps
            end if
            out.Push({ start: ps, stop: pe, title: ToStr(p.title), episode: ToStr(p.episode), filler: false })
            t = pe
        end if
    end for
    out.Push(GuideFiller(t, 2147000000))
    m.gIndex[cid] = out
    return out
end function

function GuideFiller(s as Integer, e as Integer) as Object
    return { start: s, stop: e, title: "No information", episode: "", filler: true }
end function

function GuideFindAt(list as Object, t as Integer) as Integer
    for i = 0 to list.Count() - 1
        if list[i].start <= t and t < list[i].stop then return i
    end for
    return list.Count() - 1
end function

function GuideMinOff() as Integer
    return FloorHalfHour(ServerNow())
end function

function GuideMaxOff() as Integer
    mx = GuideMinOff()
    if m.guideData <> invalid
        wEnd = ToInt(m.guideData.windowEnd)
        if wEnd > 0
            ' Keep the whole visible span inside the listings, so the right edge never shows
            ' "No information" just because the feed ends there.
            last = FloorHalfHour(wEnd - m.G.visSec)
            if last > mx then mx = last
        end if
    end if
    return mx
end function

sub GuideClampOff()
    if m.gOff > GuideMaxOff() then m.gOff = GuideMaxOff()
    if m.gOff < GuideMinOff() then m.gOff = GuideMinOff()
end sub

' ---------- open / close / select ----------

sub OpenGuide()
    if m.channels.Count() = 0
        ShowMessage("GUIDE NOT READY", "The channel list is still loading. Try again in a moment.", 4)
        return
    end if
    m.ui = "guide"
    m.banner.visible = false
    RefreshGuideIfOld(60)
    n = m.channels.Count()
    m.gRow = m.curIdx
    if m.gRow < 0 or m.gRow >= n then m.gRow = 0
    m.gLastRow = m.gRow
    m.gChip = 0
    nowT = ServerNow()
    m.gOff = FloorHalfHour(nowT)
    m.gAnchor = nowT
    m.gPi = GuideFindAt(GuideList(m.gRow), nowT)
    GuideCenterTop()
    SetVideoRect(true)
    m.guide.visible = true
    m.top.SetFocus(true)
    try
        GuideRenderAll()
    catch e
        DLog("guide render error: " + FormatErr(e))
        ShowMessage("GUIDE ERROR", "The guide hit a problem (" + FormatErr(e) + "). Press * for On Demand.", 6)
    end try
    if m.gTick <> invalid then m.gTick.control = "start"
end sub

sub CloseGuide()
    if m.gTick <> invalid then m.gTick.control = "stop"
    m.guide.visible = false
    m.ui = "tv"
    SetVideoRect(false)
    m.top.SetFocus(true)
end sub

sub GuideSelect()
    if m.gRow < 0
        CloseGuide()
        OpenCatalog()
        return
    end if
    idx = m.gRow
    CloseGuide()
    if idx = m.curIdx and m.playMode = "live"
        ShowBannerCurrent()
    else
        TuneIdx(idx)
    end if
end sub

' New guide data arrived while the guide is open: keep the user's place.
sub GuideDataChanged()
    GuideResetIndex()
    if m.ui <> "guide" then return
    n = m.channels.Count()
    if n = 0 then return
    if m.gLastRow >= n then m.gLastRow = n - 1
    if m.gRow >= n then m.gRow = n - 1
    if m.gRow >= 0 then m.gPi = GuideFindAt(GuideList(m.gRow), GuideAnchorIn())
    GuideClampTop()
    GuideRenderAll()
end sub

sub onGuideTick()
    if m.ui <> "guide" then return
    RefreshGuideIfOld(60)
    if m.gOff < GuideMinOff()
        m.gOff = GuideMinOff()
        if m.gRow >= 0 then m.gPi = GuideFindAt(GuideList(m.gRow), GuideAnchorIn())
        GuideRenderAll()
    else
        GuideRenderRuler()
        GuideRenderRows()
        GuideRenderDetails()
    end if
end sub

' ---------- navigation ----------

function GuideAnchorIn() as Integer
    a = m.gAnchor
    if a < m.gOff then a = m.gOff
    if a >= m.gOff + m.G.visSec then a = m.gOff + m.G.visSec - 1
    return a
end function

sub GuideCenterTop()
    m.gTop = m.gRow - 2
    GuideClampTop()
end sub

sub GuideClampTop()
    n = m.channels.Count()
    rows = m.G.rows
    maxTop = n - rows
    if maxTop < 0 then maxTop = 0
    if m.gRow >= 0
        if m.gRow < m.gTop then m.gTop = m.gRow
        if m.gRow >= m.gTop + rows then m.gTop = m.gRow - rows + 1
    end if
    if m.gTop > maxTop then m.gTop = maxTop
    if m.gTop < 0 then m.gTop = 0
end sub

' dr: rows to move (+ down), dc: programs to move (+ right)
sub GuideMove(dr as Integer, dc as Integer)
    n = m.channels.Count()
    if n = 0 then return
    oldRow = m.gRow
    oldPi = m.gPi
    oldTop = m.gTop
    oldOff = m.gOff
    oldChip = m.gChip

    if m.gRow < 0
        ' chip bar: ON DEMAND is the only chip
        m.gChip = 0
        if dr > 0
            m.gRow = m.gLastRow
            if m.gRow < 0 or m.gRow >= n then m.gRow = m.gTop
            m.gPi = GuideFindAt(GuideList(m.gRow), GuideAnchorIn())
            GuideClampTop()
        end if
    else if dc > 0
        list = GuideList(m.gRow)
        if m.gPi < list.Count() - 1
            m.gPi = m.gPi + 1
            p = list[m.gPi]
            if p.start >= m.gOff + m.G.visSec
                m.gOff = FloorHalfHour(p.start)
                GuideClampOff()
            end if
            m.gAnchor = p.start
            if m.gAnchor < m.gOff then m.gAnchor = m.gOff
        end if
    else if dc < 0
        list = GuideList(m.gRow)
        p = list[m.gPi]
        minOff = GuideMinOff()
        if p.start < m.gOff and m.gOff > minOff
            ' long show that started off-screen: page back half an hour, keep focus
            m.gOff = m.gOff - m.G.slotSec
            GuideClampOff()
            m.gAnchor = m.gOff
        else if m.gPi > 0 and list[m.gPi - 1].stop > minOff
            m.gPi = m.gPi - 1
            q = list[m.gPi]
            if q.stop <= m.gOff
                m.gOff = FloorHalfHour(q.start)
                GuideClampOff()
            end if
            m.gAnchor = q.start
            if m.gAnchor < m.gOff then m.gAnchor = m.gOff
        else
            ' nothing earlier: Left goes to the ON DEMAND chip
            m.gLastRow = m.gRow
            m.gRow = -1
            m.gChip = 0
        end if
    else if dr <> 0
        nr = m.gRow + dr
        if nr < 0
            if m.gRow = 0 or dr = -1
                m.gLastRow = m.gRow
                m.gRow = -1
                m.gChip = 0
            else
                nr = 0
            end if
        end if
        if nr > n - 1 then nr = n - 1
        if m.gRow >= 0 and nr <> m.gRow
            if Abs(dr) > 1
                ' page: move the window by a full page so the focus keeps its screen row
                m.gTop = m.gTop + (nr - m.gRow)
            end if
            m.gRow = nr
            m.gPi = GuideFindAt(GuideList(m.gRow), GuideAnchorIn())
            GuideClampTop()
        end if
    end if

    if m.gRow = oldRow and m.gPi = oldPi and m.gChip = oldChip and m.gTop = oldTop and m.gOff = oldOff then return
    if m.gRow >= 0 then m.gLastRow = m.gRow

    if m.gTop <> oldTop or m.gOff <> oldOff
        GuideRenderAll()
    else
        GuideStyleFocus(oldRow, oldPi, false)
        GuideStyleFocus(m.gRow, m.gPi, true)
        GuideRenderChips()
        GuideRenderDetails()
        GuideRenderHint()
    end if
end sub

' ---------- rendering ----------

sub GuideRenderAll()
    GuideClampOff()
    m.gClock.text = ClockText()
    GuideRenderRuler()
    GuideRenderRows()
    GuideRenderChips()
    GuideRenderDetails()
    GuideRenderHint()
    m.gRendered = true
end sub

sub GuideRenderRuler()
    g = m.G
    m.gClock.text = ClockText()
    m.gDay.text = GuideDayText(m.gOff)
    for s = 0 to g.slots - 1
        m.gSlotLbl[s].text = FormatClockAt(m.gOff + s * g.slotSec)
    end for
    m.gLeftMore.visible = m.gOff > GuideMinOff()
    m.gRightMore.visible = m.gOff < GuideMaxOff()
    nowOff = ServerNow() - m.gOff
    if nowOff >= 0 and nowOff < g.visSec
        x = GuideX(nowOff)
        m.gNowTick.translation = [x - 2, g.rulerY + g.rulerH - 5]
        m.gNowTick.visible = true
    else
        m.gNowTick.visible = false
    end if
    ' keep the slot labels clear of the "more" arrows
    if m.gLeftMore.visible then m.gSlotLbl[0].translation = [g.gridX + g.padX + 14, g.rulerY] else m.gSlotLbl[0].translation = [g.gridX + g.padX, g.rulerY]
end sub

function GuideDayText(unix as Integer) as String
    dt = CreateObject("roDateTime")
    dt.FromSeconds(unix)
    dt.ToLocalTime()
    nowDt = CreateObject("roDateTime")
    nowDt.FromSeconds(ServerNow())
    nowDt.ToLocalTime()
    if dt.GetDayOfMonth() = nowDt.GetDayOfMonth() and dt.GetMonth() = nowDt.GetMonth() then return "TODAY"
    return UCase(Left(dt.GetWeekday(), 3)) + " " + StrI(dt.GetMonth()).Trim() + "/" + StrI(dt.GetDayOfMonth()).Trim()
end function

sub GuideRenderRows()
    g = m.G
    c = m.gC
    n = m.channels.Count()
    nowT = ServerNow()
    winEnd = m.gOff + g.visSec
    cellH = g.rowH - g.gap
    for i = 0 to g.rows - 1
        rn = m.gRowN[i]
        r = m.gTop + i
        y = g.rowsY + i * g.rowH
        used = 0
        if r < n
            ch = m.channels[r]
            rowFocus = (r = m.gRow)
            rn.chBg.visible = true
            if rowFocus then rn.chBg.color = c.chFocus else rn.chBg.color = c.chBg
            rn.chBar.visible = (r = m.curIdx)
            rn.num.visible = true
            rn.name.visible = true
            rn.num.text = StrI(ToInt(ch.number)).Trim()
            rn.name.text = UCase(ToStr(ch.name))
            list = GuideList(r)
            for pIdx = 0 to list.Count() - 1
                p = list[pIdx]
                if p.stop > m.gOff and p.start < winEnd and used < g.maxCells
                    vs = p.start
                    if vs < m.gOff then vs = m.gOff
                    ve = p.stop
                    if ve > winEnd then ve = winEnd
                    x = GuideX(vs - m.gOff)
                    xe = GuideX(ve - m.gOff)
                    w = xe - x - g.gap
                    if ve = winEnd then w = xe - x
                    if w >= g.minCellW
                        cell = rn.cells[used]
                        used = used + 1
                        cell.pi = pIdx
                        if p.filler
                            cell.kind = "gap"
                        else if p.start <= nowT and nowT < p.stop
                            cell.kind = "now"
                        else
                            cell.kind = "later"
                        end if
                        cell.bg.translation = [x, y]
                        cell.bg.width = w
                        cell.bg.height = cellH
                        cell.bg.visible = true
                        tw = w - 2 * g.padX
                        showText = (w >= g.minTextW)
                        showSub = (w >= g.minSubW)
                        cell.t.visible = showText
                        cell.s.visible = showSub
                        if showText
                            cell.t.translation = [x + g.padX, y + 8]
                            cell.t.width = tw
                            cell.s.translation = [x + g.padX, y + 44]
                            cell.s.width = tw
                            title = p.title
                            if p.start < m.gOff and w >= g.minArrowW then title = Chr(8249) + " " + title
                            cell.t.text = title
                            cell.s.text = GuideCellSub(p, nowT)
                        end if
                        GuideStyleCell(cell, rowFocus and pIdx = m.gPi)
                    end if
                end if
                if p.start >= winEnd then exit for
            end for
        else
            rn.chBg.visible = false
            rn.chBar.visible = false
            rn.num.visible = false
            rn.name.visible = false
        end if
        for k = used to rn.used - 1
            cell = rn.cells[k]
            cell.bg.visible = false
            cell.t.visible = false
            cell.s.visible = false
            cell.pi = -1
        end for
        rn.used = used
    end for
end sub

function GuideCellSub(p as Object, nowT as Integer) as String
    if p.filler then return ""
    if p.start <= nowT and nowT < p.stop
        return "ON NOW  " + Chr(183) + "  " + RemainingText(p.stop - nowT)
    end if
    return FormatClockAt(p.start) + "  " + Chr(183) + "  " + StrI(Int((p.stop - p.start + 30) / 60)).Trim() + " MIN"
end function

sub GuideStyleCell(cell as Object, focused as Boolean)
    c = m.gC
    if focused
        cell.bg.color = c.focus
        cell.t.color = c.focusText
        cell.s.color = c.focusText
        return
    end if
    if cell.kind = "gap"
        cell.bg.color = c.cellGap
        cell.t.color = c.faint
        cell.s.color = c.faint
    else if cell.kind = "now"
        cell.bg.color = c.cellNow
        cell.t.color = c.white
        cell.s.color = c.yellow
    else
        cell.bg.color = c.cellLater
        cell.t.color = c.soft
        cell.s.color = c.dim
    end if
end sub

sub GuideStyleFocus(r as Integer, pIdx as Integer, focused as Boolean)
    if r < 0 then return
    vr = r - m.gTop
    if vr < 0 or vr >= m.G.rows then return
    rn = m.gRowN[vr]
    if focused then rn.chBg.color = m.gC.chFocus else rn.chBg.color = m.gC.chBg
    for k = 0 to rn.used - 1
        if rn.cells[k].pi = pIdx then GuideStyleCell(rn.cells[k], focused)
    end for
end sub

sub GuideRenderChips()
    c = m.gC
    odSel = (m.gRow < 0)
    if odSel
        m.gOdBg.color = c.focus
        m.gOdLbl.color = c.focusText
    else
        m.gOdBg.color = c.cellNow
        m.gOdLbl.color = c.yellow
    end if
end sub

sub GuideRenderHint()
    sep = "      "
    if m.gRow < 0
        m.gHint.text = "OK  OPEN ON DEMAND" + sep + "DOWN  BACK TO GUIDE" + sep + "BACK  CLOSE"
    else
        m.gHint.text = "OK  WATCH" + sep + "*  ON DEMAND" + sep + "BACK  CLOSE"
    end if
end sub

sub GuideRenderDetails()
    sep = "  " + Chr(183) + "  "
    if m.gRow < 0
        m.gTitle.text = "ON DEMAND"
        m.gMeta.text = "Pick any tape and watch it from the start"
        m.gChan.text = "Resumes where you left off"
        m.gSyn.text = ""
        return
    end if
    if m.gRow >= m.channels.Count() then return
    ch = m.channels[m.gRow]
    list = GuideList(m.gRow)
    if m.gPi >= list.Count() then m.gPi = list.Count() - 1
    p = list[m.gPi]
    chText = "CH " + StrI(ToInt(ch.number)).Trim() + sep + UCase(ToStr(ch.name))
    if m.gRow = m.curIdx then chText = chText + sep + "WATCHING"
    m.gChan.text = chText
    if p.filler
        m.gTitle.text = ToStr(ch.name)
        m.gMeta.text = "No listing for this time"
        m.gSyn.text = "Press OK to watch this channel."
        return
    end if
    nowT = ServerNow()
    timeText = FormatClockAt(p.start) + " " + Chr(8211) + " " + FormatClockAt(p.stop)
    mins = StrI(Int((p.stop - p.start + 30) / 60)).Trim() + " MIN"
    if p.start <= nowT and nowT < p.stop
        m.gMeta.text = JoinParts(["ON NOW", timeText, RemainingText(p.stop - nowT)], sep)
    else
        m.gMeta.text = JoinParts([GuideDayText(p.start), timeText, mins], sep)
    end if
    m.gTitle.text = p.title
    m.gSyn.text = p.episode
end sub
