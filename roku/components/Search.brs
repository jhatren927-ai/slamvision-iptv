' Search Archive.org & Watch (On Demand › SEARCH... and WATCH LATER). Watch only: nothing here adds or changes a channel.
'
' ui "search"   starter searches + results grid   OK open · UP starter searches · * new search · Back On Demand
'               (m.s.saved = the same grid showing this Roku's Watch later list)
' ui "sdetails" one title     PLAY · + WATCH LATER · seasons, then episodes on the right · Back results
' ui "svod"     playing       Back details (video_url first, video_url_hq once on error)

sub SearchInit()
    m.s = { q: "", page: 1, more: false, loading: false, task: invalid, item: invalid, seasons: [], menu: [], curSeason: 0,
            hq: "", triedHq: false, title: "", kb: invalid, saved: false, side: invalid, upd: invalid,
            shortcuts: ["WCW Nitro", "1985 wrestling", "Hulk Hogan", "Memphis wrestling", "ECW"] }
    m.sGroup = m.top.FindNode("search")
    m.sGrid = m.top.FindNode("sGrid")
    m.sChips = m.top.FindNode("sChips")
    m.sTitle = m.top.FindNode("sTitle")
    m.sStatus = m.top.FindNode("sStatus")
    m.dGroup = m.top.FindNode("sDetails")
    m.dPoster = m.top.FindNode("dPoster")
    m.dTitle = m.top.FindNode("dTitle")
    m.dMeta = m.top.FindNode("dMeta")
    m.dSyn = m.top.FindNode("dSyn")
    m.dCant = m.top.FindNode("dCant")
    m.dSeasons = m.top.FindNode("dSeasons")
    m.dEps = m.top.FindNode("dEps")
    m.dHint = m.top.FindNode("dHint")
    m.sGrid.ObserveField("itemSelected", "onSearchSelect")
    m.sGrid.ObserveField("itemFocused", "onSearchFocus")
    m.sChips.ObserveField("itemSelected", "onChipSelect")
    m.dSeasons.ObserveField("itemFocused", "onMenuFocus")
    m.dSeasons.ObserveField("itemSelected", "onMenuSelect")
    m.dEps.ObserveField("itemSelected", "onEpisodeSelect")
    ob = "Oswald-Bold.ttf"
    orr = "Oswald-Regular.ttf"
    for each id in ["sLogo", "sTitle", "dTitle"]
        SetFont(id, ob, 44)
    end for
    SetFont("sSub", orr, 26)
    SetFont("sHint", orr, 24)
    SetFont("dHint", orr, 24)
    SetFont("sStatus", ob, 32)
    SetFont("dMeta", orr, 30)
    SetFont("dSyn", orr, 28)
    SetFont("dCant", ob, 34)
    m.dSeasons.font = MakeFont(ob, 30)
    m.dSeasons.focusedFont = MakeFont(ob, 30)
    m.dEps.font = MakeFont(orr, 28)
    m.dEps.focusedFont = MakeFont(ob, 28)
    RenderChips()
    ' the site's starter searches, and (a little after launch) the "new version" check
    SideRequest({ kind: "shortcuts" })
    m.s.updTimer = CreateObject("roSGNode", "Timer")
    m.s.updTimer.duration = 12
    m.s.updTimer.repeat = false
    m.s.updTimer.ObserveField("fire", "onUpdateTimer")
    m.top.AppendChild(m.s.updTimer)
    m.s.updTimer.control = "start"
end sub

' ---------- starter searches ----------

sub RenderChips()
    root = CreateObject("roSGNode", "ContentNode")
    first = root.CreateChild("ContentNode")
    first.title = "TYPE OR SAY IT"
    for each s in m.s.shortcuts
        c = root.CreateChild("ContentNode")
        c.title = s
        c.AddFields({ current: (not m.s.saved and LCase(s) = LCase(m.s.q)) })
    end for
    m.sChips.content = root
end sub

sub onChipSelect()
    i = m.sChips.itemSelected
    if i <= 0
        OpenSearchKeyboard()
    else if i - 1 < m.s.shortcuts.Count()
        RunSearch(m.s.shortcuts[i - 1])
    end if
end sub

' Small requests that don't touch the results (shortcuts, version).
sub SideRequest(req as Object)
    t = CreateObject("roSGNode", "SearchTask")
    t.request = req
    t.ObserveField("response", "onSideResponse")
    if req.kind = "version" then m.s.upd = t else m.s.side = t
    t.control = "RUN"
end sub

sub onSideResponse(event as Object)
    res = event.GetData()
    if not IsAA(res) or not IsTrue(res.ok) then return
    if res.kind = "shortcuts"
        list = res.data.shortcuts
        if IsArr(list) and list.Count() > 0
            out = []
            for each s in list
                if ToStr(s).Trim() <> "" and out.Count() < 5 then out.Push(ToStr(s).Trim())
            end for
            if out.Count() > 0
                m.s.shortcuts = out
                RenderChips()
            end if
        end if
    else if res.kind = "version"
        CheckVersion(res.data)
    end if
end sub

' ---------- "new version available" ----------

sub onUpdateTimer()
    SideRequest({ kind: "version" })
end sub

' manifest 1.6.0 -> 10600
function AppVersionCode() as Integer
    parts = CreateObject("roAppInfo").GetVersion().Split(".")
    code = 0
    mult = [10000, 100, 1]
    for i = 0 to 2
        if i < parts.Count() then code = code + Int(Val(parts[i])) * mult[i]
    end for
    return code
end function

sub CheckVersion(data as Object)
    r = data.roku
    if not IsAA(r) then return
    newCode = ToInt(r.versionCode)
    if newCode <= AppVersionCode() then return
    sec = CreateObject("roRegistrySection", "SlamVision")
    if sec.Exists("skipUpdate") and Int(Val(sec.Read("skipUpdate"))) = newCode then return
    if m.top.dialog <> invalid then return
    title = "SlamVision " + ToStr(r.versionName) + " for Roku is out"
    lines = []
    if ToStr(r.message) <> "" then lines.Push(ToStr(r.message))
    lines.Push("Install the new zip from your Roku's Developer page: " + ToStr(r.url))
    dlg = CreateObject("roSGNode", "StandardMessageDialog")
    if dlg <> invalid
        dlg.message = lines
    else
        dlg = CreateObject("roSGNode", "Dialog")  ' older Roku OS
        dlg.message = lines.Join(Chr(10) + Chr(10))
    end if
    dlg.title = title
    dlg.buttons = ["OK", "Don't remind me"]
    dlg.ObserveField("buttonSelected", "onUpdateDialog")
    m.s.updDlg = dlg
    m.s.updCode = newCode
    m.top.dialog = dlg
end sub

sub onUpdateDialog()
    dlg = m.s.updDlg
    if dlg = invalid then return
    if dlg.buttonSelected = 1
        sec = CreateObject("roRegistrySection", "SlamVision")
        sec.Write("skipUpdate", StrI(m.s.updCode).Trim())
        sec.Flush()
    end if
    dlg.close = true
    m.s.updDlg = invalid
end sub

' ---------- Watch later (saved on this Roku, newest first, max 50) ----------

function WlAll() as Object
    if m.wl <> invalid then return m.wl
    m.wl = []
    sec = CreateObject("roRegistrySection", "SlamVision")
    if sec.Exists("archiveLater")
        data = ParseJson(sec.Read("archiveLater"))
        if IsArr(data) then m.wl = data
    end if
    return m.wl
end function

function WlHas(id as String) as Boolean
    for each h in WlAll()
        if ToStr(h.archive_id) = id then return true
    end for
    return false
end function

' Saves or removes it; true = it's saved now.
function WlToggle(item as Object) as Boolean
    id = ToStr(item.archive_id)
    all = WlAll()
    out = []
    found = false
    for each h in all
        if ToStr(h.archive_id) = id then found = true else out.Push(h)
    end for
    if not found
        keep = { archive_id: id, title: ToStr(item.title), year: item.year, poster: ToStr(item.poster),
                 duration_sec: item.duration_sec, episode_count: ToInt(item.episode_count), playable: IsTrue(item.playable),
                 airs_on: item.airs_on }
        out.Unshift(keep)
        while out.Count() > 50
            out.Pop()
        end while
    end if
    m.wl = out
    sec = CreateObject("roRegistrySection", "SlamVision")
    sec.Write("archiveLater", FormatJson(out))
    sec.Flush()
    return not found
end function

' ---------- keyboard ----------

sub OpenSearchKeyboard()
    kb = CreateObject("roSGNode", "StandardKeyboardDialog")
    if kb = invalid then kb = CreateObject("roSGNode", "KeyboardDialog")  ' older Roku OS
    kb.title = "Search Archive.org"
    kb.buttons = ["Search", "Cancel"]
    kb.text = m.s.q
    kb.ObserveField("buttonSelected", "onSearchKeyboard")
    m.s.kb = kb
    m.top.dialog = kb
end sub

sub onSearchKeyboard()
    kb = m.s.kb
    if kb = invalid then return
    pick = kb.buttonSelected
    text = ToStr(kb.text).Trim()
    kb.close = true
    m.s.kb = invalid
    if pick = 0 and text <> "" then RunSearch(text)
end sub

' From On Demand's SEARCH... tab (or the BACK menu): the search screen with its starter searches, keyboard on top.
sub OpenSearchScreen()
    if m.s.saved
        m.s.saved = false
        m.sGrid.content = CreateObject("roSGNode", "ContentNode")
        m.s.q = ""
        m.sTitle.text = "SEARCH ALL OF ARCHIVE.ORG"
        m.sStatus.text = "PRESS OK ON TYPE OR SAY IT, OR PICK A STARTER SEARCH"
        m.sStatus.visible = true
    else if m.sGrid.content = invalid or m.sGrid.content.GetChildCount() = 0
        m.sTitle.text = "SEARCH ALL OF ARCHIVE.ORG"
        m.sStatus.text = "PRESS OK ON TYPE OR SAY IT, OR PICK A STARTER SEARCH"
        m.sStatus.visible = true
    end if
    RenderChips()
    ShowSearchScreen()
    OpenSearchKeyboard()
end sub

' ---------- results ----------

sub RunSearch(q as String)
    m.s.saved = false
    m.s.q = q
    m.s.page = 1
    m.s.more = false
    m.sGrid.content = CreateObject("roSGNode", "ContentNode")
    m.sTitle.text = "RESULTS FOR " + Chr(34) + UCase(q) + Chr(34)
    m.sStatus.text = "SEARCHING ARCHIVE.ORG" + Chr(8230)
    m.sStatus.visible = true
    RenderChips()
    ShowSearchScreen()
    SearchRequest({ kind: "search", q: q, page: 1 })
end sub

' On Demand › WATCH LATER: this Roku's saved titles in the same grid.
sub ShowSavedScreen()
    m.s.saved = true
    m.s.more = false
    m.s.task = invalid
    m.s.loading = false
    root = CreateObject("roSGNode", "ContentNode")
    for each h in WlAll()
        AddSearchCard(root, h)
    end for
    m.sGrid.content = root
    m.sTitle.text = "YOUR WATCH LATER  " + Chr(183) + "  " + StrI(root.GetChildCount()).Trim() + " SAVED ON THIS ROKU"
    if root.GetChildCount() = 0
        m.sStatus.text = "NOTHING SAVED YET  " + Chr(183) + "  OPEN ANY SEARCH RESULT AND PICK + WATCH LATER"
        m.sStatus.visible = true
    else
        m.sStatus.visible = false
    end if
    RenderChips()
    ShowSearchScreen()
end sub

sub SearchRequest(req as Object)
    m.s.loading = true
    t = CreateObject("roSGNode", "SearchTask")
    t.request = req
    t.ObserveField("response", "onSearchResponse")
    m.s.task = t
    t.control = "RUN"
end sub

sub ShowSearchScreen()
    m.ui = "search"
    m.catalog.visible = false
    m.dGroup.visible = false
    m.sGroup.visible = true
    m.message.visible = false
    if m.sGrid.content <> invalid and m.sGrid.content.GetChildCount() > 0
        m.sGrid.SetFocus(true)
    else
        m.sChips.SetFocus(true)
    end if
end sub

sub onSearchResponse(event as Object)
    res = event.GetData()
    m.s.loading = false
    if not IsAA(res) then return
    if res.kind = "search"
        root = m.sGrid.content
        if m.s.saved or root = invalid or ToInt(res.page) <> m.s.page then return
        if not IsTrue(res.ok)
            if root.GetChildCount() = 0
                m.sStatus.text = UCase(ToStr(res.error)) + "  " + Chr(183) + "  PICK A SEARCH ABOVE OR PRESS * TO TRY AGAIN"
                m.sStatus.visible = true
                if m.ui = "search" then m.sChips.SetFocus(true)
            end if
            return
        end if
        for each r in res.results
            AddSearchCard(root, r)
        end for
        m.s.more = IsTrue(res.more)
        n = root.GetChildCount()
        if n = 0
            m.sStatus.text = "NOTHING FOUND  " + Chr(183) + "  TRY A WRESTLER, PROMOTION OR SHOW NAME, OR A SEARCH ABOVE"
            m.sStatus.visible = true
            if m.ui = "search" then m.sChips.SetFocus(true)
        else
            m.sStatus.visible = false
            if m.ui = "search" and not m.sGrid.HasFocus() and not m.sChips.HasFocus() then m.sGrid.SetFocus(true)
            if m.ui = "search" and m.sChips.HasFocus() and ToInt(res.page) = 1 then m.sGrid.SetFocus(true)
        end if
    else if res.kind = "item"
        if m.ui <> "sdetails" then return
        if not IsTrue(res.ok)
            m.dTitle.text = "COULDN'T OPEN THIS TITLE"
            m.dSyn.text = ToStr(res.error)
            return
        end if
        ShowDetails(res.item)
    end if
end sub

sub AddSearchCard(root as Object, r as Object)
    sep = "  " + Chr(183) + "  "
    c = root.CreateChild("ContentNode")
    c.id = ToStr(r.archive_id)
    c.title = ToStr(r.title)
    c.HDPosterUrl = ToStr(r.poster)
    c.SDPosterUrl = ToStr(r.poster)
    mins = ""
    d = ToInt(r.duration_sec)
    if d > 0 then mins = StrI(Int((d + 30) / 60)).Trim() + " MIN"
    yr = ""
    if r.year <> invalid then yr = ToStr(r.year)
    c.ShortDescriptionLine1 = JoinParts([yr, mins], sep)
    ' "CH 126 New Japan Pro-Wrestling" -> "CH 126"
    airs = ""
    parts = ToStr(r.airs_on).Split(" ")
    if parts.Count() >= 2 and parts[0] = "CH" then airs = "CH " + parts[1]
    c.AddFields({ playable: IsTrue(r.playable), episodeCount: ToInt(r.episode_count), airsOn: airs })
end sub

sub onSearchFocus()
    root = m.sGrid.content
    if root = invalid or m.s.saved then return
    i = m.sGrid.itemFocused
    if m.s.more and not m.s.loading and i >= root.GetChildCount() - 10
        m.s.page = m.s.page + 1
        SearchRequest({ kind: "search", q: m.s.q, page: m.s.page })
    end if
end sub

sub onSearchSelect()
    root = m.sGrid.content
    if root = invalid then return
    c = root.GetChild(m.sGrid.itemSelected)
    if c = invalid then return
    m.ui = "sdetails"
    m.sGroup.visible = false
    m.dGroup.visible = true
    m.dPoster.uri = c.HDPosterUrl
    m.dTitle.text = c.title
    m.dMeta.text = c.ShortDescriptionLine1
    m.dSyn.text = "READING ARCHIVE.ORG" + Chr(8230)
    m.dCant.visible = false
    m.dSeasons.visible = false
    m.dEps.visible = false
    m.dHint.text = "BACK  RESULTS"
    m.top.SetFocus(true)
    m.s.item = invalid
    SearchRequest({ kind: "item", id: c.id })
end sub

' ---------- details ----------

sub ShowDetails(item as Object)
    sep = "  " + Chr(183) + "  "
    m.s.item = item
    m.dPoster.uri = ToStr(item.poster)
    m.dTitle.text = ToStr(item.title)
    yr = ""
    if item.year <> invalid then yr = ToStr(item.year)
    mins = ""
    d = ToInt(item.duration_sec)
    if d > 0 then mins = StrI(Int((d + 30) / 60)).Trim() + " MIN"
    eps = ""
    if ToInt(item.episode_count) > 1 then eps = StrI(ToInt(item.episode_count)).Trim() + " EPISODES"
    m.dMeta.text = JoinParts([yr, mins, eps], sep)
    m.dSyn.text = ToStr(item.synopsis)
    if not IsTrue(item.playable)
        m.dCant.text = "CAN'T PLAY HERE"
        m.dCant.visible = true
        m.dSeasons.visible = false
        m.dEps.visible = false
        m.dHint.text = "BACK  RESULTS"
        m.top.SetFocus(true)
        return
    end if
    m.dCant.visible = false
    m.s.seasons = GroupSeasons(item.episodes)
    m.s.curSeason = 0
    RenderMenu()
    m.dSeasons.jumpToItem = 0
    m.dSeasons.visible = true
    if m.s.seasons.Count() > 0
        FillEpisodes(0)
        m.dEps.visible = true
        m.dHint.text = "OK  CHOOSE" + sep + "RIGHT  EPISODES" + sep + "BACK  RESULTS"
    else
        m.dEps.visible = false
        m.dHint.text = "OK  PLAY / SAVE" + sep + "BACK  RESULTS"
    end if
    m.dSeasons.SetFocus(true)
end sub

' Left list: PLAY, + WATCH LATER, then the seasons of a series with more than one.
sub RenderMenu()
    m.s.menu = []
    play = "PLAY"
    if m.s.seasons.Count() > 0
        s = m.s.seasons[m.s.curSeason]
        if s.season > 0 then play = "PLAY SEASON " + StrI(s.season).Trim() + ", EP 1" else play = "PLAY EPISODE 1"
    end if
    m.s.menu.Push({ kind: "play", label: play })
    saved = WlHas(ToStr(m.s.item.archive_id))
    if saved
        m.s.menu.Push({ kind: "later", label: "SAVED  " + Chr(183) + "  OK REMOVES" })
    else
        m.s.menu.Push({ kind: "later", label: "+ WATCH LATER" })
    end if
    if m.s.seasons.Count() > 1
        for i = 0 to m.s.seasons.Count() - 1
            s = m.s.seasons[i]
            m.s.menu.Push({ kind: "season", index: i, label: s.label + "  (" + StrI(s.eps.Count()).Trim() + ")" })
        end for
    end if
    list = CreateObject("roSGNode", "ContentNode")
    for each e in m.s.menu
        n = list.CreateChild("ContentNode")
        n.title = e.label
    end for
    keep = m.dSeasons.itemFocused
    m.dSeasons.content = list
    if keep > 0 and keep < m.s.menu.Count() then m.dSeasons.jumpToItem = keep
end sub

' Episodes by season (season 0 = no season in the name), each season in episode order.
function GroupSeasons(list as Dynamic) as Object
    out = []
    if not IsArr(list) or list.Count() < 2 then return out
    bySeason = {}
    keys = []
    for each e in list
        s = 0
        if e.season <> invalid then s = ToInt(e.season)
        k = "s" + StrI(s).Trim()
        if bySeason[k] = invalid
            bySeason[k] = { season: s, eps: [] }
            keys.Push(k)
        end if
        bySeason[k].eps.Push(e)
    end for
    for each k in keys
        g = bySeason[k]
        ' the site already sends episodes in natural order (S01E01, S01E02 ...)
        if g.season > 0 then g.label = "SEASON " + StrI(g.season).Trim() else g.label = "EPISODES"
        out.Push(g)
    end for
    ' numbered seasons first, in order; unnumbered last
    sorted = []
    for s = 1 to 99
        for each g in out
            if g.season = s then sorted.Push(g)
        end for
    end for
    for each g in out
        if g.season = 0 then sorted.Push(g)
    end for
    return sorted
end function

sub FillEpisodes(si as Integer)
    if si < 0 or si >= m.s.seasons.Count() then return
    list = CreateObject("roSGNode", "ContentNode")
    i = 1
    for each e in m.s.seasons[si].eps
        n = list.CreateChild("ContentNode")
        num = StrI(i).Trim()
        if e.episode <> invalid then num = "E" + StrI(ToInt(e.episode)).Trim()
        mins = ""
        d = ToInt(e.duration_sec)
        if d > 0 then mins = "   " + StrI(Int((d + 30) / 60)).Trim() + " MIN"
        n.title = num + "   " + ToStr(e.title) + mins
        i = i + 1
    end for
    m.dEps.content = list
    m.dEps.jumpToItem = 0
end sub

sub onMenuFocus()
    if m.ui <> "sdetails" then return
    i = m.dSeasons.itemFocused
    if i < 0 or i >= m.s.menu.Count() then return
    e = m.s.menu[i]
    if e.kind = "season" and e.index <> m.s.curSeason
        m.s.curSeason = e.index
        FillEpisodes(e.index)
        ' PLAY follows the picked season
        n = m.dSeasons.content.GetChild(0)
        s = m.s.seasons[e.index]
        if s.season > 0 then n.title = "PLAY SEASON " + StrI(s.season).Trim() + ", EP 1" else n.title = "PLAY EPISODE 1"
    end if
end sub

sub onMenuSelect()
    i = m.dSeasons.itemSelected
    if i < 0 or i >= m.s.menu.Count() then return
    e = m.s.menu[i]
    if e.kind = "play"
        PlayFirst()
    else if e.kind = "later"
        nowSaved = WlToggle(m.s.item)
        n = m.dSeasons.content.GetChild(i)
        if nowSaved then n.title = "SAVED  " + Chr(183) + "  OK REMOVES" else n.title = "+ WATCH LATER"
    else if e.kind = "season"
        m.s.curSeason = e.index
        FillEpisodes(e.index)
        m.dEps.SetFocus(true)
    end if
end sub

sub PlayFirst()
    item = m.s.item
    if item = invalid then return
    if m.s.seasons.Count() = 0
        PlayArchive(ToStr(item.video_url), ToStr(item.video_url_hq), ToStr(item.title))
        return
    end if
    e = m.s.seasons[m.s.curSeason].eps[0]
    PlayArchive(ToStr(e.video_url), ToStr(e.video_url_hq), ToStr(item.title) + "  " + Chr(183) + "  " + ToStr(e.title))
end sub

sub onEpisodeSelect()
    item = m.s.item
    if item = invalid or m.s.seasons.Count() = 0 then return
    si = m.s.curSeason
    if si < 0 or si >= m.s.seasons.Count() then si = 0
    eps = m.s.seasons[si].eps
    ei = m.dEps.itemSelected
    if ei < 0 or ei >= eps.Count() then return
    e = eps[ei]
    PlayArchive(ToStr(e.video_url), ToStr(e.video_url_hq), ToStr(item.title) + "  " + Chr(183) + "  " + ToStr(e.title))
end sub

' ---------- playing ----------

sub PlayArchive(url as String, hq as String, title as String)
    if url = ""
        ShowMessage("CAN'T PLAY HERE", "Archive.org has no playable copy of this one.", 4)
        return
    end if
    m.s.hq = hq
    m.s.triedHq = false
    m.s.title = title
    m.ui = "svod"
    m.playMode = "svod"
    m.dGroup.visible = false
    m.sGroup.visible = false
    m.catalog.visible = false
    m.banner.visible = false
    ShowStatic(false, "")
    SetVideoRect(false)
    StartArchiveVideo(url)
    SignalLaunched()
end sub

sub StartArchiveVideo(url as String)
    c = CreateObject("roSGNode", "ContentNode")
    c.url = url
    c.streamFormat = "mp4"
    c.title = m.s.title
    DLog("PLAY archive '" + m.s.title + "' " + url)
    m.video.content = c
    m.video.enableUI = true
    m.video.control = "play"
    m.video.SetFocus(true)
end sub

' The TV-friendly copy failed: try the sharp copy once, then give up gracefully.
sub ArchivePlaybackError(errMsg as Dynamic)
    DLog("archive playback error: " + ToStr(errMsg))
    if not m.s.triedHq and m.s.hq <> ""
        m.s.triedHq = true
        StartArchiveVideo(m.s.hq)
        return
    end if
    CloseArchiveVideo()
    ShowMessage("CAN'T PLAY HERE", "This video won't play on Roku. Try another one.", 4)
end sub

sub CloseArchiveVideo()
    m.video.control = "stop"
    m.video.enableUI = false
    m.playMode = "none"
    m.ui = "sdetails"
    m.dGroup.visible = true
    if m.dSeasons.visible then m.dSeasons.SetFocus(true) else m.top.SetFocus(true)
end sub

' ---------- keys ----------

function SearchKey(k as String) as Boolean
    if m.ui = "svod"
        if k = "back"
            CloseArchiveVideo()
            return true
        end if
        if k = "replay"
            InstantReplay()
            return true
        end if
        return false
    end if
    if m.ui = "sdetails"
        if k = "back"
            if m.s.saved
                ShowSavedScreen()  ' re-read: it may have just been removed
            else if m.sGrid.content <> invalid and m.sGrid.content.GetChildCount() > 0
                RenderChips()
                ShowSearchScreen()
            else
                CloseSearch()
            end if
            return true
        end if
        if k = "left" and m.dSeasons.visible
            m.dSeasons.SetFocus(true)
            return true
        end if
        if k = "right" and m.dEps.visible
            m.dEps.SetFocus(true)
            return true
        end if
        if k = "options"
            OpenSearchKeyboard()
            return true
        end if
        return true
    end if
    ' results: starter searches above the grid
    if k = "back"
        CloseSearch()
        return true
    end if
    if k = "options"
        OpenSearchKeyboard()
        return true
    end if
    if k = "up" and m.sGrid.HasFocus()
        m.sChips.SetFocus(true)
        return true
    end if
    if k = "down" and m.sChips.HasFocus() and m.sGrid.content <> invalid and m.sGrid.content.GetChildCount() > 0
        m.sGrid.SetFocus(true)
        return true
    end if
    return true
end function

sub CloseSearch()
    m.sGroup.visible = false
    m.dGroup.visible = false
    OpenCatalog()
end sub
