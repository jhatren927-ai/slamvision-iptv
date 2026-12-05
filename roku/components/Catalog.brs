' On Demand: 120 shelves from the JSON library, loaded lazily.
'
' The index arrives first (OdTask, off the render thread) and becomes the
' RowList content: one row per shelf, each holding a single "LOADING..." card.
' When a row comes near the focus, OdTask fetches that shelf and sends its
' first 200 cards; more pages load as you scroll right. Only m.od.maxRows
' shelves stay filled; rows far from the focus go back to the loading card.

sub CatalogInit()
    m.rowList = m.top.FindNode("rowList")
    m.rowList.ObserveField("rowItemFocused", "onCatFocus")
    m.rowList.ObserveField("rowItemSelected", "onCatSelect")
    m.od = {
        ready: false, error: "", requested: false,
        sections: [], rowOf: {}, tab: 0, tabFocus: false,
        filled: [], maxRows: 8, pageSize: 200, moreAt: 40,
        findFromStart: false
    }
    m.odTask = CreateObject("roSGNode", "OdTask")
    m.odTask.ObserveField("page", "onOdPage")
    m.odTask.control = "RUN"
    ' Load shelves once the focus settles, so a fast scroll past 30 rows
    ' doesn't download 30 shelves.
    m.odSettle = m.top.FindNode("odSettle")
    m.odSettle.ObserveField("fire", "onOdSettle")

    ' section tabs (fixed pool of slots; the feed has 4 sections today)
    tabs = m.top.FindNode("cTabs")
    m.odTabs = []
    fTab = MakeFont("Oswald-Bold.ttf", 26)
    for i = 0 to 5
        bg = tabs.CreateChild("Rectangle")
        bg.translation = [i * 284, 0]
        bg.width = 272
        bg.height = 48
        bg.visible = false
        bar = tabs.CreateChild("Rectangle")
        bar.translation = [i * 284, 44]
        bar.width = 272
        bar.height = 4
        bar.color = "0xFACC15FF"
        bar.visible = false
        lbl = tabs.CreateChild("Label")
        lbl.translation = [i * 284, 0]
        lbl.width = 272
        lbl.height = 48
        lbl.horizAlign = "center"
        lbl.vertAlign = "center"
        lbl.font = fTab
        lbl.visible = false
        m.odTabs.Push({ bg: bg, bar: bar, lbl: lbl })
    end for
end sub

sub OdRequestIndex()
    if m.od.requested then return
    m.od.requested = true
    m.od.error = ""
    m.odTask.request = { kind: "index" }
end sub

sub OpenCatalog()
    m.ui = "catalog"
    m.top.FindNode("flipTimer").control = "stop"
    m.top.FindNode("tuneTimer").control = "stop"
    m.top.FindNode("endTimer").control = "stop"
    m.pendingIdx = -1
    m.playMode = "none"
    m.video.control = "stop"
    m.banner.visible = false
    m.loading.visible = false
    ShowStatic(false, "")
    m.guide.visible = false
    SetVideoRect(false)
    m.catalog.visible = true
    m.od.tabFocus = false
    if m.od.ready
        m.top.FindNode("cLoading").visible = false
        m.rowList.SetFocus(true)
        f = m.rowList.rowItemFocused
        r = 0
        if IsArr(f) and f.Count() > 0 and f[0] >= 0 then r = f[0]
        OdEnsureNear(r)
    else
        OdShowLoading()
        m.top.SetFocus(true)
        OdRequestIndex()
    end if
    UpdateCatDetails()
    OdRenderTabs()
    SignalLaunched()
end sub

sub OdShowLoading()
    lbl = m.top.FindNode("cLoading")
    if m.od.error <> "" then lbl.text = m.od.error else lbl.text = "LOADING THE TAPE LIBRARY" + Chr(8230)
    lbl.visible = true
end sub

sub CloseCatalog()
    m.catalog.visible = false
    m.ui = "tv"
    m.top.SetFocus(true)
    if m.started
        TuneIdx(m.curIdx)
    else
        LoadAll()
    end if
end sub

' Keys the RowList didn't use (Up on the top row, *, Back, Play, OK while loading).
function CatalogKey(k as String) as Boolean
    if k = "back"
        CloseCatalog()
        return true
    end if
    if not m.od.ready
        if k = "ok" and not m.od.requested
            m.od.error = ""
            OdShowLoading()
            OdRequestIndex()
        end if
        return true
    end if
    if m.od.tabFocus
        n = OdTabCount()
        if k = "left" and m.od.tab > 0
            OdJumpToSection(m.od.tab - 1)
        else if k = "right" and m.od.tab < n - 1
            OdJumpToSection(m.od.tab + 1)
        else if k = "ok" and OdTabSection(m.od.tab) = -1
            OpenSearchScreen()  ' the SEARCH... tab
        else if k = "ok" and OdTabSection(m.od.tab) = -2
            ShowSavedScreen()   ' the WATCH LATER tab
        else if k = "down" or k = "ok" or k = "options"
            m.od.tabFocus = false
            if OdTabSection(m.od.tab) < 0 then m.od.tab = 0
            m.rowList.SetFocus(true)
            OdRenderTabs()
            UpdateCatDetails()
        end if
        return true
    end if
    if k = "up" or k = "options"
        m.od.tabFocus = true
        m.top.SetFocus(true)
        OdRenderTabs()
        UpdateCatDetails()
        return true
    end if
    if k = "play"
        item = CatFocusedItem()
        if item <> invalid and Left(item.id, 2) <> "__" then PlayVodNode(item, true)
        return true
    end if
    return false
end function

'' Tabs = the feed's sections with SEARCH... as the 2nd entry and WATCH LATER as the 3rd.
function OdTabCount() as Integer
    n = m.od.sections.Count()
    if n = 0 then return 0
    return n + 2
end function

' Tab -> section index, or -1 for the SEARCH... tab, -2 for WATCH LATER.
function OdTabSection(i as Integer) as Integer
    if i = 1 then return -1
    if i = 2 then return -2
    if i = 0 then return 0
    return i - 2
end function

function OdSectionTab(si as Integer) as Integer
    if si = 0 then return 0
    return si + 2
end function

function OdTabTitle(i as Integer) as String
    si = OdTabSection(i)
    if si = -1 then return "SEARCH" + Chr(8230)
    if si = -2 then return "WATCH LATER"
    return UCase(m.od.sections[si].title)
end function

sub OdJumpToSection(i as Integer)
    if i < 0 or i >= OdTabCount() then return
    m.od.tab = i
    si = OdTabSection(i)
    if si < 0
        OdRenderTabs()
        UpdateCatDetails()
        return
    end if
    r = m.od.sections[si].firstRow
    m.rowList.jumpToRowItem = [r, 0]
    OdEnsureNear(r)
    OdRenderTabs()
    UpdateCatDetails()
end sub

sub OdRenderTabs()
    n = OdTabCount()
    for i = 0 to m.odTabs.Count() - 1
        t = m.odTabs[i]
        on = (i < n)
        t.bg.visible = on
        t.lbl.visible = on
        t.bar.visible = false
        if on
            t.lbl.text = OdTabTitle(i)
            active = (i = m.od.tab)
            if active and m.od.tabFocus
                t.bg.color = "0xFACC15FF"
                t.lbl.color = "0x0A0E18FF"
            else if active
                t.bg.color = "0x1A2744FF"
                t.lbl.color = "0xFACC15FF"
                t.bar.visible = true
            else
                t.bg.color = "0x121A2EFF"
                t.lbl.color = "0x9FB3D9FF"
            end if
        end if
    end for
end sub

' ---------- data from OdTask ----------

sub onOdPage(event as Object)
    try
        page = event.GetData()
        if page = invalid then return
        kind = page.reqKind
        if kind = "index"
            OdOnIndex(page)
        else if kind = "shelf"
            OdOnShelf(page)
        else if kind = "find"
            OdOnFind(page)
        end if
    catch e
        DLog("ondemand page error: " + FormatErr(e))
    end try
end sub

sub OdOnIndex(page as Object)
    m.od.requested = false
    if not page.ok
        m.od.error = "Couldn't load On Demand (" + page.error + "). Press OK to try again, or Back for live TV."
        DLog("ondemand index failed: " + page.error)
        if m.ui = "catalog" then OdShowLoading()
        return
    end if
    m.od.sections = page.sections
    m.od.rowOf = {}
    for r = 0 to page.GetChildCount() - 1
        m.od.rowOf[page.GetChild(r).shelfId] = r
    end for
    m.od.filled = []
    m.od.tab = 0
    m.rowList.content = page
    m.od.ready = true
    m.od.error = ""
    DLog("ondemand index: " + StrI(page.GetChildCount()).Trim() + " shelves, " + StrI(page.total).Trim() + " tapes")
    if m.ui = "catalog"
        m.top.FindNode("cLoading").visible = false
        if not m.od.tabFocus then m.rowList.SetFocus(true)
        OdEnsureNear(0)
        OdRenderTabs()
        UpdateCatDetails()
    end if
end sub

function OdRow(shelfId as String) as Dynamic
    r = m.od.rowOf[shelfId]
    if r = invalid or m.rowList.content = invalid then return invalid
    return m.rowList.content.GetChild(r)
end function

sub OdOnShelf(page as Object)
    row = OdRow(page.shelfId)
    if row = invalid then return
    if row.state = "idle" then return          ' evicted while it was loading
    if page.offset <> row.loaded then return   ' duplicate or stale page
    if not page.ok
        DLog("shelf " + page.shelfId + " failed: " + page.error)
        if row.loaded = 0
            row.RemoveChildrenIndex(row.GetChildCount(), 0)
            c = row.CreateChild("ContentNode")
            c.id = "__error"
            c.title = "COULDN'T LOAD THIS SHELF"
            c.ShortDescriptionLine1 = "PRESS OK TO TRY AGAIN"
            row.state = "error"
        else
            row.state = "partial"
        end if
        return
    end if
    ' drop the loading card(s), then add the new page of cards
    n = row.GetChildCount()
    if n > 0
        lastKid = row.GetChild(n - 1)
        if Left(lastKid.id, 2) = "__" then row.RemoveChildIndex(n - 1)
    end if
    kids = page.GetChildren(-1, 0)
    row.AppendChildren(kids)
    row.loaded = row.loaded + kids.Count()
    row.count = page.total
    if row.loaded < page.total
        c = row.CreateChild("ContentNode")
        c.id = "__more"
        c.title = "LOADING MORE" + Chr(8230)
        c.ShortDescriptionLine1 = ""
        row.state = "partial"
    else
        row.state = "full"
    end if
    UpdateCatDetails()
end sub

sub OdOnFind(page as Object)
    if page.ok and page.GetChildCount() > 0
        PlayVodNode(page.GetChild(0), m.od.findFromStart)
        return
    end if
    if m.vodFromDeepLink
        m.vodFromDeepLink = false
        CloseOverlaysForTv()
        TuneIdx(m.curIdx)
    end if
    ' After the retune, so tuning doesn't hide it.
    ShowMessage("NOT AVAILABLE", "That title isn't in the On Demand library.", 4)
end sub

' Fill the rows around r (one above, two below) and empty rows far away.
sub OdEnsureNear(r as Integer)
    root = m.rowList.content
    if root = invalid then return
    n = root.GetChildCount()
    for each rr in [r, r + 1, r + 2, r - 1]
        if rr >= 0 and rr < n
            row = root.GetChild(rr)
            if row.state = "idle"
                row.state = "loading"
                row.loaded = 0
                m.odTask.request = { kind: "shelf", id: row.shelfId, offset: 0, limit: m.od.pageSize }
            end if
            OdMarkFilled(rr)
        end if
    end for
    ' evict the farthest rows beyond the budget
    while m.od.filled.Count() > m.od.maxRows
        far = -1
        farDist = -1
        for i = 0 to m.od.filled.Count() - 1
            d = Abs(m.od.filled[i] - r)
            if d > farDist
                farDist = d
                far = i
            end if
        end for
        if farDist <= 2 then exit while
        OdEvict(m.od.filled[far])
        m.od.filled.Delete(far)
    end while
end sub

' Low memory (from the main thread's roAppMemoryMonitor): keep fewer shelves
' and empty the farthest ones now, without starting any new loads.
sub OdLowMemory()
    if m.od.maxRows > 4 then m.od.maxRows = 4
    r = 0
    f = m.rowList.rowItemFocused
    if IsArr(f) and f.Count() >= 1 then r = ToInt(f[0])
    while m.od.filled.Count() > m.od.maxRows
        far = -1
        farDist = -1
        for i = 0 to m.od.filled.Count() - 1
            d = Abs(m.od.filled[i] - r)
            if d > farDist
                farDist = d
                far = i
            end if
        end for
        if far < 0 or farDist <= 1 then exit while
        OdEvict(m.od.filled[far])
        m.od.filled.Delete(far)
    end while
end sub

sub OdMarkFilled(r as Integer)
    for each x in m.od.filled
        if x = r then return
    end for
    m.od.filled.Push(r)
end sub

sub OdEvict(r as Integer)
    DLog("ondemand evict row " + StrI(r).Trim())
    row = m.rowList.content.GetChild(r)
    if row = invalid then return
    row.RemoveChildrenIndex(row.GetChildCount(), 0)
    c = row.CreateChild("ContentNode")
    c.id = "__loading"
    c.title = "LOADING" + Chr(8230)
    c.ShortDescriptionLine1 = ""
    row.loaded = 0
    row.state = "idle"
end sub

' ---------- focus / details ----------

function CatFocusedItem() as Dynamic
    root = m.rowList.content
    f = m.rowList.rowItemFocused
    if root = invalid or f = invalid or not IsArr(f) or f.Count() < 2 then return invalid
    row = root.GetChild(f[0])
    if row = invalid then return invalid
    return row.GetChild(f[1])
end function

sub onCatFocus()
    f = m.rowList.rowItemFocused
    root = m.rowList.content
    if root = invalid or not IsArr(f) or f.Count() < 2 or f[0] < 0 then return
    r = f[0]
    m.odSettle.control = "stop"
    m.odSettle.control = "start"
    row = root.GetChild(r)
    if row <> invalid
        if row.state = "partial" and f[1] >= row.loaded - m.od.moreAt
            row.state = "loadingMore"
            m.odTask.request = { kind: "shelf", id: row.shelfId, offset: row.loaded, limit: m.od.pageSize }
        end if
        for i = 0 to m.od.sections.Count() - 1
            if m.od.sections[i].title = row.section and m.od.tab <> OdSectionTab(i)
                m.od.tab = OdSectionTab(i)
                OdRenderTabs()
            end if
        end for
    end if
    UpdateCatDetails()
end sub

sub onOdSettle()
    if m.ui <> "catalog" then return
    f = m.rowList.rowItemFocused
    if IsArr(f) and f.Count() > 0 and f[0] >= 0 then OdEnsureNear(f[0])
end sub

sub UpdateCatDetails()
    sep = "  " + Chr(183) + "  "
    tTitle = m.top.FindNode("cTitle")
    tMeta = m.top.FindNode("cMeta")
    tDir = m.top.FindNode("cDir")
    if not m.od.ready
        tTitle.text = "ON DEMAND"
        tMeta.text = ""
        tDir.text = ""
        return
    end if
    if m.od.tabFocus and OdTabSection(m.od.tab) = -1
        tTitle.text = "SEARCH ARCHIVE.ORG"
        tMeta.text = "ANY WRESTLER, PROMOTION OR SHOW ON ARCHIVE.ORG"
        tDir.text = "OK  TYPE, SAY IT OR PICK A STARTER SEARCH" + sep + "LEFT / RIGHT  SECTIONS"
        return
    end if
    if m.od.tabFocus and OdTabSection(m.od.tab) = -2
        tTitle.text = "WATCH LATER"
        tMeta.text = StrI(WlAll().Count()).Trim() + " ARCHIVE.ORG TITLES SAVED ON THIS ROKU"
        tDir.text = "OK  OPEN THEM" + sep + "LEFT / RIGHT  SECTIONS"
        return
    end if
    if m.od.tabFocus and OdTabSection(m.od.tab) < m.od.sections.Count()
        s = m.od.sections[OdTabSection(m.od.tab)]
        tTitle.text = UCase(s.title)
        tMeta.text = StrI(s.rows).Trim() + " SHELVES"
        tDir.text = "LEFT / RIGHT  PICK A SECTION" + sep + "DOWN  BROWSE IT"
        return
    end if
    f = m.rowList.rowItemFocused
    root = m.rowList.content
    if root = invalid or not IsArr(f) or f.Count() < 2 or f[0] < 0 then return
    row = root.GetChild(f[0])
    item = CatFocusedItem()
    if row = invalid or item = invalid then return
    if Left(item.id, 2) = "__"
        tTitle.text = row.shelfTitle
        if item.id = "__error"
            tMeta.text = "Couldn't load this shelf"
            tDir.text = "PRESS OK TO TRY AGAIN"
        else
            tMeta.text = StrI(row.count).Trim() + " TAPES"
            tDir.text = "LOADING" + Chr(8230)
        end if
        return
    end if
    tTitle.text = item.title
    tMeta.text = JoinParts([UCase(row.shelfTitle), item.ShortDescriptionLine2], sep)
    counter = "TAPE " + StrI(f[1] + 1).Trim() + " OF " + StrI(row.count).Trim()
    bm = BmGet(item.id)
    if bm > 30
        tDir.text = counter + sep + "OK RESUMES AT " + FormatTime(bm) + sep + "PLAY STARTS OVER"
    else
        tDir.text = counter + sep + "OK PLAYS FROM THE START"
    end if
end sub

sub onVideoPosition()
    if m.playMode <> "vod" then return
    posSec = Int(m.video.position)
    if Abs(posSec - m.lastBmSave) >= 30 then SaveVodBookmark(false)
end sub

sub SaveVodBookmark(finished as Boolean)
    if m.playMode <> "vod" or m.vodId = invalid or m.vodId = "" then return
    posSec = Int(m.video.position)
    dur = Int(m.video.duration)
    if finished or (dur > 0 and posSec >= dur - 60)
        BmSet(m.vodId, 0)
    else if posSec > 30
        BmSet(m.vodId, posSec)
    end if
    m.lastBmSave = posSec
end sub

sub onCatSelect()
    item = CatFocusedItem()
    if item = invalid then return
    if item.id = "__error"
        f = m.rowList.rowItemFocused
        row = m.rowList.content.GetChild(f[0])
        row.state = "idle"
        OdEnsureNear(f[0])
        return
    end if
    if Left(item.id, 2) = "__" then return
    DLog("vod select " + item.title)
    PlayVodNode(item, false)
end sub

' Deep link: play a tape by id. Look in the loaded shelves first, then ask
' OdTask to find it in the shelf its id points to.
sub PlayVodById(rawId as String, fromStart as Boolean)
    ' Tape ids are "shelf|identifier". Deep links may also use the URL-safe
    ' "shelf~identifier" (archive.org identifiers never contain "~").
    id = rawId.Replace("~", "|")
    root = m.rowList.content
    if root <> invalid
        for r = 0 to root.GetChildCount() - 1
            row = root.GetChild(r)
            if row.loaded > 0
                for i = 0 to row.GetChildCount() - 1
                    item = row.GetChild(i)
                    if item.id = id
                        PlayVodNode(item, fromStart)
                        return
                    end if
                end for
            end if
        end for
    end if
    m.od.findFromStart = fromStart
    m.odTask.request = { kind: "find", id: id }
end sub

sub PlayVodNode(item as Object, fromStart as Boolean)
    url = ToStr(item.url)
    if url = ""
        ShowMessage("NOT AVAILABLE", "This title doesn't have a playable copy right now.", 4)
        return
    end if
    m.top.FindNode("flipTimer").control = "stop"
    m.top.FindNode("tuneTimer").control = "stop"
    m.top.FindNode("endTimer").control = "stop"
    m.pendingIdx = -1
    m.playMode = "vod"
    m.ui = "vod"
    m.catalog.visible = false
    m.guide.visible = false
    m.banner.visible = false
    m.loading.visible = false
    HideMessageIfNotFatal()
    ShowStatic(false, "")
    SetVideoRect(false)

    c = CreateObject("roSGNode", "ContentNode")
    c.url = url
    c.streamFormat = StreamFormatFor(url)
    c.title = item.title
    c.description = item.description
    c.HDPosterUrl = item.HDPosterUrl
    resumeAt = 0
    if not fromStart then resumeAt = BmGet(item.id)
    dur = ToInt(item.length)
    if resumeAt > 30 and (dur = 0 or resumeAt < dur - 60)
        c.PlayStart = resumeAt
    else
        resumeAt = 0
    end if
    m.vodId = item.id
    m.lastBmSave = resumeAt
    DLog("PLAY vod '" + item.title + "' " + url)
    m.video.content = c
    m.video.enableUI = true
    m.video.control = "play"
    m.video.SetFocus(true)
    SignalLaunched()
end sub

sub CloseVod()
    SaveVodBookmark(false)
    m.playMode = "none"
    m.video.control = "stop"
    m.video.enableUI = false
    if m.vodFromDeepLink or not m.od.ready
        m.vodFromDeepLink = false
        m.ui = "tv"
        m.top.SetFocus(true)
        TuneIdx(m.curIdx)
    else
        m.ui = "catalog"
        m.catalog.visible = true
        m.rowList.SetFocus(true)
        UpdateCatDetails()
    end if
end sub
